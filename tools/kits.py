#!/usr/bin/env python3
"""A drum kit's samples, converted for the Organelle, and sent to the Mac's main-dev.pd: the kit
half of tools/sync.py, which sends them to the Organelle.

A kit is a folder in cut-it-data's samples/ (its README): its name is the folder's, made one
lowercase symbol, and its files are its pads, each name starting with the pad's two digits, 01 to
16, in any format ffmpeg reads. Each becomes NN.wav, mono 16-bit at 44.1 kHz, the device's rate, at
most MAX_SECONDS long, which is the room each pad has in c_pad. Beside them, names.txt holds each
pad's name, its file's past the digits, a line a pad, for the phone's drum screens. The conversions
are kept in CACHE, so a kit converts again only when one of its files changed.

They go to <state>/kits/<name>/ beside the songs: /sdcard/cut-it-state on the device, and /tmp on
the Mac, main-dev.pd's state, and the running patch is told, /cutit/drums rescan to u_net's port, so
the phone's list and the kit playing follow at once, with no reload and no gap in the sound.
ref/component/sequencer.md, *Kits*; ref/component/data.md.
"""
import hashlib
import json
import os
import re
import shutil
import socket
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# The master copy of the kits, with the songs and presets: a private repo of its own.
DATA = os.path.expanduser(os.environ.get("CUTIT_DATA", "~/Sites/cut-it-data"))
SAMPLES = os.path.join(DATA, "samples")
CACHE = os.path.expanduser("~/Library/Caches/cut-it/kits")
HOST = os.environ.get("HOST", "music@192.168.1.15")
# main.pd's u_root arguments: the state folder and u_net's port; main-dev.pd's for the Mac.
DEVICE_KITS, DEVICE_PORT = "/sdcard/cut-it-state/kits", 9001
MAC_KITS, MAC_PORT = "/tmp/kits", 9002
# A pad's room in c_pad: its two buffers are this long, 264600 samples, and a load never resizes
# them, since a resize would stop the audio while Pd rebuilds its graph.
MAX_SECONDS = 6
MAX_SAMPLES = MAX_SECONDS * 44100
# A kit's name, as a song saves it: one lowercase symbol, this long at most, as a patch's is.
MAX_NAME = 16
PADS = ["%02d" % n for n in range(1, 17)]
# A pad's name on the phone, from its file's (names.txt).
NAME_LONG = 24


def say(text):
    print("kits: " + text)


def name_of(folder):
    """808 Classic as 808_classic."""
    s = re.sub(r"\s+", "_", folder.strip().lower())
    # Nothing a shell or Pd reads as more than a name: no quote, no leading dash.
    s = re.sub(r"[^a-z0-9_\-]", "", s).lstrip("-_")
    return s[:MAX_NAME]


# A name a song's file gives back as a number: digits, maybe an exponent, as Pd and Lua read
# them, and hex, as u_song's Lua does (name_of leaves no sign or point).
NUMBER = re.compile(r"^\d+(e-?\d+)?$")
HEX = re.compile(r"^0x[0-9a-f]+$")


def as_saved(name):
    """The name as a song's file gives it back: 808 is read as a number, which c_steps writes
    again as %g, the same 808, but 0808 comes back 808, 1e3 as 1000 and 0x10 as 16."""
    if HEX.match(name):
        return "%g" % int(name, 16)
    return "%g" % float(name) if NUMBER.match(name) else name


def kits():
    """{name: folder}, every folder in SAMPLES."""
    out = {}
    for entry in sorted(os.listdir(SAMPLES)):
        path = os.path.join(SAMPLES, entry)
        if entry.startswith(".") or not os.path.isdir(path):
            continue
        name = name_of(entry)
        if not name:
            say("skipped %r: no name left in it" % entry)
            continue
        if as_saved(name) != name:
            say("skipped %r: a song would save it as %s; rename it" % (entry, as_saved(name)))
            continue
        if name in out:
            sys.exit("kits: %r and %r are both the kit %s" % (out[name], path, name))
        out[name] = path
    return out


def pads(folder):
    """{"01": file}, one file a pad."""
    out = {}
    for entry in sorted(os.listdir(folder)):
        path = os.path.join(folder, entry)
        if entry.startswith(".") or not os.path.isfile(path):
            continue
        pad = entry[:2]
        if pad not in PADS:
            continue
        if pad in out:
            say("%s: two files for pad %s; using %s, not %s"
                % (os.path.basename(folder), pad, os.path.basename(out[pad]), entry))
            continue
        out[pad] = path
    return out


def pad_name(path):
    """01 Tom Lo_1.wav as Tom Lo 1: the file's name past its pad's digits, at most NAME_LONG long."""
    s = os.path.splitext(os.path.basename(path))[0][2:]
    s = re.sub(r"[\x00-\x1f\x7f]", "", s.replace("_", " "))
    s = re.sub(r"\s+", " ", s).strip(" -.")
    return s[:NAME_LONG].strip()


def stamp(path):
    st = os.stat(path)
    return "%s|%d|%d" % (os.path.basename(path), st.st_size, int(st.st_mtime))


def length(wav):
    """Samples in a converted pad: its data, two bytes each."""
    with open(wav, "rb") as f:
        head = f.read(4096)
    at = head.find(b"data")
    if at < 0:
        return 0
    return int.from_bytes(head[at + 4:at + 8], "little") // 2


def convert(name, folder):
    """CACHE/<name>, made from the folder: what changed converted again, and its sum."""
    out = os.path.join(CACHE, name)
    os.makedirs(out, exist_ok=True)
    meta_path = os.path.join(out, ".sources")
    try:
        with open(meta_path) as f:
            meta = json.load(f)
    except (OSError, ValueError):
        meta = {}
    found = pads(folder)
    for pad in PADS:
        wav = os.path.join(out, pad + ".wav")
        if pad not in found:
            if os.path.exists(wav):
                os.remove(wav)
            meta.pop(pad, None)
            continue
        src = found[pad]
        if meta.get(pad) == stamp(src) and os.path.exists(wav):
            continue
        run = subprocess.run(
            ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y", "-i", src,
             "-ac", "1", "-ar", "44100", "-sample_fmt", "s16",
             "-af", "atrim=end_sample=%d" % MAX_SAMPLES, wav],
            capture_output=True, text=True)
        if run.returncode != 0:
            say("%s: pad %s not converted: %s" % (name, pad, run.stderr.strip()))
            if os.path.exists(wav):
                os.remove(wav)
            meta.pop(pad, None)
            continue
        if length(wav) >= MAX_SAMPLES:
            say("%s: pad %s cut to %d s" % (name, pad, MAX_SECONDS))
        meta[pad] = stamp(src)
    with open(meta_path, "w") as f:
        json.dump(meta, f)
    # Each pad's name, line by line, for the phone's drum screens: c_steps reads it beside the pads.
    names = "".join(pad_name(found[pad]) + "\n" if pad in found else "\n" for pad in PADS)
    with open(os.path.join(out, "names.txt"), "w") as f:
        f.write(names)
    h = hashlib.sha1()
    h.update(names.encode())
    for pad in PADS:
        wav = os.path.join(out, pad + ".wav")
        if os.path.exists(wav):
            h.update(pad.encode())
            with open(wav, "rb") as f:
                h.update(f.read())
    with open(os.path.join(out, ".sum"), "w") as f:
        f.write(h.hexdigest() + "\n")
    return h.hexdigest(), len(found)


def rescan(host, port):
    """/cutit/drums rescan, as the phone would send it: c_steps tells c_sampler to look again."""
    def pad(b):
        return b + b"\0" * (4 - len(b) % 4)
    packet = pad(b"/cutit/drums") + pad(b",s") + pad(b"rescan")
    socket.socket(socket.AF_INET, socket.SOCK_DGRAM).sendto(packet, (host, port))


def to_mac(sums):
    """The kits to main-dev.pd's state, and it told when one changed."""
    os.makedirs(MAC_KITS, exist_ok=True)
    changed = False
    for entry in os.listdir(MAC_KITS):
        if entry not in sums and os.path.isdir(os.path.join(MAC_KITS, entry)):
            shutil.rmtree(os.path.join(MAC_KITS, entry))
            changed = True
    for name, total in sums.items():
        dest = os.path.join(MAC_KITS, name)
        try:
            with open(os.path.join(dest, ".sum")) as f:
                if f.read().strip() == total:
                    continue
        except OSError:
            pass
        shutil.rmtree(dest, ignore_errors=True)
        shutil.copytree(os.path.join(CACHE, name), dest,
                        ignore=shutil.ignore_patterns(".sources"))
        changed = True
    if changed:
        rescan("127.0.0.1", MAC_PORT)
