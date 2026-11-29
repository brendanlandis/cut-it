#!/usr/bin/env python3
"""Send the drum kits to the Organelle over WiFi, and to the Mac's main-dev.pd.

    ./tools/kits.py              every kit to the Organelle and to the Mac
    ./tools/kits.py --mac        to the Mac only
    HOST=music@192.168.1.15 ./tools/kits.py

A kit is a folder in samples/ (samples/README.md): its name is the folder's, made one lowercase
symbol, and its files are its pads, each name starting with the pad's two digits, 01 to 16, in any
format ffmpeg reads. Each becomes NN.wav, mono 16-bit at 44.1 kHz, the device's rate, at most
MAX_SECONDS long, which is the room each pad has in c_voice. Beside them, names.txt holds each
pad's name, its file's past the digits, a line a pad, for the phone's drum screens. The
conversions are kept in CACHE, so a kit converts again only when one of its files changed.

Then the kits go to <state>/kits/<name>/ beside the songs: /sdcard/cut-it-state on the device, over
scp, since it has no rsync, and /tmp on the Mac, main-dev.pd's state. Only a kit that changed is
copied, into a hidden folder first and then moved into place, so the running patch never reads half
of one; a kit no longer in samples/ is removed. Last, the running patch is told, /cutit/drums rescan
to u_net's port, so the phone's list and the kit playing follow at once, with no reload and no gap
in the sound. ref/module/sequencer.md, *Kits*.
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
SAMPLES = os.path.join(ROOT, "samples")
CACHE = os.path.expanduser("~/Library/Caches/cut-it/kits")
HOST = os.environ.get("HOST", "music@192.168.1.15")
# main.pd's u_root arguments: the state folder and u_net's port; main-dev.pd's for the Mac.
DEVICE_KITS, DEVICE_PORT = "/sdcard/cut-it-state/kits", 9001
MAC_KITS, MAC_PORT = "/tmp/kits", 9002
# A pad's room in c_voice: its two buffers are this long, 264600 samples, and a load never resizes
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
    """{name: folder}, every folder in samples/."""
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
    """/cutit/drums rescan, as the phone would send it: c_steps tells c_kit to look again."""
    def pad(b):
        return b + b"\0" * (4 - len(b) % 4)
    packet = pad(b"/cutit/drums") + pad(b",s") + pad(b"rescan")
    socket.socket(socket.AF_INET, socket.SOCK_DGRAM).sendto(packet, (host, port))


def to_mac(sums):
    os.makedirs(MAC_KITS, exist_ok=True)
    for entry in os.listdir(MAC_KITS):
        if entry not in sums and os.path.isdir(os.path.join(MAC_KITS, entry)):
            shutil.rmtree(os.path.join(MAC_KITS, entry))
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
    rescan("127.0.0.1", MAC_PORT)


def ssh(cmd, **kw):
    return subprocess.run(["ssh", "-o", "ConnectTimeout=8", HOST, cmd], text=True, **kw)


def to_device(sums):
    got = ssh("mkdir -p %s && cd %s && rm -rf .incoming && for d in */; do [ -d \"$d\" ] || continue; "
              "printf '%%s %%s\\n' \"${d%%/}\" \"$(cat \"$d.sum\" 2>/dev/null)\"; done"
              % (DEVICE_KITS, DEVICE_KITS), capture_output=True)
    if got.returncode != 0:
        sys.exit("kits: can't reach %s: %s" % (HOST, got.stderr.strip()))
    there = {}
    for line in got.stdout.splitlines():
        parts = line.split()
        if parts:
            there[parts[0]] = parts[1] if len(parts) > 1 else ""
    changed = [n for n, s in sums.items() if there.get(n) != s]
    gone = [n for n in there if n not in sums]
    if changed:
        ssh("mkdir -p %s/.incoming" % DEVICE_KITS, check=True)
        run = subprocess.run(["scp", "-rq"] + [os.path.join(CACHE, n) for n in changed]
                             + ["%s:%s/.incoming/" % (HOST, DEVICE_KITS)])
        if run.returncode != 0:
            sys.exit("kits: the copy to %s failed" % HOST)
    swap = ["cd %s" % DEVICE_KITS]
    for n in changed:
        swap.append("rm -f .incoming/%s/.sources && rm -rf %s && mv .incoming/%s %s" % (n, n, n, n))
    for n in gone:
        swap.append("rm -rf %s" % n)
    # scp writes over a file where it lies, and the card keeps that in memory for up to half a
    # minute (tools/deploy.sh): the kits are on the card before the patch reads them.
    swap.append("rm -rf .incoming && sync")
    ssh(" && ".join(swap), check=True)
    for n in changed:
        say("sent %s" % n)
    for n in gone:
        say("removed %s from the Organelle" % n)
    if not changed and not gone:
        say("the Organelle has every kit already")
    rescan(HOST.split("@")[-1], DEVICE_PORT)


def main():
    args = sys.argv[1:]
    if any(a in ("-h", "--help") for a in args):
        print(__doc__.strip())
        return
    if any(a not in ("--mac",) for a in args):
        sys.exit("kits: unknown flag (try --help)")
    if not shutil.which("ffmpeg"):
        sys.exit("kits: no ffmpeg on this Mac (brew install ffmpeg)")
    found = kits()
    if not found:
        sys.exit("kits: no kits in samples/: each is a folder there")
    sums = {}
    for name, folder in found.items():
        total, n = convert(name, folder)
        sums[name] = total
        say("%s: %d of 16 pads" % (name, n))
    for entry in os.listdir(CACHE):
        if entry not in sums:
            shutil.rmtree(os.path.join(CACHE, entry), ignore_errors=True)
    to_mac(sums)
    if "--mac" not in args:
        to_device(sums)


if __name__ == "__main__":
    main()
