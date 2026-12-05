<!-- schema: component -->
# The data and its sync

**Files:** `tools/sync.py`, `tools/kits.py` · **Gate:** `test/gate/sync-assert.py` · **Checklist:** `test/checklists/data.md`

## What it is

**cut-it-data is the master copy of what Cut It plays, and the Organelle is where it is played and
edited** (Brendan, 2026-11-30). A private GitHub repo, `brendanlandis/cut-it-data`, checked out at
`~/Sites/cut-it-data`: the songs, the preset library and the drum kits' samples. This repo is public,
and the samples aren't Brendan's to publish, so none of it is here.

`tools/sync.py` keeps the three places in step: the repo, the Organelle's `/sdcard/cut-it-state/`,
and the Mac's `main-dev.pd`. **It compares each file three ways, against what it was when the two
sides were last in step**, so it can tell which side changed: what changed on the Organelle is
committed, what changed in the repo is sent there, and when both changed, the Organelle's wins and
the repo's edit stays in its history. It runs every minute on the Mac, and whenever the Desktop
changes, where a folder named `kit - <name>` becomes a kit.

## Facts

### What is where

| | Is | Evidence |
|---|---|---|
| `state/` | The Organelle's `/sdcard/cut-it-state/cut-it-*.txt` ([state.md](state.md), [songs.md](songs.md)): each song, its draft, the songs list, the preset library, the takes | verified |
| What isn't synced | `cut-it-auto.txt`, the running values `u_state` rewrites on a timer, and `cut-it-recover.txt`, `u_init`'s breadcrumb: they would change on every pass and mean nothing as history | verified |
| `samples/<kit>/` | Each kit's original samples, a file a pad, `NN name.ext`: `01 kick 1.aif` is pad 1, named "kick 1" on the phone. WAV, AIFF, MP3 or FLAC, any rate, mono or stereo; longer than 6 s is cut. Converted by `tools/kits.py` into `~/Library/Caches/cut-it/kits/<kit>/`, `NN.wav` and `names.txt` ([sequencer.md](sequencer.md), *Kits*) | verified |
| What the Mac keeps | `~/Library/Application Support/cut-it-sync/base.json`: each file's and kit's sum when last in step, the Desktop folders refused and why, the kits on the Organelle that `samples/` doesn't have, and the kits waiting for a preset. Lost, the next pass treats every difference as a change on both sides | verified |
| The job | `net.slownames.cut-it-sync`, a LaunchAgent `./tools/sync.py --install` writes: a pass every 60 s and when `~/Desktop` changes, logged to `~/Library/Logs/cut-it-sync.log`. `--uninstall` takes it off | unknown |
| By hand | `./tools/sync.py` runs a pass; `./tools/deploy.sh` runs one after it deploys; `--mac` sends the kits to `main-dev.pd` alone | verified |

### A pass

| Step | Does | Evidence |
|---|---|---|
| The Desktop | Each folder named `kit - <name>`, untouched for 5 s: its samples laid out (below) into `samples/<name>/`, the folder to the Trash, committed as "Add the kit *name*, from the Desktop" | unknown |
| A new kit's preset | `instrument kit <name> - 0 228 …` written into `state/cut-it-library.txt`, after the kit presets there are: every track at 0 dB, no pitch, no effects, the plate, on trigger, its staccato length 90%, as `c_steps` starts a track. Committed as "Add a kit preset for *name*", sent with the pass, and written again while the Organelle's library doesn't have it | unknown |
| A folder refused | No name, a name a song would save as another (`0808` comes back `808`), a kit of that name already, no samples, more than 16. Said once, in the log and as a notification, and left where it is | unknown |
| The songs and presets | The Organelle's files read in one `tar` over ssh. Changed there alone: written into `state/` and committed as "Take the Organelle's changes to …". Changed in the repo alone: committed as "Edit … on the Mac", sent, and Cut It restarted if it is the patch playing. Both: the repo's committed as "Keep the Mac's edit to … before the Organelle's", then the Organelle's taken | verified |
| Waiting | A send waits while the Organelle wrote a file in the last 3 s, since the patch writes within 2 s of a change | unknown |
| The kits | Each kit compared by the sum of each converted pad and its names. Changed in `samples/`: converted and sent. Gone from the Organelle: sent again. Changed on the Organelle: its samples renamed to follow (below). On the Organelle alone: left there, said once | verified |
| The Mac | The kits copied to `/tmp/kits`, `main-dev.pd`'s state, and `rescan` sent to it on 9002, when one changed | verified |
| Push | What the pass committed, pushed; a failed push is tried again next pass | verified |

### A Desktop kit's layout

| | | Evidence |
|---|---|---|
| Numbered | When every file starts with its own two digits, `01` to `16`, they keep those pads | verified |
| By type | Otherwise as 606 is: the kicks along the bottom row's three left pads, the snares, claps and rims the next row up, then the others, then the toms high to low; the hats up the right column, closed then open. A row is one type's while everything fits in the left twelve | verified |
| A type | From the file's words: kick, kik, bd, bass…; snare, sd…; clap, cp; rim, rs, stick; tom with hi, mid, lo or floor; hat, hh, ch, oh, open… Anything else is "other" | verified |
| A pad's name | The file's, lowercased, `_ . -` and camelCase as spaces, at most 24 characters: `HiHatOpen_02.wav` is "hi hat open 02" | verified |

## Traps

### An edit in the repo while the Organelle is being played loses to it

Both sides changed means the Organelle's wins, so a song edited by hand in `state/` while Brendan
edits the same song on the rig is replaced at the next pass. It is not lost: the pass commits it
first.

**Fix:** to change a song or preset from the Mac, edit it when the rig is idle, or take the
Organelle's version back out of the history.

### A lost `base.json` makes every difference a change on both sides

With nothing to compare against, each file that differs is "both", and the Organelle's wins.

**Fix:** before a migration edit in `state/`, run a pass first so `base.json` knows the files are in
step, then edit.

### launchd's PATH has no ffmpeg

A LaunchAgent starts with `/usr/bin:/bin:/usr/sbin:/sbin`, and `tools/kits.py` needs Homebrew's
`ffmpeg`. The plist sets `PATH` itself, `/usr/local/bin` and `/opt/homebrew/bin` first.

**Fix:** keep `PATH` in the plist `--install` writes.

### The Desktop may be closed to the job

macOS asks before a program reads `~/Desktop`. Run from launchd, `python3` may be refused with no
prompt, and the log says "can't read the Desktop".

**Fix:** allow it in System Settings, Privacy & Security, Files and Folders (or Full Disk Access).

## Design

**A private repo, not a folder.** Git gives every change its history for free, and GitHub a copy off
the Mac; Crane mirrors `~/Sites` one way, so it has one too.

**The Organelle wins.** It is where the music is made, live and with no undo of the repo's; the
repo's history keeps what it overrode.

**Cut It restarts after a send.** `u_song` holds every song in memory and writes them back, so a
file written under a running patch would be overwritten by it. Loading the patch again
(`/loadPatch` on mother's port 4001, only when `/tmp/patch` is a Cut It patch) reads what was sent.

**A new kit's preset is written as a file, not asked of the patch.** The library is one of the
files the pass sends, so the preset is a line in it, and the send's restart loads it: no message
to `u_sound`, and no way for it to be made twice. Its numbers are `c_steps`' own defaults
(`R.FX`, `R.VERB`), copied into `tools/sync.py`, and `sync-assert` fails when the two differ.

**A kit is known by its converted sound, not its file names.** A kit rearranged on the Organelle (pads
dragged on the phone, [songs.md](songs.md), *Pads swapped*) has
the same sounds on other pads; the pass finds each pad's sound among the Mac's by its sum and renames
the original sample to the pad it moved to (two steps, through `.moving-` names, so no rename lands
on a file not yet moved), then converts and compares again.

**The kit `drums` became `606` everywhere** (Brendan, 2026-11-30): its folder, and every song and
preset line that named it. A song or engine that names no kit still asks for `drums`, `c_steps`'
`R.DEFAULT_KIT`, and while there is no kit of that name plays the first there is
([sequencer.md](sequencer.md), *Kits*).

## Open

- ⬜ The Desktop pickup, a new kit's preset and the pads swapped from the phone are untried on the rig
  (`cut-it/kits-and-songs-in-version-control`).
