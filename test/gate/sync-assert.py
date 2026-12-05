#!/usr/bin/env python3
"""The data sync's rules, offline -- ref/component/data.md. No device, no ffmpeg, no launchd.

    python3 test/gate/sync-assert.py        run it, exit non-zero on any failure
    python3 test/gate/sync-assert.py -v     and show the detail behind every check
    python3 test/gate/sync-assert.py --keep  leave the scratch repo and Desktop

tools/sync.py loaded against a scratch cut-it-data (a git repo made here), a scratch Desktop and a
scratch support folder, with its reach to the Organelle (ssh, the restart, the notification and
the Trash) replaced by stand-ins that record what they were asked. What it checks: a Desktop kit
laid out by type as 606 is, and taken or refused; the three-way compare of the songs and presets;
and a kit the Organelle rearranged followed by its samples' names.
"""
import os
import atexit
import random
import shutil
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import lib_assert as A                                          # noqa: E402

SCRATCH = tempfile.mkdtemp(prefix="sync-assert-")
if "--keep" not in sys.argv:
    atexit.register(shutil.rmtree, SCRATCH, True)
DATA = os.path.join(SCRATCH, "data")
DESKTOP = os.path.join(SCRATCH, "Desktop")
for d in (os.path.join(DATA, "state"), os.path.join(DATA, "samples"), DESKTOP):
    os.makedirs(d)
os.environ.update(CUTIT_DATA=DATA, CUTIT_INBOX=DESKTOP,
                  CUTIT_SYNC=os.path.join(SCRATCH, "support"))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import sync as S                                                # noqa: E402

S.say = lambda text: None
S.K.say = S.say
TRASHED, NOTIFIED, SENT, RESTARTS = [], [], [], []
S.trash = lambda path: (TRASHED.append(os.path.basename(path)),
                        os.rename(path, os.path.join(SCRATCH, "trashed-" + os.path.basename(path))))
S.notify = NOTIFIED.append
S.restart = lambda: RESTARTS.append(1)
S.send_state = lambda files: SENT.append(dict(files))


def git(*args):
    return subprocess.run(["git", "-C", DATA] + list(args), check=True, text=True,
                          capture_output=True).stdout


git("init", "-q")
git("config", "user.email", "gate@localhost")
git("config", "user.name", "gate")
open(os.path.join(DATA, "README.md"), "w").write("scratch\n")
git("add", "-A")
git("commit", "-q", "-m", "start")


def subjects():
    return git("log", "--format=%s").splitlines()


# --- a Desktop kit laid out by type, as 606 is ------------------------------------------------

PADS_606 = {1: "kick 1", 2: "kick 2", 3: "kick 3", 4: "hat closed 1", 5: "snare 1", 6: "snare 2",
            7: "snare 3", 8: "hat closed 2", 9: "pop", 10: "tom hi 1", 11: "tom hi 2",
            12: "hat open 1", 13: "tom lo 1", 14: "tom lo 2", 15: "tom lo 3", 16: "hat open 2"}
files = [name.replace(" ", "_") + ".aif" for name in PADS_606.values()]
random.Random(7).shuffle(files)
got = {pad: label for pad, (_f, label) in S.layout(files).items()}
A.check("16 samples named by type are laid out as 606 is, whatever their order",
        got == PADS_606, got)

numbered = ["03 low.wav", "01 high.wav", "16_last.wav"]
got = {pad: label for pad, (_f, label) in S.layout(numbered).items()}
A.check("samples numbered 01 to 16 keep their numbers, the digits off their names",
        got == {1: "high", 3: "low", 16: "last"}, got)

few = ["Kick.wav", "Snare.wav", "ClosedHat.wav", "OpenHat.wav", "Shaker.wav"]
got = {pad: f for pad, (f, _l) in S.layout(few).items()}
A.check("a short kit: kick bottom left, snare a row up, the hats up the right, closed first",
        got == {1: "Kick.wav", 5: "Snare.wav", 4: "ClosedHat.wav", 8: "OpenHat.wav",
                9: "Shaker.wav"}, got)

A.check("a pad's name from its file's: lowercase, words apart, no extension",
        S.tidy("BD_808-Long.wav") == "bd 808 long" and S.tidy("HiHatOpen.aif") == "hi hat open",
        (S.tidy("BD_808-Long.wav"), S.tidy("HiHatOpen.aif")))


def desktop_kit(name, samples, age=60):
    path = os.path.join(DESKTOP, name)
    os.makedirs(path)
    for f in samples:
        open(os.path.join(path, f), "wb").write(f.encode())
    old = time.time() - age
    for f in samples:
        os.utime(os.path.join(path, f), (old, old))
    os.utime(path, (old, old))
    return path


base = {}
desktop_kit("kit - Junk Drawer", ["Kick.wav", "Snare.wav", "ClosedHat.wav", "notes.txt"])
fresh = desktop_kit("kit - Still Copying", ["Kick.wav"], age=0)
made = S.inbox(base)
folder = os.path.join(DATA, "samples", "junk_drawer")
A.check("a settled Desktop kit is taken under its name, made one symbol",
        made == ["junk_drawer"] and os.path.isdir(folder), made)
A.check("its samples are named by pad, and what isn't audio is left behind",
        sorted(os.listdir(folder)) == ["01 kick.wav", "04 closed hat.wav", "05 snare.wav"],
        sorted(os.listdir(folder)))
A.check("its folder goes to the Trash, and the kit is committed",
        TRASHED == ["kit - Junk Drawer"] and subjects()[0] == "Add the kit junk_drawer, from the Desktop"
        and not git("status", "--porcelain"), (TRASHED, subjects()[:1]))
A.check("a kit preset of its name waits to be made", base.get("presets") == ["junk_drawer"],
        base.get("presets"))
A.check("a folder still being copied is left for the next pass", os.path.isdir(fresh), "")

desktop_kit("kit - junk drawer", ["Kick.wav"])
desktop_kit("kit - 0808", ["Kick.wav"])
desktop_kit("kit - crowded", ["%d.wav" % n for n in range(17)])
desktop_kit("kit - empty", ["readme.txt"])
S.inbox(base)
problems = base.get("refused", {})
A.check("refused, each with its reason: a kit of that name, a name a song would save as another, "
        "more than 16 samples, none at all",
        sorted(problems) == ["kit - 0808", "kit - crowded", "kit - empty", "kit - junk drawer"]
        and "808" in problems["kit - 0808"] and "already" in problems["kit - junk drawer"],
        problems)
A.check("each refusal is said once, not every pass", len(NOTIFIED) == 4 and not S.inbox(base)
        and len(NOTIFIED) == 4, NOTIFIED)

# --- the songs and presets, three ways ---------------------------------------------------------

got = [S.decide("a", "a", "x"), S.decide("b", "a", "a"), S.decide("a", "b", "a"),
       S.decide("b", "c", "a"), S.decide(None, "a", "a"), S.decide("a", None, "a")]
A.check("compared three ways: in step, the Organelle's taken, the repo's sent, both changed; "
        "a file removed on one side is that side's change",
        got == [None, "take", "send", "both", "take", "send"], got)

STATE = os.path.join(DATA, "state")
DEVICE = {}


def device(quiet=60):
    return dict(DEVICE), quiet


S.device_state = device
song = "cut-it-song.txt"
DEVICE[song] = b"song one\nkit 1 2 3 606\n"
S.sync_state(base)
A.check("a song only the Organelle has is taken into the repo, and committed",
        open(os.path.join(STATE, song), "rb").read() == DEVICE[song]
        and subjects()[0] == "Take the Organelle's changes to song one", subjects()[:1])

open(os.path.join(STATE, song), "wb").write(b"song one\nkit 1 2 3 909\n")
S.device_state = lambda: device(quiet=1)
S.sync_state(base)
A.check("an edit in the repo waits while the Organelle is still writing", not SENT, SENT)
S.device_state = device
S.sync_state(base)
A.check("then is committed, sent to the Organelle and Cut It restarted",
        SENT == [{song: b"song one\nkit 1 2 3 909\n"}] and RESTARTS == [1]
        and subjects()[0] == "Edit song one on the Mac", (SENT, RESTARTS, subjects()[:1]))
DEVICE[song] = SENT[-1][song]

open(os.path.join(STATE, song), "wb").write(b"song one\nkit 1 2 3 mac\n")
DEVICE[song] = b"song one\nkit 1 2 3 organelle\n"
S.sync_state(base)
A.check("both changed: the Organelle's wins, the Mac's kept in the history first",
        open(os.path.join(STATE, song), "rb").read() == DEVICE[song]
        and subjects()[:2] == ["Take the Organelle's changes to song one",
                               "Keep the Mac's edit to song one before the Organelle's"]
        and len(SENT) == 1, subjects()[:2])
open(os.path.join(STATE, "cut-it-auto.txt"), "wb").write(b"mode 1\n")
A.check("a song is said by its name, once",
        S.describe(["cut-it-song-2-draft.txt", "cut-it-library.txt"],
                   {"cut-it-song-2-draft.txt": b"song song 2\n"}) == "the presets and song 2's draft",
        S.describe(["cut-it-song-2-draft.txt", "cut-it-library.txt"],
                   {"cut-it-song-2-draft.txt": b"song song 2\n"}))
A.check("the running values are never synced", sorted(S.repo_state()) == [song],
        sorted(S.repo_state()))

# --- a new kit's preset -----------------------------------------------------------------------

import lib_scratch                                              # noqa: E402

line = S.kit_preset("try").split(" ")
A.check("a kit's preset is an instrument sampler line of R.SAMPLER_LINE, 228, atoms, its name at R.SAMPLER_NAMED, 196",
        line[:6] == ["instrument", "sampler", "try", "-", "0", "228"] and len(line) == 6 + 228
        and line[6 + 195] == "try", line[:6])
lua = subprocess.run([lib_scratch.LUA, "-e",
                      'local R = dofile("Cut It/c_steps.lua") local st = R.new(1, 1) st.kit = "try" '
                      'local a = R.sampler_line(st) for i = 1, #a do a[i] = tostring(a[i]) end '
                      'print(table.concat(a, " "))'],
                     cwd=ROOT, capture_output=True, text=True)
A.check("its sound is what c_steps starts a track at: 0 dB, no pitch, no effects",
        lua.returncode == 0 and lua.stdout.split() == line[6:], lua.stderr or lua.stdout[:120])

LIB = os.path.join(STATE, "cut-it-library.txt")
# A library from before 2026-12-05, kit for the sampler, as his still is until it is saved again.
open(LIB, "w").write("instrument fm dry - 0 0\ninstrument kit 606 - 0 1 606\n"
                     "instrument saw pad - 0 0\npatch 606 - kit sequencer - - 0 0 0 0\n")
base["presets"] = ["junk_drawer"]


def synced():
    """A pass's songs and presets, what it sent landing on the stand-in Organelle."""
    SENT.clear()
    S.sync_state(base)
    for files in SENT:
        DEVICE.update({f: data for f, data in files.items() if data is not None})


synced()
S.add_presets(base)
lines = open(LIB).read().splitlines()
A.check("written into the repo's library after the sampler presets there are, a library's old kit ones among them, and committed",
        lines[2].startswith("instrument sampler junk_drawer - 0 228 ") and lines[3].startswith("instrument saw")
        and subjects()[0] == "Add a sampler preset for junk_drawer", (lines[:4], subjects()[:1]))
S.add_presets(base)
A.check("kept waiting until the Organelle's library has it, and never written twice",
        base["presets"] == ["junk_drawer"] and open(LIB).read().count("instrument sampler junk_drawer") == 1,
        base["presets"])
synced()
sent = [f for files in SENT for f in files]
S.add_presets(base)
A.check("sent with the pass, then let go", sent == ["cut-it-library.txt"] and base["presets"] == []
        and b"instrument sampler junk_drawer" in DEVICE["cut-it-library.txt"], (sent, base["presets"]))

# --- a kit the Organelle rearranged ------------------------------------------------------------

kit = os.path.join(DATA, "samples", "pair")
os.makedirs(kit)
for f in ("01 kick.wav", "02 snare.wav", "03 hat.wav"):
    open(os.path.join(kit, f), "wb").write(f.encode())
mac = {"pads": {"01": "K", "02": "S", "03": "H"}}
dev = {"pads": {"01": "S", "02": "K", "03": "H"}}
moved = S.follow_order("pair", dev, mac)
A.check("a kit whose pads the Organelle swapped has its samples renamed to follow the sound",
        moved and sorted(os.listdir(kit)) == ["01 snare.wav", "02 kick.wav", "03 hat.wav"]
        and open(os.path.join(kit, "02 kick.wav"), "rb").read() == b"01 kick.wav",
        sorted(os.listdir(kit)))
A.check("and nothing moves when the order is the same",
        not S.follow_order("pair", dev, {"pads": dev["pads"]}), sorted(os.listdir(kit)))

sys.exit(1 if A.report() else 0)
