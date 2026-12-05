#!/usr/bin/env python3
"""The patches' and the controls in play's analyzer -- ref/component/patches.md. Reads a capture on stdin.

    python3 test/gate/patches-assert.py [-v] --state <dir> < capture.txt

What each rule answers is u_patches_test.lua's and u_perform_test.lua's. Here, that the cords carry it:
a press through the map to the page on the mode bus, the patches to the song's draft and to the
engines, the phone's commands through u_net, a physical control in play through the map's route to
its destination and to the engine it belongs to, and a section's list to its start and to the Launchpad.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib_assert as A                                         # noqa: E402
import lib_grid as G                                           # noqa: E402

TAG = "PATCHES"
WINDOWS = ["LOADED", "LEFT-2", "LEFT-2-AGAIN", "LEFT-EMPTY", "RIGHT-5", "RIGHT-5-AGAIN", "AUX", "AUX-AGAIN",
           "SETUP", "SETUP-AGAIN", "BEHAVIOR", "FILL", "TOO-MANY", "UNFILL", "ON-PAGE", "PLAY", "PLAY-AGAIN", "STOP",
           "BACK-PERFORM", "ARM", "HEARD", "BIND", "BOUND", "MOVE", "ON-ROW-2", "ARM-2", "HEARD-2",
           "BIND-2", "ON-ROW-5", "ACTIVE-2", "ON-PERFORM", "PLAYED-2", "LAMP-2", "NEW", "SECTION-2",
           "HELD", "CAUGHT", "TAP", "SECTION-NONE", "KEEP-5", "PATCH-MOVED", "FLUSHED"]
# Five atoms a row, its engine then its color: 0 for none (u_patches' R.line).
SEED = ["drums", "sequencer", "sampler", "1", "1", "chords", "harmony", "strings", "1", "2", "melody", "melody", "fm", "1", "3"]
NONE = ["-", "-", "-", "0", "0"]
BLANK = NONE * 5


def arg(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else None


def run_asserts(cap, state):
    order, by = A.windows(cap, TAG, len(WINDOWS))
    W = lambda k: by.get(k, [])
    pages = lambda k: [e[1] for e in W(k) if e[0] == "MODE"]
    states = lambda k: [e[1] for e in W(k) if e[0] == "STATE"]
    puts = lambda k, *head: [s for s in states(k) if s[:len(head)] == list(head)]
    tempos = lambda k: [float(e[1][0]) for e in W(k) if e[0] == "TEMPO" and e[1]]
    errs = lambda k: [e[1] for e in W(k) if e[0] == "ERR"]
    frames = G.parse(cap.splitlines(), TAG)

    def last_frame(*marks):
        fs = [f for f in frames if f.whole and f.mark in marks]
        return fs[-1] if fs else None

    print("\n--- the song's patches, and the page ---")
    pre = W("PRE") + W("LOADED")
    seeds = [e[1] for e in pre if e[0] == "STATE" and e[1][:3] == ["put", "seed-section", "patches"]]
    A.check("⛔ a section with none is seeded, as a seed, once, with the song store's load",
            seeds == [["put", "seed-section", "patches"] + SEED + BLANK], seeds)
    A.check("⛔ ... and the page says so: the performance page",
            [e[1] for e in pre if e[0] == "MODE"] == [["perform"]],
            [e[1] for e in pre if e[0] == "MODE"])
    A.check("⛔ a left button, through the table: its behavior's page, once for a press and release",
            pages("LEFT-2") == [["harmony"]], pages("LEFT-2"))
    A.check("... and the page is saved in the auto file's key, its kind and row",
            puts("LEFT-2", "put", "auto", "page") == [["put", "auto", "page", "behavior", "2"]],
            puts("LEFT-2", "put", "auto", "page"))
    A.check("⛔ the lit one again: the performance page", pages("LEFT-2-AGAIN") == [["perform"]],
            pages("LEFT-2-AGAIN"))
    A.check("⛔ a left button with no patch does nothing", not pages("LEFT-EMPTY"), pages("LEFT-EMPTY"))
    A.check("⛔ an unused right button: its setup page, and no patch for the section to hold yet",
            pages("RIGHT-5") == [["sound"]] and not puts("RIGHT-5", "put", "section", "patches"),
            "%s, %s" % (pages("RIGHT-5"), puts("RIGHT-5", "put", "section", "patches")))
    A.check("the lit one again: back", pages("RIGHT-5-AGAIN") == [["perform"]], pages("RIGHT-5-AGAIN"))
    A.check("⛔ the phone's songs button: the songs page, and again back, the Organelle's aux before it "
            "doing nothing",
            (pages("AUX"), pages("AUX-AGAIN")) == ([["songs"]], [["perform"]]),
            "%s %s" % (pages("AUX"), pages("AUX-AGAIN")))
    A.check("⛔ Setup: the diagnostics page, and Setup again back",
            (pages("SETUP"), pages("SETUP-AGAIN")) == ([["diag"]], [["perform"]]),
            "%s %s" % (pages("SETUP"), pages("SETUP-AGAIN")))

    print("\n--- from the phone ---")
    v = puts("BEHAVIOR", "put", "section", "patches")
    A.check("⛔ a patch added, through u_net: row 5 as the phone chose it, named for what it plays on, and its setup page",
            v[:1] == [["put", "section", "patches"] + SEED + NONE + ["sine", "keys", "sine", "0", "5"] + NONE * 3]
            and pages("BEHAVIOR")[:1] == [["sound"]], "%s, %s" % (v[:1], pages("BEHAVIOR")))
    A.check("⛔ a patch's behavior and name, through u_net: row 5 a harmony patch, second_chords, on the "
            "second engine",
            v[-1:] == [["put", "section", "patches"] + SEED + NONE + ["second_chords", "harmony", "sine", "2", "5"]
                       + NONE * 3], v)
    fill = puts("FILL", "put", "section", "patches")
    A.check("⛔ rows 6 to 8 given sequencer patches: the second, third and fourth engines",
            fill[-1:] == [["put", "section", "patches"] + SEED + NONE
                          + ["second_chords", "harmony", "sine", "2", "5"]
                          + ["sampler", "sequencer", "sampler", "2", "6", "sampler_2", "sequencer", "sampler", "3", "7",
                             "sampler_3", "sequencer", "sampler", "4", "8"]], fill)
    A.check("⛔ a fifth sequencer patch warns, and changes nothing",
            [e for e in errs("TOO-MANY") if e[:2] == ["warn", "u_patches"]]
            == [["warn", "u_patches", "too-many-sequencer"]]
            and not puts("TOO-MANY", "put", "section", "patches"), errs("TOO-MANY"))
    unfill = puts("UNFILL", "put", "section", "patches")
    A.check("... and the three taken away, the patches are as they were",
            unfill[-1:] == [["put", "section", "patches"] + SEED + NONE
                            + ["second_chords", "harmony", "sine", "2", "5"] + NONE * 3], unfill)

    print("\n--- PLAY ---")
    A.check("⛔ PLAY, on a patch's page: the performance page", pages("PLAY") == [["perform"]], pages("PLAY"))
    A.check("⛔ a start while it runs is no PLAY: the page stays on a patch's",
            pages("PLAY-AGAIN") == [["harmony"]], pages("PLAY-AGAIN"))

    print("\n--- a control into play ---")
    A.check("⛔ REC, a control heard and a physical control: nothing moves as it's taken",
            not tempos("BIND"), tempos("BIND"))
    A.check("... the control heard moved in its own way: knob 1 through 120, 103 BPM",
            any(abs(t - 103) < 1.5 for t in tempos("HEARD")), tempos("HEARD"))
    bound = puts("BOUND", "put", "section", "perform") + puts("BIND", "put", "section", "perform")
    A.check("⛔ the section holds it: slider-1, its address and row, at where it is",
            bound and bound[-1][3:7] == ["slider-1", "tempo", "0", "0"]
            and abs(float(bound[-1][7]) - 64 / 127) < 0.001, bound)
    A.check("⛔ moved, through the map's route, it sets the tempo: the top of its range, 250",
            tempos("MOVE") == [250.0], tempos("MOVE"))

    print("\n--- a generator's control, and the two engines ---")
    # A roll is a save, once its chords have rolled: what's put is under the engine's own key.
    melody = lambda *ks: [s[2] for k in ks for s in puts(k, "put", "section") if s[2] in ("melody", "melody-2")]
    A.check("⛔ a pad on row 5's harmony page is heard by the second engine alone: melody-2's part changes",
            "melody-2" in melody("ACTIVE-2") and "melody" not in melody("ACTIVE-2"), melody("ACTIVE-2"))
    A.check("⛔ a button in play rolls row 2's engine from the performance page, by the name of its engine",
            "melody" in melody("PLAYED-2") and "melody-2" not in melody("PLAYED-2"), melody("PLAYED-2"))
    A.check("⛔ a Launchpad bottom-row button is the same button on the performance page",
            "melody" in melody("LAMP-2") and "melody-2" not in melody("LAMP-2"), melody("LAMP-2"))

    print("\n--- the Launchpad's columns and lights ---")
    f = last_frame("BIND", "BOUND")
    # On the performance page with slider-1 bound at 64 of 127, just over half: five of eight.
    A.check("the frame to read is the performance page", f is not None)
    if f:
        A.check("⛔ a fader in play, on its column: its level from the bottom, green up, live",
                [f.color(10 * r + 1) for r in range(1, 7)] == [(0, 127, 32), (0, 127, 32), (0, 127, 32),
                                                                (64, 127, 16), (127, 110, 0), 0],
                [f.color(10 * r + 1) for r in range(1, 7)])
    f = last_frame("PLAYED-2", "LAMP-2")
    if f:
        A.check("⛔ a button in play lights in its patch's color, row 2's cyan: dim off, bright on",
                f.color(101) in (G.PATCH_DIM[1], G.PATCH_FULL[1]), f.color(101))

    print("\n--- a new section ---")
    start = [s for s in states("SECTION-2") if s[:2] == ["restore", "perform"]]
    A.check("⛔ a new section copies the list, and starting says it",
            len(start) == 1 and "slider-1" in start[0] and "btn-a-1" in start[0], start)
    f = last_frame("SECTION-2")
    if f:
        A.check("⛔ ... and its column shows it waiting, dimmer", f.color(11) == (0, 31, 8), f.color(11))
    A.check("⛔ the fader's first move after it is held: nothing moves", not tempos("HELD"), tempos("HELD"))
    A.check("⛔ turned through its value, it's caught", tempos("CAUGHT") == [250.0], tempos("CAUGHT"))
    A.check("⛔ a tap on its column sets it too, row 4 of 8: 145 BPM", tempos("TAP") == [145.0], tempos("TAP"))

    print("\n--- a patch moved on the phone's rails ---")
    A.check("⛔ patches move 5 4: u_song told, put rows 5 4, through u_patches.pd's own route",
            puts("PATCH-MOVED", "put", "rows") == [["put", "rows", "5", "4"]], puts("PATCH-MOVED", "put", "rows"))
    v = puts("PATCH-MOVED", "put", "section", "patches")
    A.check("⛔ ... the section's patches saved with second_chords on row 4, still the second engine's",
            v == [["put", "section", "patches"] + SEED + ["second_chords", "harmony", "sine", "2", "5"] + NONE * 4], v)
    snd = puts("PATCH-MOVED", "put", "section", "sounds")
    at = lambda line, r: next((i for i in range(3, len(line) - 2) if line[i] == r and line[i + 2] == "sine"), None)
    A.check("⛔ ... its sound with it: u_sound, by patches-sound, saves the sine on row 4 and none on row 5",
            len(snd) == 1 and at(snd[0], "4") is not None and at(snd[0], "5") is None, snd)
    A.check("... and nothing assigned: it plays on its own engine as it did",
            not [s for s in states("PATCH-MOVED") if s[:1] == ["assign"]], states("PATCH-MOVED"))

    print("\n--- what the song holds ---")
    path = os.path.join(state, "cut-it-song-draft.txt")
    lines = open(path).read().splitlines() if os.path.exists(path) else []
    first = next((i for i, ln in enumerate(lines) if ln.startswith("section ")), len(lines))
    heads = [ln.split()[0] for ln in lines[1:first] if ln.split()]
    patches = [ln.split() for ln in lines[first:] if ln.split()[:1] == ["patches"]]
    A.check("⛔ each section's patches, in the section, as the phone left them: the new section's a copy",
            len(patches) == 2 and all("second_chords" in v for v in patches) and "patches" not in heads,
            "%s, before the first section %s" % ([v[:4] for v in patches], heads))
    at4 = lambda v: v[1 + 3 * 5] if len(v) > 16 else None
    at5 = lambda v: v[1 + 4 * 5] if len(v) > 21 else None
    A.check("⛔ ... the section playing holds second_chords on row 4, where it moved; the other on row 5",
            sorted((at4(v), at5(v)) for v in patches) == [("-", "second_chords"), ("second_chords", "-")],
            [v[16:22] for v in patches])
    tweaks = sorted(" ".join(ln.split()[1:]) for ln in lines[first:] if ln.split()[:1] == ["tweaks"])
    A.check("⛔ ... and whether its knobs reset moved with it there, by put rows into u_song: row 5's kept "
            "knobs are row 4's in that section alone",
            tweaks == ["0 0 0 0 1 0 0 0", "0 0 0 1 0 0 0 0"], tweaks)
    perform = [ln.split() for ln in lines if ln.split()[:1] == ["perform"]]
    A.check("⛔ and each section's list, the two of them", len(perform) == 2 and all("slider-1" in p for p in perform),
            perform)
    other = [e for k in order if k != "TOO-MANY" for e in errs(k) if e[:1] == ["fail"]]
    A.check("nothing fails on err", not other, other)


if __name__ == "__main__":
    state = arg("--state")
    if not state:
        sys.exit("usage: patches-assert.py [-v] --state <dir> < capture.txt")
    run_asserts(A.require_capture(sys.stdin.read()), state)
    sys.exit(1 if A.report() else 0)
