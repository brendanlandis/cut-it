#!/usr/bin/env python3
"""Keep Cut It's data in step: cut-it-data, the Organelle, and the Mac's main-dev.pd.

    ./tools/sync.py              one pass: the Desktop's new kits, the songs and presets, the kits
    ./tools/sync.py --mac        the kits to the Mac's main-dev.pd only
    ./tools/sync.py --install    run a pass every minute, and when the Desktop changes (launchd)
    ./tools/sync.py --uninstall
    HOST=music@192.168.1.15 CUTIT_DATA=~/Sites/cut-it-data ./tools/sync.py

cut-it-data, a private repo, is the master copy of the songs, the preset library and the kits'
samples. A pass:

- takes each Desktop folder named `kit - <name>`, once it has stopped changing: its samples laid
  out by type, as 606 is, into samples/<name>/, the folder to the Trash, and a sampler preset of that
  name written into the library, 0 dB, no pitch, no effects;
- compares the Organelle's songs and presets, the repo's, and what they were when last in step:
  what changed on the Organelle is committed, and what changed in the repo is sent there, Cut It
  restarted to read it; both changed, the Organelle's wins, the repo's kept in its history;
- the same for the kits: what changed in samples/ is converted and sent; a kit the Organelle
  rearranged has its samples renamed to the pads they moved to, known by their converted sound;
- pushes what it committed.

ref/component/data.md has the rest.
"""
import fcntl
import hashlib
import io
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tarfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kits as K  # noqa: E402

DATA = K.DATA
STATE = os.path.join(DATA, "state")
SAMPLES = K.SAMPLES
HOST = K.HOST
DEVICE_STATE = "/sdcard/cut-it-state"
SUPPORT = os.path.expanduser(os.environ.get("CUTIT_SYNC", "~/Library/Application Support/cut-it-sync"))
BASE = os.path.join(SUPPORT, "base.json")
DESKTOP = os.path.expanduser(os.environ.get("CUTIT_INBOX", "~/Desktop"))
LABEL = "net.slownames.cut-it-sync"
PLIST = os.path.expanduser("~/Library/LaunchAgents/%s.plist" % LABEL)
LOG = os.path.expanduser("~/Library/Logs/cut-it-sync.log")
# u_state's running values, rewritten on a timer, and u_init's breadcrumb: not the songs or presets.
SKIP = {"cut-it-auto.txt", "cut-it-recover.txt"}
STATE_FILE = re.compile(r"^cut-it-[a-z0-9-]+\.txt$")
# The patch writes within 2 s of a change, so a file written later than this may still be moving.
QUIET = 3
# A Desktop folder untouched this long has finished being copied.
SETTLE = 5
INBOX = re.compile(r"^kit\s*-\s*(.+?)\s*$", re.I)
AUDIO = {".wav", ".wave", ".aif", ".aiff", ".mp3", ".flac"}
SSH_OPTS = ["-o", "ConnectTimeout=5", "-o", "BatchMode=yes", "-o", "ControlMaster=auto",
            "-o", "ControlPath=~/.ssh/cm-cutit-%C", "-o", "ControlPersist=60"]


def say(text):
    stamp = "" if sys.stdout.isatty() else time.strftime("%Y-%m-%d %H:%M:%S ")
    print(stamp + "sync: " + text, flush=True)


K.say = say


def sha(data):
    return hashlib.sha1(data).hexdigest()


def ssh(cmd, data=None):
    return subprocess.run(["ssh"] + SSH_OPTS + [HOST, cmd], input=data, capture_output=True)


def git(*args, check=True):
    return subprocess.run(["git", "-C", DATA] + list(args), check=check, text=True,
                          capture_output=True)


def commit(message, paths=None):
    """Everything changed under the paths (all of the repo by default), committed; False when
    nothing was."""
    git("add", "-A", "--", *(paths or ["."]))
    if git("diff", "--cached", "--quiet", check=False).returncode == 0:
        return False
    git("commit", "-q", "-m", message)
    say(message)
    return True


def push():
    ahead = git("rev-list", "--count", "@{u}..HEAD", check=False)
    if ahead.returncode != 0 or ahead.stdout.strip() == "0":
        return
    run = git("push", "-q", check=False)
    if run.returncode != 0:
        lines = run.stderr.strip().splitlines()
        say("not pushed, tried again next pass" + (": " + lines[-1] if lines else ""))


def notify(text):
    """A failure he'd otherwise wait on, as a notification: a Desktop kit not taken."""
    subprocess.run(["osascript", "-e", "display notification %s with title \"Cut It\""
                    % json.dumps(text)], capture_output=True)


# --- the Desktop's kits -------------------------------------------------------------------------

HAT = {"hat", "hats", "hihat", "hihats", "hh", "hhat", "ch", "chh", "oh", "ohh"}
KINDS = [
    ("kick", {"kick", "kik", "kck", "bd", "bassdrum", "kd", "bass"}),
    ("snare", {"snare", "snr", "sn", "sd"}),
    ("clap", {"clap", "claps", "cp", "handclap"}),
    ("rim", {"rim", "rimshot", "rs", "sidestick", "stick"}),
    ("tom", {"tom", "toms", "tm", "lt", "mt", "ht", "ft", "floor"}),
]


def words(name):
    """Its words, lowercase: HiHatOpen_02 as hi hat open 02."""
    name = re.sub(r"([a-z])([A-Z])", r"\1 \2", name)
    return re.findall(r"[a-z]+|\d+", name.lower())


def kind(name):
    """kick, snare, clap, rim, tom-hi, tom-mid, tom-lo, tom, hat-closed, hat-open or other."""
    w = set(words(name))
    if w & HAT or {"hi", "hat"} <= w:
        return "hat-open" if w & {"open", "op", "oh", "ohh"} else "hat-closed"
    for k, names in KINDS:
        if w & names:
            if k != "tom":
                return k
            if w & {"hi", "high", "ht"}:
                return "tom-hi"
            if w & {"mid", "mt", "med"}:
                return "tom-mid"
            if w & {"lo", "low", "lt", "floor", "ft"}:
                return "tom-lo"
            return "tom"
    return "other"


def natural(name):
    return [int(p) if p.isdigit() else p for p in re.split(r"(\d+)", name.lower())]


def tidy(name):
    """A pad's name from its file's: BD_808_long.wav as bd 808 long, at most K.NAME_LONG long."""
    s = os.path.splitext(name)[0]
    s = re.sub(r"([a-z])([A-Z])", r"\1 \2", s)
    s = re.sub(r"[\x00-\x1f\x7f]", "", s)
    s = re.sub(r"[_.\-]+", " ", s.lower())
    return re.sub(r"\s+", " ", s).strip()[:K.NAME_LONG].strip()


NUMBERED = re.compile(r"^(\d\d)(?:[\s_.\-]+|$)")
# The pads, counted from the bottom left: the three on the left of each row, and the right column.
LEFT = [1, 2, 3, 5, 6, 7, 9, 10, 11, 13, 14, 15]
RIGHT = [4, 8, 12, 16]


def layout(files):
    """{pad: (file, name)} for up to 16 files. Numbered 01 to 16 each, as a kit already laid out,
    they keep their numbers. Otherwise by type, as 606 is: the kicks on the bottom row, the snares,
    claps and rims on the next, the rest above, toms last, high to low; the hats in the right
    column, closed below open. A row is a type's while each fits in one."""
    nums = [NUMBERED.match(f) for f in files]
    pads = [int(m.group(1)) for m in nums if m]
    if len(pads) == len(files) and len(set(pads)) == len(pads) and all(1 <= p <= 16 for p in pads):
        return {int(NUMBERED.match(f).group(1)): (f, tidy(f[NUMBERED.match(f).end():]) or tidy(f))
                for f in files}
    by = {}
    for f in sorted(files, key=natural):
        by.setdefault(kind(f), []).append(f)
    hats = by.get("hat-closed", []) + by.get("hat-open", [])
    rows = [by.get("kick", []), by.get("snare", []) + by.get("clap", []) + by.get("rim", [])]
    rest = (by.get("other", []) + by.get("tom-hi", []) + by.get("tom-mid", []) + by.get("tom", [])
            + by.get("tom-lo", []) + hats[len(RIGHT):])
    hats = hats[:len(RIGHT)]
    seq = []
    for row in rows:
        seq += row
        if row and len(seq) % 3:
            seq += [None] * (3 - len(seq) % 3)
    seq += rest
    if len([f for f in seq if f]) + seq.count(None) > len(LEFT):
        seq = rows[0] + rows[1] + rest
    slots = LEFT + RIGHT[len(hats):]
    out = {pad: f for pad, f in zip(RIGHT, hats)}
    for pad, f in zip(slots, seq):
        if f:
            out[pad] = f
    return {pad: (f, tidy(f)) for pad, f in out.items()}


def trash(path):
    dest = os.path.join(os.path.expanduser("~/.Trash"), os.path.basename(path))
    n = 2
    while os.path.exists(dest):
        dest = os.path.join(os.path.expanduser("~/.Trash"), "%s %d" % (os.path.basename(path), n))
        n += 1
    shutil.move(path, dest)


def inbox(base):
    """The kits taken from the Desktop."""
    try:
        entries = sorted(os.listdir(DESKTOP))
    except PermissionError:
        say("can't read the Desktop: allow python3 in System Settings, Privacy & Security, "
            "Files and Folders")
        return []
    refused = base.setdefault("refused", {})
    for entry in list(refused):
        if entry not in entries:
            del refused[entry]
    made = []
    for entry in entries:
        m = INBOX.match(entry)
        path = os.path.join(DESKTOP, entry)
        if not m or not os.path.isdir(path):
            continue
        files = [f for f in os.listdir(path)
                 if not f.startswith(".") and os.path.splitext(f)[1].lower() in AUDIO
                 and os.path.isfile(os.path.join(path, f))]
        newest = max([os.stat(path).st_mtime]
                     + [os.stat(os.path.join(path, f)).st_mtime for f in os.listdir(path)])
        if time.time() - newest < SETTLE:
            continue
        name = K.name_of(m.group(1))
        problem = None
        if not name:
            problem = "no name in it"
        elif K.as_saved(name) != name:
            problem = "a song would save %s as %s: rename it" % (name, K.as_saved(name))
        elif os.path.exists(os.path.join(SAMPLES, name)):
            problem = "there's a kit %s already" % name
        elif not files:
            problem = "no samples in it"
        elif len(files) > 16:
            problem = "%d samples, 16 at most" % len(files)
        if problem:
            if refused.get(entry) != problem:
                refused[entry] = problem
                say("%s: %s" % (entry, problem))
                notify("%s: %s" % (entry, problem))
            continue
        dest = os.path.join(SAMPLES, name)
        os.makedirs(dest)
        for pad, (f, label) in sorted(layout(files).items()):
            ext = os.path.splitext(f)[1].lower()
            shutil.move(os.path.join(path, f), os.path.join(dest, "%02d %s%s" % (pad, label, ext)))
        trash(path)
        commit("Add the kit %s, from the Desktop" % name, ["samples"])
        base.setdefault("presets", [])
        if name not in base["presets"]:
            base["presets"].append(name)
        made.append(name)
    return made


# --- the songs and presets ----------------------------------------------------------------------

def device_state():
    """({file: bytes}, seconds since the newest was written), or None when out of reach."""
    run = ssh("cd %s && date +%%s >&2 && tar cf - cut-it-*.txt" % DEVICE_STATE)
    if run.returncode != 0:
        return None
    now = int(run.stderr.decode().split()[0])
    files, newest = {}, 0
    with tarfile.open(fileobj=io.BytesIO(run.stdout)) as t:
        for m in t.getmembers():
            if m.isfile() and m.name not in SKIP and STATE_FILE.match(m.name):
                files[m.name] = t.extractfile(m).read()
                newest = max(newest, m.mtime)
    return files, now - newest


def repo_state():
    out = {}
    for f in sorted(os.listdir(STATE)):
        if STATE_FILE.match(f) and f not in SKIP:
            with open(os.path.join(STATE, f), "rb") as fh:
                out[f] = fh.read()
    return out


def describe(names, contents):
    """song 2's draft, the presets: what the files are, for a commit's subject."""
    out = []
    for f in sorted(names):
        m = re.match(r"^cut-it-song(?:-(\d+))?(-draft)?\.txt$", f)
        if m:
            text = (contents.get(f) or b"").decode("utf-8", "replace")
            title = re.search(r"^song (.+)$", text, re.M)
            song = title.group(1).strip() if title else m.group(1) or "1"
            # A song named "song 2" is said so, not "song song 2".
            song = song if song.lower().startswith("song") else "song " + song
            out.append(song + ("'s draft" if m.group(2) else ""))
        else:
            out.append({"cut-it-library.txt": "the presets", "cut-it-songs.txt": "the songs list",
                        "cut-it-manual.txt": "the takes"}.get(f, f))
    seen = []
    for o in out:
        if o not in seen:
            seen.append(o)
    return ", ".join(seen[:-1]) + (" and " if len(seen) > 1 else "") + seen[-1]


def decide(d, r, was):
    """What to do with a file, by its sum on the Organelle, in the repo and when last in step:
    None (in step), "take" (the Organelle's into the repo), "send" (the repo's to the Organelle) or
    "both" (each changed: the Organelle's wins)."""
    if d == r:
        return None
    if r == was:
        return "take"
    if d == was:
        return "send"
    return "both"


def restart():
    """Cut It loaded again, to read what was sent, when it's the patch playing."""
    run = ssh("readlink /tmp/patch")
    path = run.stdout.decode().strip()
    if "/Patches/" not in path or not os.path.basename(path).startswith("Cut It"):
        say("Cut It isn't playing: what was sent is read at its next start")
        return
    ssh("oscsend localhost 4001 /loadPatch s %s" % shlex.quote(path.split("/Patches/", 1)[1]))
    say("restarted Cut It")


def send_state(files):
    """The files ({name: bytes, or None to remove}) onto the Organelle, each written whole."""
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w") as t:
        for f, data in sorted(files.items()):
            if data is not None:
                info = tarfile.TarInfo(f)
                info.size, info.mtime, info.mode = len(data), int(time.time()), 0o644
                t.addfile(info, io.BytesIO(data))
    gone = " ".join(shlex.quote(f) for f, data in files.items() if data is None)
    cmd = ("cd %s && rm -rf .incoming && mkdir .incoming && tar xf - -C .incoming"
           " && for f in .incoming/*; do [ -e \"$f\" ] && mv \"$f\" .; done; rm -rf .incoming"
           % DEVICE_STATE)
    if gone:
        cmd += " && rm -f " + gone
    run = ssh(cmd + " && sync", buf.getvalue())
    if run.returncode != 0:
        raise RuntimeError("the songs not sent: " + run.stderr.decode().strip())


def sync_state(base):
    """False when the Organelle is out of reach."""
    got = device_state()
    if got is None:
        return False
    dev, quiet = got
    rep = repo_state()
    was = base.setdefault("state", {})
    take, send, both = [], [], []
    for f in sorted(set(dev) | set(rep) | set(was)):
        what = decide(sha(dev[f]) if f in dev else None, sha(rep[f]) if f in rep else None,
                      was.get(f))
        {"take": take, "send": send, "both": both, None: []}[what].append(f)
    if both:
        commit("Keep the Mac's edit to %s before the Organelle's" % describe(both, rep),
               ["state/" + f for f in both])
    if take or both:
        for f in take + both:
            path = os.path.join(STATE, f)
            if f in dev:
                with open(path, "wb") as fh:
                    fh.write(dev[f])
            elif os.path.exists(path):
                os.remove(path)
        commit("Take the Organelle's changes to %s" % describe(take + both, dev), ["state"])
        for f in take + both:
            if f in dev:
                was[f] = sha(dev[f])
            else:
                was.pop(f, None)
    if send:
        if quiet < QUIET:
            return True
        commit("Edit %s on the Mac" % describe(send, rep), ["state"])
        send_state({f: rep.get(f) for f in send})
        for f in send:
            if f in rep:
                was[f] = sha(rep[f])
            else:
                was.pop(f, None)
        say("sent %s to the Organelle" % describe(send, rep))
        restart()
    for f in set(dev) & set(rep):
        if dev[f] == rep[f]:
            was[f] = sha(dev[f])
    return True


# --- a new kit's sampler preset -----------------------------------------------------------------

LIBRARY = "cut-it-library.txt"
# What c_steps starts a track at (c_steps.lua, R.FX and R.VERB): each effect in R.FX's order, drive
# tone dist note feel feedback delay send char, the mix, level and send at 0 being off; the reverb's
# size and damping. test/gate/sync-assert.py fails when these and c_steps' differ.
FX_DEFAULTS = [50, 100, 0, 3, 1, 40, 0, 0, 1]
VERB_DEFAULTS = [50, 50]


def kit_preset(name):
    """The library's line for a sampler preset that plays a kit (u_sound.lua, R.library_text): every track at 0 dB, no
    pitch, no effects, the plate, no random pitch, then the kit's name, then every track on trigger, its
    staccato length 90: R.sampler_line's atoms."""
    a = [0] * 16 + [0] * 16
    for default in FX_DEFAULTS:
        a += [default] * 16
    a += VERB_DEFAULTS + [0] + [0] * 16 + [name] + [1] * 16 + [90] * 16
    return "instrument sampler %s - 0 %d %s" % (name, len(a), " ".join(str(x) for x in a))


def add_presets(base):
    """A preset for each kit the Desktop made, written into the repo's library, which the pass then
    sends; the kit's name is let go once the Organelle's library has it. A library the Organelle's
    edit replaced before it took the preset gets it again."""
    pending = base.get("presets") or []
    path = os.path.join(STATE, LIBRARY)
    if not pending or not os.path.exists(path):
        return
    with open(path) as f:
        lines = f.read().rstrip("\n").split("\n")

    # The sampler's presets, which a library saved before Brendan's words (2026-12-05) files as the kit's.
    def kits():
        return [i for i, l in enumerate(lines) if l.startswith(("instrument sampler ", "instrument kit "))]

    have = {lines[i].split(" ")[2] for i in kits()}
    added = []
    for name in pending:
        if name in have:
            continue
        # After the sampler presets there are, as u_sound keeps a group in its order; with none, where
        # the sampler's group falls among the instruments, by name.
        at = kits()
        if at:
            at = at[-1] + 1
        else:
            insts = [i for i, l in enumerate(lines) if l.startswith("instrument ")]
            later = [i for i in insts if lines[i].split(" ")[1] > "sampler"]
            at = later[0] if later else (insts[-1] + 1 if insts else 0)
        lines.insert(at, kit_preset(name))
        added.append(name)
    if added:
        with open(path, "w") as f:
            f.write("\n".join(lines) + "\n")
        commit("Add a sampler preset for %s" % ", ".join(added), ["state/" + LIBRARY])
    with open(path, "rb") as f:
        in_step = base.get("state", {}).get(LIBRARY) == sha(f.read())
    if in_step:
        base["presets"] = [n for n in pending if n not in have]


# --- the kits -----------------------------------------------------------------------------------

def kit_sum(kit):
    return sha(json.dumps(kit, sort_keys=True).encode())


def mac_kit(name):
    """{"pads": {"01": sum of its converted sound}, "names": [16 lines]}, from the cache."""
    out = os.path.join(K.CACHE, name)
    pads = {}
    for pad in K.PADS:
        wav = os.path.join(out, pad + ".wav")
        if os.path.exists(wav):
            with open(wav, "rb") as f:
                pads[pad] = sha(f.read())
    with open(os.path.join(out, "names.txt")) as f:
        names = f.read().split("\n")
    return {"pads": pads, "names": (names + [""] * 16)[:16]}


def device_kits():
    """The same, for each kit on the Organelle."""
    run = ssh("cd %s 2>/dev/null || exit 0; for d in */; do d=${d%%/}; [ -d \"$d\" ] || continue;"
              " printf '\\036= %%s\\n' \"$d\"; (cd \"$d\" && sha1sum [0-9][0-9].wav 2>/dev/null);"
              " printf '\\036names\\n'; cat \"$d/names.txt\" 2>/dev/null; done" % K.DEVICE_KITS)
    if run.returncode != 0:
        return None
    kits, kit, names = {}, None, None
    for line in run.stdout.decode("utf-8", "replace").split("\n"):
        if line.startswith("\x1e= "):
            kit = kits.setdefault(line[3:], {"pads": {}, "names": []})
            names = None
        elif line == "\x1enames":
            names = kit["names"]
        elif names is not None:
            names.append(line)
        elif kit is not None and line.strip():
            h, _, f = line.partition("  ")
            if re.match(r"^\d\d\.wav$", f) and f[:2] in K.PADS:
                kit["pads"][f[:2]] = h
    for k in kits.values():
        k["names"] = (k["names"] + [""] * 16)[:16]
    return kits


def follow_order(name, dev, mac):
    """The kit's samples renamed to the pads the Organelle moved their sounds to; True when one
    was. A sample the Organelle doesn't have, changed here since, keeps its pad if it's free."""
    folder = os.path.join(SAMPLES, name)
    found = K.pads(folder)
    by_sound = {}
    for pad, h in sorted(mac["pads"].items()):
        by_sound.setdefault(h, []).append(pad)
    new, used = {}, set()
    for pad, h in sorted(dev["pads"].items()):
        for q in by_sound.get(h, []):
            if q not in used and q in found:
                new[pad] = found[q]
                used.add(q)
                break
    for q, path in sorted(found.items()):
        if q not in used:
            spot = q if q not in new else next(p for p in K.PADS if p not in new)
            new[spot] = path
    if all(os.path.basename(path)[:2] == pad for pad, path in new.items()):
        return False
    moving = []
    for pad, path in sorted(new.items()):
        rest = os.path.basename(path)[2:]
        temp = os.path.join(folder, ".moving-%s%s" % (pad, rest))
        os.rename(path, temp)
        moving.append((temp, os.path.join(folder, pad + rest)))
    for temp, dest in moving:
        os.rename(temp, dest)
    return True


def send_kits(names):
    ssh("mkdir -p %s && rm -rf %s/.incoming && mkdir %s/.incoming"
        % ((K.DEVICE_KITS,) * 3))
    run = subprocess.run(["scp", "-rq"] + SSH_OPTS + [os.path.join(K.CACHE, n) for n in names]
                         + ["%s:%s/.incoming/" % (HOST, K.DEVICE_KITS)], capture_output=True)
    if run.returncode != 0:
        raise RuntimeError("the kits not sent: " + run.stderr.decode().strip())
    swap = ["cd %s" % K.DEVICE_KITS]
    for n in names:
        q = shlex.quote(n)
        swap.append("rm -f .incoming/%s/.sources .incoming/%s/.sum && rm -rf %s && mv .incoming/%s %s"
                    % (q, q, q, q, q))
    # scp writes over a file where it lies, and the card keeps that in memory for up to half a
    # minute (tools/deploy.sh): the kits are on the card before the patch reads them.
    swap.append("rm -rf .incoming && sync")
    run = ssh(" && ".join(swap))
    if run.returncode != 0:
        raise RuntimeError("the kits not swapped in: " + run.stderr.decode().strip())


def sync_kits(base, reachable, mac_only=False):
    found = K.kits()
    sums, mac = {}, {}
    for name, folder in found.items():
        sums[name], _n = K.convert(name, folder)
        mac[name] = mac_kit(name)
    if os.path.isdir(K.CACHE):
        for entry in os.listdir(K.CACHE):
            if entry not in sums:
                shutil.rmtree(os.path.join(K.CACHE, entry), ignore_errors=True)
    if mac_only or not reachable:
        K.to_mac(sums)
        return
    dev = device_kits()
    if dev is None:
        K.to_mac(sums)
        return
    was = base.setdefault("kits", {})
    send, remove = [], []
    for name in sorted(set(mac) | set(dev) | set(was)):
        m = kit_sum(mac[name]) if name in mac else None
        d = kit_sum(dev[name]) if name in dev else None
        if m == d:
            if m:
                was[name] = m
            continue
        what = decide(d, m, was.get(name))
        if what == "send":
            (remove if m is None else send).append(name)
        elif d is None:
            send.append(name)
        elif m is None:
            if base.setdefault("strays", {}).get(name) != d:
                base["strays"][name] = d
                say("the Organelle has a kit %s that samples/ doesn't: left as it is" % name)
        else:
            if follow_order(name, dev[name], mac[name]):
                commit("Follow the Organelle's new pad order in the kit %s" % name,
                       ["samples/" + name])
                sums[name], _n = K.convert(name, found[name])
                mac[name] = mac_kit(name)
            if kit_sum(mac[name]) == d:
                was[name] = d
            else:
                send.append(name)
    if send:
        send_kits(send)
        for n in send:
            was[n] = kit_sum(mac[n])
            say("sent the kit %s" % n)
    for n in remove:
        ssh("rm -rf %s/%s && sync" % (K.DEVICE_KITS, shlex.quote(n)))
        was.pop(n, None)
        say("removed the kit %s from the Organelle" % n)
    if send or remove:
        K.rescan(HOST.split("@")[-1], K.DEVICE_PORT)
    K.to_mac(sums)


# --- a pass -------------------------------------------------------------------------------------

def load_base():
    try:
        with open(BASE) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_base(base):
    tmp = BASE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(base, f, indent=1, sort_keys=True)
    os.replace(tmp, BASE)


def one_pass(mac_only=False):
    if not os.path.isdir(os.path.join(DATA, ".git")):
        sys.exit("sync: no cut-it-data at %s (CUTIT_DATA)" % DATA)
    if not shutil.which("ffmpeg"):
        sys.exit("sync: no ffmpeg on this Mac (brew install ffmpeg)")
    os.makedirs(SUPPORT, exist_ok=True)
    lock = open(os.path.join(SUPPORT, "lock"), "w")
    fcntl.flock(lock, fcntl.LOCK_EX)
    base = load_base()
    try:
        if mac_only:
            sync_kits(base, False, mac_only=True)
            return
        inbox(base)
        add_presets(base)
        reachable = sync_state(base)
        sync_kits(base, reachable)
        push()
    finally:
        save_base(base)


def install():
    plist = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>%(label)s</string>

  <!-- Cut It's sync (tools/sync.py in the cut-it repo, written by its install): cut-it-data, the
       Organelle and the Desktop's kits kept in step, a pass every minute and when the Desktop
       changes. -->
  <key>ProgramArguments</key>
  <array>
    <string>%(python)s</string>
    <string>%(script)s</string>
  </array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>
  </dict>

  <key>RunAtLoad</key>
  <true/>
  <key>StartInterval</key>
  <integer>60</integer>
  <key>WatchPaths</key>
  <array>
    <string>%(desktop)s</string>
  </array>

  <key>ProcessType</key>
  <string>Background</string>

  <key>StandardOutPath</key>
  <string>%(log)s</string>
  <key>StandardErrorPath</key>
  <string>%(log)s</string>
</dict>
</plist>
""" % {"label": LABEL, "python": sys.executable, "script": os.path.abspath(__file__),
       "desktop": DESKTOP, "log": LOG}
    subprocess.run(["launchctl", "bootout", "gui/%d/%s" % (os.getuid(), LABEL)], capture_output=True)
    with open(PLIST, "w") as f:
        f.write(plist)
    subprocess.run(["launchctl", "bootstrap", "gui/%d" % os.getuid(), PLIST], check=True)
    print("installed %s: a pass every minute, its log %s" % (LABEL, LOG))


def uninstall():
    subprocess.run(["launchctl", "bootout", "gui/%d/%s" % (os.getuid(), LABEL)], capture_output=True)
    if os.path.exists(PLIST):
        os.remove(PLIST)
    print("removed %s" % LABEL)


def main():
    args = sys.argv[1:]
    if any(a in ("-h", "--help") for a in args):
        print(__doc__.strip())
    elif args == ["--install"]:
        install()
    elif args == ["--uninstall"]:
        uninstall()
    elif args in ([], ["--mac"]):
        one_pass(mac_only=bool(args))
    else:
        sys.exit("sync: unknown flag (try --help)")


if __name__ == "__main__":
    main()
