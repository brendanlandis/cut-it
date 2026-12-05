#!/usr/bin/env python3
"""The sequencer's analyser -- ref/component/sequencer.md. Reads a capture on stdin.

    sequencer-assert.py --seed SEED --state DIR [-v]  < capture

It asserts on what leaves the patch: the drums sent to c_sampler, the grid's frames, the
state bus and the song's draft, which u_song writes. Nothing inside c_steps is read.

  the restore    the seeded pattern comes back, isn't put back, and shows
  the time sig.  the top number over OSC sets the page's rows and blue steps, 9/8
                 and 3/4, a press lands on the step its row and column mean, and
                 one past the row does nothing
  editing        a velocity, steps on two tracks, a pad that plays and selects,
                 the step rule's three cases, nothing on the free row, and nothing
                 at all in another mode
  the transport  every step plays exactly its tracks, from step 1, on PLAY and
                 on PLAY again; STOP and panic stop it
  the last steps knob 2's, held at 16 until turned through it; knob 3's for the
                 selected track; two tracks looping on their own; the drum
                 screen's snap, over OSC through u_net, landing at PLAY
  the pads       a track's volume and pitch to c_sampler, at the restore and from
                 the drum screen over OSC; a track at full randomness
  a repeat       held over four tracks at full randomness, it replays the coins
                 exactly as they fell
  mute and solo  a track muted and then soloed over OSC: its notes stop and
                 start, the others' do the opposite, the Launchpad dims the
                 pads that won't play, and both are put with the pattern
  a character    a track's distortion made fold over OSC: put with the song's sampler,
                 and told to c_sampler
  the reverb     its type made gigaverb over OSC: put with the song's sampler, and
                 told to c_sampler
  its tails      a repeat pad's replay, and its release, told to c_sampler
  the 500 BPM    pad-35: the tempo bus at 500 and back, nothing put in the section,
                 knob 1 held at each, the last step repeating, its lamp, and the
                 pattern going on from the step it was pressed on
  the saved      pad-38: the saved tempo restored over a draft's, put, and knob 1
  tempo          held there; its lamp, and the unsaved flag the phone is sent
  random pitch   a track's, over OSC: put with the song's sampler, rolled hits told
                 their pitch, and
                 back at the set pitch when nothing is rolled
  the disk       the pattern reaches the song's draft as one line, section 1's drums

A note's step is the playhead in the frame painted after it: c_steps sends a
step's notes and then its playhead in one logical instant, and the frame clock
paints at most 20 ms later, six times inside a sixteenth at 120 BPM.
"""
import argparse
import math
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib_assert as A                                         # noqa: E402
import lib_grid as G                                           # noqa: E402

KEY = "drums"
WINDOWS = ["EARLY", "RESTORE", "NINE", "THREE", "ROW-PRESS", "ROW-DARK", "SEVEN", "VEL-2", "STEPS-T1", "PAD-2", "STEP-T2", "VEL-6",
           "RULE-ON", "RULE-SAME", "RULE-ON-AGAIN", "VEL-2-AGAIN", "RULE-OTHER",
           "FREE-ROW", "PAGE-1", "OTHER-PAGE", "PAGE-2", "PLAY", "STOP", "STOPPED",
           "KNOB2-HELD", "LAST-3", "REPLAY", "RE-SOON", "RE-STEP3", "RE-WALK", "PANIC", "AFTER-PANIC", "KNOB3",
           "PAST-LAST", "POLY", "POLY-STOP", "SNAP", "SNAP-PLAY", "SNAP-STOP",
           "SWING", "SW-PLAY", "SW-SOON", "SW-GAP", "SW-LATE", "SW-ON", "SW-STOP",
           "REP-PLAY", "REP-PRESS", "REP-HELD", "REP-OFF", "REP-STOP",
           "SOUND", "RAND", "RA-PLAY", "RA-STOP", "RR", "RR-PLAY",
           "RR-PRESS", "RR-HELD", "RR-OFF", "RR-STOP", "MUTE", "MU-PLAY", "MU-STOP", "SOLO",
           "SO-PLAY", "SO-STOP", "CHAR", "DRUNK", "VTYPE", "DR-PLAY"] + \
    ["DR-%d" % k for k in range(1, 97)] + ["DR-STOP", "DRAG", "TF-SOBER", "TF-PLAY", "TF-PRESS",
                                           "TF-HELD", "TF-OFF", "TF-STOP", "FAST-PLAY",
                                           "FAST-PRESS", "FAST-HELD", "FAST-KNOB", "FAST-OFF",
                                           "FAST-KNOB2", "FAST-STOP", "RC-SAVE", "RC-MOVE",
                                           "RC-PRESS", "RC-OFF", "RC-KNOB", "ROLL", "RO-PLAY",
                                           "RO-STOP", "RO-BACK", "RO-END", "RX-PLAY", "RX-PRESS",
                                           "RX-SOON", "RX-OFF", "RU-HELD", "RU-LIVE", "RU-K1", "RU-RACE",
                                           "RU-PLAY", "RU-PAST", "RU-LOOP", "RU-HOME", "RU-AFTER", "RU-STOP",
                                           "RU-AGAIN", "RU-K1-ON", "RU-K4", "RB-PLAY", "RB-PAST", "RB-BACK", "RB-STOP", "DONE"]
EDITS = ["ROW-PRESS", "ROW-DARK", "VEL-2", "STEPS-T1", "PAD-2", "STEP-T2", "VEL-6", "RULE-ON", "RULE-SAME",
         "RULE-ON-AGAIN", "VEL-2-AGAIN", "RULE-OTHER"]

MARK = re.compile(r"^SEQ:\s+MARK\s+(\S+)$")
# t_sampler, c_sampler's stand-in, prints each hit c_steps sends: track n plays pad n.
NOTE = re.compile(r"^KITOUT:\s+(-?[\d.]+)\s+(-?[\d.]+)$")
# The second engine's sampler, t_sampler2 (scratch-gates.py): a second sequencer patch, row 4.
NOTE2 = re.compile(r"^KIT2OUT:\s+(-?[\d.]+)\s+(-?[\d.]+)$")


CELLS = 16 * 32                 # then the 16 tracks' own last steps, their randomness, volumes
FXLESS = CELLS + 16 * 4 + 5     # and pitches, the time signature, the drunkenness, the swing
                                # and the global last step: 581
LINE = FXLESS + 8 * 16 + 2      # then, in a line from before each song had its sampler's sound, as the seed
                                # is, each track's eight effects and the reverb's two: 711
FLAGGED = LINE + 2 * 16         # then each track's mute and each track's solo: 743. c_steps
                                # writes the 581 and the 743, and reads the longer lines
NUM, DRUNK, SWING, LAST = FXLESS - 5, FXLESS - 3, FXLESS - 2, FXLESS - 1   # NUM, then the bottom
RAND, VOL, PITCH = CELLS + 16, CELLS + 32, CELLS + 48    # where each track's are, track 1 first
LEVEL_VELS = [round(127 * n / 8 + 1e-9) for n in range(1, 9)]   # 16 32 48 64 79 95 111 127
# The seed's 7/8: rows of 7 steps on the page, a blue step every 7, each row's first. The windows
# that change the time signature have their own (c_steps.lua's R.row, ref/component/display.md).
EVERY, ROW = 7, 7
SIGS = {"NINE": (9, 8), "THREE": (3, 6), "ROW-PRESS": (3, 6), "ROW-DARK": (3, 6)}


def row_of(mark):
    return SIGS.get(mark, (EVERY, ROW))[1]


def idx(track, step):
    return (track - 1) * 32 + (step - 1)


def own(line, track):
    return line[CELLS + track - 1]


def args():
    p = argparse.ArgumentParser()
    p.add_argument("--seed", required=True)
    p.add_argument("--state", required=True)
    p.add_argument("-v", action="store_true")
    return p.parse_args()


def read_key(path):
    """The drums line of a song file, or the seed, as ints, or None."""
    try:
        lines = open(path, encoding="utf-8").read().splitlines()
    except IOError:
        return None
    found = [l.split() for l in lines if l.split()[:1] == [KEY]]
    if len(found) != 1:
        return None
    return [int(float(v)) for v in found[0][1:]]


def events(cap):
    """The capture in order -> [(mark, kind, payload)]: whole lighting frames and
    note events, interleaved as they happened."""
    out, mark, buf, collecting = [], "PRE", [], False
    for line in cap.splitlines():
        line = line.strip()
        m = MARK.match(line)
        if m:
            mark = m.group(1)
            continue
        m = NOTE.match(line)
        if m:
            out.append((mark, "NOTE", tuple(int(float(v)) for v in m.groups())))
            continue
        m = NOTE2.match(line)
        if m:
            out.append((mark, "NOTE2", tuple(int(float(v)) for v in m.groups())))
            continue
        m = G.MIDI_RE.match(line)
        if not m:
            continue
        byte = int(m.group(1))
        if byte == 240:
            buf, collecting = [240], True
        elif collecting and byte < 248:
            buf.append(byte)
            if byte == G.TERM:
                f = G.Frame(buf, mark)
                if f.whole:
                    out.append((mark, "FRAME", f))
                buf, collecting = [], False
    return out


def played(evs, marks, lay, note="NOTE"):
    """[(step or None, sorted note-ons)] across the windows named: each run of
    note-ons belongs to the playhead of the frame painted next. note is NOTE for
    the first engine's sampler, NOTE2 for the second's."""
    out, pending = [], []
    for mark, kind, x in evs:
        if mark not in marks:
            continue
        if kind == note:
            if x[1] > 0:
                pending.append(x)
            continue
        if kind != "FRAME":
            continue
        _prob, _lamp, page = G.drum_page(x, lay, row_of(mark))
        heads = [n for n, c in page["step"].items() if c == G.PLAYHEAD]
        head = heads[0] if len(heads) == 1 else None
        if pending or not out or out[-1][0] != head:
            out.append((head, sorted(pending)))
            pending = []
    if pending:
        out.append(("unpainted", sorted(pending)))
    return out


def page_check(frame, lay, pat, track, lvl, head=None, last=16, rep=0, sig=(EVERY, ROW)):
    """-> None if the frame is the drum page for this pattern, track, level and
    last step (and playhead and repeat pad held, if given), else what differs.
    sig is a blue step every so many and the steps in a row: the seed's 7/8 makes
    rows of 7, each row's first step blue when off, and each row's eighth cell
    dark, which drum_page holds it to."""
    every, row = sig
    problem, lamp, page = G.drum_page(frame, lay, row)
    if problem:
        return problem
    if lamp != G.LEFT[0]:
        return "the lamp at full is %s, not row 1's left button, %d" % (lamp, G.LEFT[0])
    steps = 4 * row
    want = [G.step_color(pat[idx(track, s)], s, last, every) for s in range(1, steps + 1)]
    if head:
        want[head - 1] = G.PLAYHEAD
    got = [page["step"].get(s) for s in range(1, steps + 1)]
    if got != want:
        return "track %d's steps: want %s got %s" % (track, want, got)
    vel = {n: c == G.LEVEL_RGB[n - 1] for n, c in page["vel"].items()}
    if sorted(n for n, full in vel.items() if full) != [lvl] or len(vel) != 8:
        return "velocity buttons at full %s, want [%d]" % (
            sorted(n for n, full in vel.items() if full), lvl)
    pads = {n: c for n, c in page["pad"].items() if c != G.PAD_DIM}
    if pads != {track: G.PAD_ON}:
        return "pads lit %s, want pad %d red, the rest bright pink" % (pads, track)
    reps = {n: G.REP_HELD if n == rep else G.REP_DIM for n in range(1, 5)}
    if page["rep"] != reps:
        return "repeat pads %s, want %s" % (page["rep"], reps)
    return None


def main():
    opt = args()
    cap = A.require_capture(sys.stdin.read())
    lay = G.drum_layout()
    seed = read_key(opt.seed)
    if not A.check("the seed holds %s, 512 velocities, 16 last steps, randomnesses, volumes "
                   "and pitches, 7/8, sober, swing 50%% and the last step 16, and effects" % KEY, seed is not None and len(seed) == LINE,
                   "seed: %s" % seed):
        return A.report()

    order, by = A.windows(cap, "SEQ", len(WINDOWS))
    W = lambda k: by.get(k, [])
    evs = events(cap)
    frames = lambda k: [x for m, kind, x in evs if m == k and kind == "FRAME"]
    ons = lambda k: [tuple(int(v) for v in e[1]) for e in W(k)
                     if e[0] == "KITOUT" and e[1][1] > 0]
    puts = lambda k: [[int(float(v)) for v in e[1][3:]] for e in W(k)
                      if e[0] == "STATE" and e[1][:3] == ["put", "section", KEY]]
    # A section's line is its pattern, and a mute or solo: the sampler's sound is the song's, put song sampler.
    core = lambda l: l[:VOL] + [0] * 32 + l[PITCH + 16:FXLESS]
    cores = lambda k: [core(l) for l in puts(k)]
    # The song's sampler line: its sound, numbers, then the name of the kit it plays, at KITNAME, then each
    # track's mode (c_steps' R.sampler_line); kitputs, its numbers, the name left out.
    kitlines = lambda k: [e[1][3:] for e in W(k)
                          if e[0] == "STATE" and e[1][:3] == ["put", "song", "sampler"]]
    KITCHAR, KITSIZE, KITTYPE, KITROLLED = 32 + 16 * 8, 32 + 16 * 9, 32 + 16 * 9 + 2, 32 + 16 * 9 + 3
    KITNAME = KITROLLED + 16
    numbers = lambda l: [int(float(v)) for i, v in enumerate(l) if i != KITNAME]
    kitputs = lambda k: [numbers(l) for l in kitlines(k)]
    raw = lambda k: [e[1] for e in W(k)
                     if e[0] == "DISP" and e[1] and e[1][0].startswith("pad-")]
    knob_rows = lambda k, name: [e[1] for e in W(k)
                                 if e[0] == "DISP" and e[1][:1] == [name]]
    kits = lambda k, kind: [[int(v) for v in e[1]] for e in W(k) if e[0] == kind]
    kitfx = lambda k: [e[1] for e in W(k) if e[0] == "KITFX"]

    # The pattern after each window, step by step through the driver's presses.
    pat = {"RESTORE": list(seed), "NINE": list(seed), "THREE": list(seed)}
    p = list(seed)
    for k, edits in (("ROW-PRESS", {(1, 7): 95}), ("ROW-DARK", {}), ("SEVEN", {}),
                     ("VEL-2", {}), ("STEPS-T1", {(1, 1): 32, (1, 5): 32}), ("PAD-2", {}),
                     ("STEP-T2", {(2, 1): 32}), ("VEL-6", {}), ("RULE-ON", {(2, 12): 95}),
                     ("RULE-SAME", {(2, 12): 0}), ("RULE-ON-AGAIN", {(2, 12): 95}),
                     ("VEL-2-AGAIN", {}), ("RULE-OTHER", {(2, 12): 0})):
        for (t, s), v in edits.items():
            p[idx(t, s)] = v
        pat[k] = list(p)
    final = pat["RULE-OTHER"]
    # The put at 3/4 holds that time signature; the pattern after it is the seed's 7/8 again.
    at34 = list(pat["ROW-PRESS"])
    at34[NUM], at34[NUM + 1] = 3, 4
    track = {"RESTORE": 1, "NINE": 1, "THREE": 1, "ROW-PRESS": 1, "ROW-DARK": 1, "SEVEN": 1,
             "VEL-2": 1, "STEPS-T1": 1}
    lvl = {"RESTORE": 6, "NINE": 6, "THREE": 6, "ROW-PRESS": 6, "ROW-DARK": 6, "SEVEN": 6,
           "VEL-2": 2, "STEPS-T1": 2, "PAD-2": 2, "STEP-T2": 2,
           "VEL-6": 6, "RULE-ON": 6, "RULE-SAME": 6, "RULE-ON-AGAIN": 6,
           "VEL-2-AGAIN": 2, "RULE-OTHER": 2}

    def page_in(k, t=None):
        fs = frames(k)
        if not fs:
            return "no frame in the window"
        return page_check(fs[-1], lay, pat[k], t or track.get(k, 2), lvl[k],
                          sig=SIGS.get(k, (EVERY, ROW)))

    print("\n--- before the restore ---")
    A.check("a pad plays at 300 ms, before anything is restored -- pad 1, the bottom-left, "
            "at 127 for a press at 90, and nothing else",
            ons("EARLY") == [(1, 127)], "note-ons: %s" % ons("EARLY"))

    print("\n--- the restore ---")
    A.check("⛔ the restored pattern isn't put back: the song store holds it already, and a put "
            "of the whole line at a section's start is work the beat can't spare",
            not puts("RESTORE"), "%d put(s) of %s" % (len(puts("RESTORE")), KEY))
    prob = page_in("RESTORE")
    A.check("⛔ ... and the page shows it at its 7/8: rows of 7 steps, each row's first blue and "
            "its eighth cell dark, track 1's seeded steps, level 6 and pad 1 lit",
            prob is None, prob)
    want = [[t, seed[VOL + t - 1]] for t in range(1, 17)]
    A.check("⛔ ... and c_sampler hears every track's volume, track 16's seeded %d dB among them"
            % seed[VOL + 15], kits("RESTORE", "KITVOL") == want and seed[VOL + 15] != 0,
            "KITVOL %s, want %s" % (kits("RESTORE", "KITVOL"), want))
    want = [[t, seed[PITCH + t - 1]] for t in range(1, 17)]
    A.check("⛔ ... and every track's pitch, track 3's seeded %+d semitones among them"
            % seed[PITCH + 2], kits("RESTORE", "KITPITCH") == want and seed[PITCH + 2] != 0,
            "KITPITCH %s, want %s" % (kits("RESTORE", "KITPITCH"), want))
    # c_sampler was told every effect at its starting point at load, so the restore tells it the
    # seeded ones alone: track 2's mix, track 5's dotted quarter, six steps, and its level, track
    # 9's send and the reverb's size (scratch-gates.py's SEQ_FX).
    want = [["dist", "2", "40"], ["delay-time", "5", "6"], ["delay", "5", "30"],
            ["send", "9", "60"], ["size", "70"]]
    A.check("⛔ ... and the seeded effects, the ones that moved since load and no others: track 2's "
            "distortion, track 5's delay, track 9's send and the reverb's size",
            kitfx("RESTORE") == want, "KITFX %s, want %s" % (kitfx("RESTORE"), want))

    print("\n--- the time signature ---")
    sig = lambda k: [(l[NUM], l[NUM + 1]) for l in puts(k)]
    A.check("the top number up two over OSC, as the phone sends it, is put each step: 8/8, "
            "then 9/8", sig("NINE") == [(8, 8), (9, 8)], "time signatures put: %s" % sig("NINE"))
    prob = page_in("NINE")
    A.check("⛔ at 9/8 the rows are 8 steps and every 9th step is blue, wrapping across the rows: "
            "steps 1 and 10, the second row's second cell, under the last step, 16",
            prob is None, prob)
    A.check("down six and the bottom number down one: 3/4, put each step",
            len(sig("THREE")) == 7 and sig("THREE")[-2:] == [(3, 8), (3, 4)],
            "time signatures put: %s" % sig("THREE"))
    prob = page_in("THREE")
    A.check("⛔ at 3/4 the rows are 6 steps, every 3rd step blue, each row's first and fourth "
            "cells, and each row's last two cells dark", prob is None, prob)
    A.check("⛔ at 3/4 the second row's first cell is step 7: put with track 1's step 7 at 95",
            cores("ROW-PRESS") == [core(at34)], "%d put(s); track 1's step 7 put as %s" % (
                len(puts("ROW-PRESS")),
                [l[idx(1, 7)] for l in puts("ROW-PRESS")]))
    prob = page_in("ROW-PRESS")
    A.check("... and the page lights it there", prob is None, prob)
    A.check("⛔ the top row's seventh cell, past a row of 6, does nothing: no put, no note",
            not puts("ROW-DARK") and not ons("ROW-DARK"),
            "puts %d, note-ons %s" % (len(puts("ROW-DARK")), ons("ROW-DARK")))
    A.check("back to 7/8, four up and the bottom number up one, put each step",
            len(sig("SEVEN")) == 5 and sig("SEVEN")[-1:] == [(7, 8)],
            "time signatures put: %s" % sig("SEVEN"))
    prob = page_in("SEVEN")
    A.check("... and the page is rows of 7 again", prob is None, prob)

    print("\n--- editing ---")
    prob = page_in("VEL-2")
    A.check("a velocity button selects its level -- level 2 lit, the steps as they were",
            prob is None and not puts("VEL-2"), prob or "puts: %d" % len(puts("VEL-2")))
    A.check("two step presses put the pattern with track 1's steps 1 and 5 at 32",
            cores("STEPS-T1")[-1:] == [core(pat["STEPS-T1"])] and len(puts("STEPS-T1")) == 2,
            "%d put(s)" % len(puts("STEPS-T1")))
    prob = page_in("STEPS-T1")
    A.check("... and the page lights them in 32's color beside the seed's", prob is None, prob)
    A.check("⛔ a drum pad plays NOW at full velocity -- pad 2 at 127 for a press at 90, once",
            ons("PAD-2") == [(2, 127)], "note-ons: %s" % ons("PAD-2"))
    prob = page_in("PAD-2")
    A.check("... and selects its track -- pad 2 lit, the steps shown are track 2's",
            prob is None and not puts("PAD-2"), prob or "puts: %d" % len(puts("PAD-2")))
    prob = page_in("STEP-T2")
    A.check("a step press edits the SELECTED track -- track 2's step 1, track 1 untouched",
            cores("STEP-T2") == [core(pat["STEP-T2"])] and prob is None,
            prob or "puts: %s" % len(puts("STEP-T2")))

    for k, what in (("RULE-ON", "an off step takes the selected velocity -- 95"),
                    ("RULE-SAME", "the selected velocity again turns it off -- 0"),
                    ("RULE-OTHER", "another velocity turns it off too -- 0, not 32")):
        prob = page_in(k)
        got = puts(k)[-1][idx(2, 12)] if puts(k) else None
        A.check("⛔ the step rule: %s" % what,
                cores(k)[-1:] == [core(pat[k])] and prob is None,
                prob or "track 2 step 12 put as %s, want %d" % (got, pat[k][idx(2, 12)]))

    quiet = [(k, ons(k)) for k in EDITS if k != "PAD-2" and ons(k)]
    A.check("no step or velocity press plays a note", not quiet, quiet)
    rows = [(k, raw(k)) for k in EDITS if raw(k)]
    A.check("⛔ no drum-page press draws a raw pad-NN row -- the grid is the feedback",
            not rows, rows)

    print("\n--- the free corner ---")
    A.check("the second row of the right 4x4 is not the drum page: no put and no note",
            not puts("FREE-ROW") and not ons("FREE-ROW"),
            "puts %d, note-ons %s" % (len(puts("FREE-ROW")), ons("FREE-ROW")))
    A.check("... and, unmapped, it draws nothing (Brendan, 2026-11-04) -- no pad-36 row",
            raw("FREE-ROW") == [], raw("FREE-ROW"))

    print("\n--- another page ---")
    A.check("⛔ on the performance page, with nothing in play, a step pad is not "
            "the drum page: no put and no note",
            not puts("OTHER-PAGE") and not ons("OTHER-PAGE"),
            "puts %d, note-ons %s" % (len(puts("OTHER-PAGE")), ons("OTHER-PAGE")))
    A.check("... and, unmapped there, it draws nothing -- no pad-81 row",
            raw("OTHER-PAGE") == [], raw("OTHER-PAGE"))

    print("\n--- the transport ---")
    want = {s: sorted((t, final[idx(t, s)])
                      for t in range(1, 17) if final[idx(t, s)] > 0)
            for s in range(1, 17)}
    run = [r for r in played(evs, {"PLAY", "STOP"}, lay)
           if r[0] is not None or r[1]]
    A.check("⛔ PLAY starts at step 1 -- the first step heard is step 1's chord, "
            "pads 1 and 2 at 32", bool(run) and run[0] == (1, want[1]),
            "first: %s" % (run[:1],))
    bad = [(s, n, want.get(s)) for s, n in run if s not in want or n != want[s]]
    A.check("⛔ every step plays exactly its tracks -- pad and velocity, "
            "%d steps" % len(run), bool(run) and not bad, "wrong: %s" % bad[:4])
    # PLAY at 8420 ms and STOP at 11020, at 120 BPM: eight sixteenths a second
    # from about 10 ms in is 21 steps, with most of a step's margin either side.
    walk = [s for s, _n in run]
    A.check("⛔ sixteen steps to the bar, walking 1 to 16 and wrapping -- 21 in 2.6 s "
            "at 120 BPM", walk == list(range(1, 17)) + list(range(1, 6)),
            "steps %s" % walk)
    # Four engines, the first the clock (Brendan, 2026-11-29): the second steps on its place and time.
    run2 = [r for r in played(evs, {"PLAY", "STOP"}, lay, "NOTE2") if r[1]]
    A.check("⛔ a second sequencer patch steps with the first: its track 3 on the first's steps 1, 9 "
            "and 1 again, on its own sampler, though its own section says 4/4 and a last step of 12",
            run2 == [(1, [(3, 64)]), (9, [(3, 64)]), (1, [(3, 64)])], "its hits: %s" % run2)
    # A frame before the first step has no playhead yet; every other frame has
    # exactly one, over the pattern as it stands.
    shown, off = 0, []
    for f in frames("PLAY"):
        _p, _l, page = G.drum_page(f, lay, ROW)
        h = [n for n, c in page["step"].items() if c == G.PLAYHEAD]
        if h:
            shown += 1
            off.append(page_check(f, lay, final, 2, 2, h[0]))
    off = [o for o in off if o]
    A.check("the playhead is one green step over the pattern, in %d frames" % shown,
            shown >= 16 and not off, off[:2] or "only %d frames showed one" % shown)
    A.check("⛔ STOP stops it -- no note-on after STOP",
            not ons("STOPPED"), "note-ons: %s" % ons("STOPPED"))
    # STOP's own window ends with a frame painted after it; STOPPED may hold none.
    after = frames("STOP")[-1:] + frames("STOPPED")
    lit = [f for f in after if page_check(f, lay, final, 2, 2)]
    A.check("... and the playhead goes out", after and not lit,
            page_check(lit[0], lay, final, 2, 2) if lit else "no frame")
    print("\n--- the last step ---")
    rows = knob_rows("KNOB2-HELD", "last-step")
    A.check("⛔ knob 2 starts HELD at 16: at step 6 of 7/8's 28 it draws last-step 16 (6) and "
            "changes nothing", rows == [["last-step", "16", "(6)"]] and not puts("KNOB2-HELD"), rows)
    rows = knob_rows("LAST-3", "last-step")
    A.check("turned through 16 it is live -- last-step 17, then last-step 3",
            rows == [["last-step", "17"], ["last-step", "3"]], rows)
    prob = page_check(frames("LAST-3")[-1], lay, final, 2, 2, last=3) if frames("LAST-3") \
        else "no frame in the window"
    A.check("... the page darkens the empty steps past it, and the lit ones keep their color",
            prob is None, prob)
    got = [l[LAST] for l in puts("LAST-3")]
    A.check("... and it is saved, a section's, each time it changes: 17, then 3", got == [17, 3],
            "the global last step in the puts: %s" % got)
    again = [r for r in played(evs, {"REPLAY", "RE-SOON", "RE-STEP3", "RE-WALK", "PANIC"}, lay)
             if r[0] is not None]
    A.check("⛔ PLAY again starts at step 1, not where STOP left it",
            bool(again) and again[0] == (1, want[1]), "first: %s" % (again[:1],))
    walk = [s for s, _n in again]
    bad = [(s, n, want.get(s)) for s, n in again if n != want.get(s)]
    A.check("⛔ with the last step at 3 it walks 1 to 3 and wraps -- 1 2 3 1 2 in 0.6 s",
            walk == [1, 2, 3, 1, 2] and not bad, "steps %s, wrong %s" % (walk, bad[:3]))
    # On its boundary, not a twelfth of a step after it: PLAY's step 1 within two blocks, and
    # step 3 on the 250 ms it is due, to the block.
    A.check("⛔ PLAY's step 1 is heard at once -- its chord within 5 ms of PLAY",
            sorted(ons("REPLAY")) == want[1], "before 5 ms: %s, in the 240 after: %s"
            % (ons("REPLAY"), ons("RE-SOON")))
    A.check("⛔ ... and step 3 on its boundary, 250 ms after PLAY -- track 1's at 20, in the "
            "10 ms from 246, and nothing before it", want[3] == [(1, 20)] and
            sorted(ons("RE-STEP3")) == want[3] and not ons("RE-SOON"),
            "246 to 256: %s, 5 to 246: %s, after: %s"
            % (ons("RE-STEP3"), ons("RE-SOON"), ons("RE-WALK")[:2]))
    A.check("⛔ a panic stops it too -- no note-on after it",
            not ons("AFTER-PANIC"), "note-ons: %s" % ons("AFTER-PANIC"))

    print("\n--- knob 3, track 2's own last step ---")
    rows = knob_rows("KNOB3", "pad2-last")
    A.check("⛔ held at track 2's last step, 3, then turned through it -- 3 (6), then 1, then 6",
            rows == [["pad2-last", "3", "(6)"], ["pad2-last", "1"], ["pad2-last", "6"]], rows)
    got = [own(l, 2) for l in puts("KNOB3")]
    A.check("... and saved with the pattern, each time it changed -- 1, then 6", got == [1, 6],
            "track 2's own last step in the puts: %s" % got)
    prob = page_check(frames("KNOB3")[-1], lay, final, 2, 2, last=6) if frames("KNOB3") \
        else "no frame in the window"
    A.check("... and the page shows six steps, the rest dark", prob is None, prob)
    A.check("a press past the last step does nothing: no put, no note, no raw row",
            not puts("PAST-LAST") and not ons("PAST-LAST") and not raw("PAST-LAST"),
            "puts %d, note-ons %s, rows %s" % (len(puts("PAST-LAST")), ons("PAST-LAST"),
                                                raw("PAST-LAST")))

    print("\n--- the loops ---")
    # Every track loops on its own: the global last step is 3, track 2's is 6
    # and track 16's 24, as seeded. Steps k = 1, 2, ... from PLAY.
    lasts = {t: own(final, t) or 3 for t in range(1, 17)}
    lasts[2] = 6

    def tick(k):
        notes = sorted((t, final[idx(t, (k - 1) % lasts[t] + 1)])
                       for t in range(1, 17) if final[idx(t, (k - 1) % lasts[t] + 1)] > 0)
        return ((k - 1) % 6 + 1, notes)
    poly = [r for r in played(evs, {"POLY", "POLY-STOP"}, lay) if r[0] is not None]
    A.check("⛔ track 1 loops every 3 and track 2 every 6, the playhead track 2's -- "
            "the first nine steps", len(poly) >= 9 and poly[:9] == [tick(k) for k in range(1, 10)],
            "got %s, want %s" % (poly[:9], [tick(k) for k in range(1, 10)]))

    print("\n--- the drum screen's snap ---")
    A.check("snap, sent to u_net over OSC while stopped, waits: no put",
            not puts("SNAP"), "puts: %d" % len(puts("SNAP")))
    landed = puts("SNAP-PLAY")
    A.check("⛔ ... and lands at PLAY: every track on the global last step, saved",
            len(landed) == 1 and [own(landed[0], t) for t in range(1, 17)] == [0] * 16,
            "puts %s" % [[own(l, t) for t in range(1, 17)] for l in landed])
    snapped = [r for r in played(evs, {"SNAP-PLAY", "SNAP-STOP"}, lay) if r[0] is not None]
    A.check("... and track 2 then walks the global loop -- 1 2 3 1",
            [s for s, _n in snapped][:4] == [1, 2, 3, 1], "steps %s" % [s for s, _n in snapped])
    A.check("STOP stops it again", not ons("SWING"), "note-ons: %s" % ons("SWING"))

    # Each time the playhead moves, from the frames: [(window, step)].
    heads, last_head = [], None
    for mark, kind, x in evs:
        if kind != "FRAME":
            continue
        _p, _l, page = G.drum_page(x, lay, row_of(mark))
        h = [n for n, c in page["step"].items() if c == G.PLAYHEAD]
        h = h[0] if len(h) == 1 else None
        if h is not None and h != last_head:
            heads.append((mark, h))
        last_head = h
    moved = lambda *ks: [n for m, n in heads if m in ks]

    print("\n--- the swing press, for a map row that names it ---")
    rows = knob_rows("SWING", "swing")
    A.check("⛔ it starts HELD at 50%: at 65% it draws swing 50 (65); turned down to 50%, "
            "its bottom, it is live, then swing 75 %",
            rows == [["swing", "50", "(65)"], ["swing", "50", "%"], ["swing", "75", "%"]], rows)
    got = [l[SWING] for l in puts("SWING")]
    A.check("... and it is saved, a section's, when it changes: 75 alone", got == [75],
            "the swing in the puts: %s" % got)
    A.check("⛔ at 75% step 2 waits three quarters of the pair: not painted by 190 ms, and "
            "painted by 260", moved("SW-PLAY", "SW-SOON", "SW-GAP") == [1] and moved("SW-LATE") == [2],
            "by window: %s" % [(m, n) for m, n in heads if m.startswith("SW-")])
    A.check("... and step 3 lands on the beat after it", moved("SW-ON") == [3],
            "SW-ON: %s" % moved("SW-ON"))
    A.check("⛔ PLAY's step 1 at once here too, early in a step, with threshold~ still to re-arm "
            "-- its chord within 5 ms", sorted(ons("SW-PLAY")) == want[1],
            "before 5 ms: %s, after: %s" % (ons("SW-PLAY"), ons("SW-SOON")[:2]))

    print("\n--- a repeat pad ---")
    A.check("PLAY walks 1 2 3 before the repeat pad", moved("REP-PLAY", "REP-PRESS") == [1, 2, 3],
            "steps %s" % moved("REP-PLAY", "REP-PRESS"))
    A.check("⛔ repeat pad 1 held: the playhead stays on 3 and track 1's step 3 plays on every "
            "step -- four times", moved("REP-HELD") == [] and
            ons("REP-HELD") == [(1, final[idx(1, 3)])] * 4,
            "steps %s, note-ons %s" % (moved("REP-HELD"), ons("REP-HELD")))
    A.check("⛔ let go, the loop goes on from where it would have been -- 2 then 3, not 1",
            moved("REP-OFF") == [2, 3], "steps %s" % moved("REP-OFF"))
    held = [G.drum_page(f, lay, ROW)[2]["rep"] for f in frames("REP-HELD")[-1:]]
    A.check("⛔ held, repeat pad 1 is bright purple and the other three dim",
            held == [{1: G.REP_HELD, 2: G.REP_DIM, 3: G.REP_DIM, 4: G.REP_DIM}], held)
    gone = [G.drum_page(f, lay, ROW)[2]["rep"] for f in frames("REP-OFF")[-1:]]
    A.check("... and let go, all four dim", gone == [{k: G.REP_DIM for k in range(1, 5)}], gone)

    print("\n--- the drum screen's pads ---")
    A.check("⛔ track 2's volume and pitch, sent over OSC as the phone sends them, go to c_sampler "
            "for pad 2", kits("SOUND", "KITVOL") == [[2, -6]] and kits("SOUND", "KITPITCH") == [[2, 7]]
            and not ons("SOUND"),
            "KITVOL %s, KITPITCH %s, note-ons %s" % (kits("SOUND", "KITVOL"),
                                                     kits("SOUND", "KITPITCH"), ons("SOUND")))
    got = [(l[1], l[17]) for l in kitputs("SOUND")]
    A.check("... and are saved with the song's sampler, each as it came", got == [(-6, 0), (-6, 7)],
            "track 2's volume and pitch in the puts: %s" % got)
    got = [l[KITNAME] for l in kitlines("SOUND")]
    A.check("... and the kit line names the kit it plays, drums", got == ["drums", "drums"],
            "the name in each put: %s" % got)
    got = [l[RAND] for l in puts("RAND")] + [l[RAND] for l in puts("RA-STOP")]
    A.check("track 1's randomness, 100 and then 0 again, is saved", got == [100, 0],
            "track 1's randomness in the puts: %s" % got)
    # The global last step is 3 since LAST-3, and every track follows it since the snap.
    rand = [r for r in played(evs, {"RA-PLAY", "RA-STOP"}, lay) if r[0] is not None]
    t1 = [(s, sorted(v for p, v in n if p == 1)) for s, n in rand]
    rest = [(s, [(p, v) for p, v in n if p != 1]) for s, n in rand]
    written = [(s, [final[idx(1, s)]] if final[idx(1, s)] else []) for s, _n in rand]
    A.check("⛔ at 100, track 1 plays its coin, not its pattern: over %d steps not as written, "
            "and its step 3's 20, no level's, never" % len(rand),
            len(rand) >= 6 and t1 != written and not any(s == 3 and v == [20] for s, v in t1),
            "track 1 %s, written %s" % (t1, written))
    off = [v for _s, n in t1 for v in n if v not in LEVEL_VELS]
    A.check("... every hit it plays at one of the eight levels' velocities", not off,
            "off the levels: %s" % off)
    want = [(s, sorted((t, final[idx(t, s)]) for t in range(2, 17) if final[idx(t, s)] > 0))
            for s, _n in rand]
    A.check("⛔ ... and every other track plays as written beside it", rest == want,
            "got %s, want %s" % (rest, want))

    print("\n--- a repeat over random tracks ---")
    # Tracks 1 to 4 at full randomness, every step of theirs a coin, and repeat pad 2 held after
    # step 3 of the global loop of 3 (Brendan, 2026-11-05: a repeat plays exactly what was
    # played, what its randomness chose that time included).
    rr = [r for r in played(evs, {"RR-PLAY", "RR-PRESS", "RR-HELD", "RR-OFF"}, lay)
          if r[0] is not None]
    A.check("⛔ held, repeat pad 2 replays steps 2 3 2, each with exactly the hits and velocities "
            "its coins fell to when it was played", moved("RR-PLAY", "RR-PRESS") == [1, 2, 3]
            and moved("RR-HELD") == [2, 3, 2] and len(rr) >= 6
            and rr[3:6] == [rr[1], rr[2], rr[1]],
            "steps %s then %s, played %s" % (moved("RR-PLAY", "RR-PRESS"), moved("RR-HELD"), rr))
    A.check("⛔ let go, the loop goes on from where it would have been -- 1 then 2, not 3",
            moved("RR-OFF") == [1, 2], "steps %s" % moved("RR-OFF"))

    print("\n--- mute and solo ---")
    # Track 1 muted, then soloed as well, over OSC as the phone sends them (Brendan, 2026-11-05).
    # The global loop is 3 since LAST-3 and every track follows it since the snap; track 2 is
    # selected since PAD-2.
    flags = lambda l: (l[LINE:LINE + 16], l[LINE + 16:FLAGGED])
    one = [1] + [0] * 15
    got = puts("MUTE")
    A.check("⛔ mute 1 1, sent to u_net over OSC as the phone sends it, is put with the pattern: "
            "the line 743, track 1 muted and nothing soloed",
            [len(l) for l in got] == [FLAGGED] and flags(got[0]) == (one, [0] * 16),
            "puts of %s values, flags %s" % ([len(l) for l in got], [flags(l) for l in got]))
    pads = lambda k: (G.drum_page(frames(k)[-1], lay, ROW)[2]["pad"] if frames(k) else {})
    want = {n: G.PAD_DIM for n in range(1, 17)}
    want[1], want[2] = G.PAD_QUIET, G.PAD_ON
    A.check("⛔ ... and the Launchpad shows pad 1 dim pink, pad 2, selected, red, and the rest "
            "bright pink", pads("MUTE") == want, "pads %s" % pads("MUTE"))

    def steps_of(tracks, n=6):
        return [((k - 1) % 3 + 1, sorted((t, final[idx(t, (k - 1) % 3 + 1)]) for t in tracks
                                         if final[idx(t, (k - 1) % 3 + 1)] > 0))
                for k in range(1, n + 1)]
    muted = [r for r in played(evs, {"MU-PLAY", "MU-STOP"}, lay) if r[0] is not None]
    want = steps_of(range(2, 17))
    A.check("⛔ muted, track 1 plays nothing for six steps, and track 2 beside it plays its step 1 "
            "as written", muted[:6] == want and want[0][1] == [(2, 32)],
            "got %s, want %s" % (muted[:6], want))
    got = puts("SOLO")
    A.check("solo 1 1 is put: track 1 muted and soloed",
            [len(l) for l in got] == [FLAGGED] and flags(got[0]) == (one, one),
            "puts of %s values, flags %s" % ([len(l) for l in got], [flags(l) for l in got]))
    want = {n: G.PAD_QUIET for n in range(1, 17)}
    want[1], want[2] = G.PAD_DIM, G.PAD_ON_QUIET
    A.check("⛔ ... and the Launchpad shows pad 1 bright pink, since it plays, pad 2, selected and "
            "left out, dim red, and the rest dim pink", pads("SOLO") == want,
            "pads %s" % pads("SOLO"))
    solo = [r for r in played(evs, {"SO-PLAY", "SO-STOP"}, lay) if r[0] is not None]
    want = steps_of([1])
    A.check("⛔ soloed, track 1 plays though it is muted, the mutes ignored, and track 2 nothing: "
            "its steps 1 and 3", solo[:6] == want and want[0][1] == [(1, 32)]
            and want[2][1] == [(1, 20)], "got %s, want %s" % (solo[:6], want))

    print("\n--- a character ---")
    got = [l[KITCHAR:KITCHAR + 16] for l in kitputs("CHAR")]
    A.check("⛔ char 4 3, sent to u_net over OSC as the phone sends it, is put with the song's sampler: "
            "track 4 fold; and the section's line keeps track 1 muted and soloed",
            got == [[1, 1, 1, 3] + [1] * 12] and flags(puts("CHAR")[-1]) == (one, one),
            "characters %s" % got)
    A.check("⛔ ... and c_sampler is told track 4's character, and nothing else",
            kitfx("CHAR") == [["char", "4", "3"]], "KITFX %s" % kitfx("CHAR"))

    print("\n--- the reverb's type ---")
    # gigaverb, 1, over OSC as the phone sends it (Brendan, 2026-11-05), after the character: the
    # line grows by the type alone, track 4 still fold and track 1 still muted and soloed.
    got = [(l[KITCHAR:KITCHAR + 16], l[KITTYPE]) for l in kitputs("VTYPE")]
    A.check("⛔ verb-type 1, sent to u_net over OSC as the phone sends it, is put with the song's "
            "sampler: gigaverb, the characters as they were",
            got == [([1, 1, 1, 3] + [1] * 12, 1)], "characters and type: %s" % got)
    A.check("⛔ ... and goes to c_sampler as verb-type 1, and nothing else does",
            kitfx("VTYPE") == [["verb-type", "1"]], "KITFX %s" % kitfx("VTYPE"))

    print("\n--- drunkenness ---")
    got = [l[DRUNK] for l in puts("DRUNK")]
    A.check("drunk 100, sent to u_net over OSC as the phone sends it, is saved", got == [100],
            "drunkenness in the puts: %s" % got)
    counts = [len(moved("DR-%d" % k)) for k in range(1, 97)]
    A.check("⛔ drunk, the steps leave the grid: sober, each of 96 windows a sixteenth "
            "wide holds one step", sum(counts) >= 24 and counts != [1] * 96,
            "steps per window: %s" % counts)
    # At the top every step strays, by up to two steps (Brendan, 2026-11-05):
    # simulated, 20 to 52 windows of the 96 hold one step; at a third straying
    # by up to one, as it was, 68 to 91.
    A.check("⛔ ... and at the top every step strays: at most 60 of the 96 windows hold "
            "exactly one", counts.count(1) <= 60,
            "%d hold one: %s" % (counts.count(1), counts))
    A.check("STOP stops it again", not ons("DRAG"), "note-ons: %s" % ons("DRAG"))

    print("\n--- a drag ---")
    # c_steps holds a change's put back up to 100 ms (ref/component/sequencer.md); every other
    # window is followed by sync, as u_song sends before it acts, but DRAG is not.
    got = [l[DRUNK] for l in puts("DRAG")]
    A.check("⛔ a drag, three drunkenness values over OSC 20 ms apart, is put once, the last, "
            "when c_steps' clock comes", got == [100], "drunkenness in the puts: %s" % got)

    print("\n--- a repeat's tails ---")
    A.check("⛔ repeat pad 1 pressed: nothing yet, the replay begins at the next step",
            kitfx("TF-PRESS") == [], "KITFX %s" % kitfx("TF-PRESS"))
    A.check("⛔ ... where c_sampler is told tape 150 1, one step at the tempo bus's 100 BPM, once",
            kitfx("TF-HELD") == [["tape", "150", "1"]], "KITFX %s" % kitfx("TF-HELD"))
    A.check("⛔ let go, tape-off, and nothing else", kitfx("TF-OFF") == [["tape-off"]],
            "KITFX %s" % kitfx("TF-OFF"))

    print("\n--- the 500 BPM repeat, pad-35 ---")
    tempo = lambda *ks: [float(e[1][0]) for k in ks for e in W(k) if e[0] == "TEMPO"]
    tempo_puts = lambda *ks: [e[1][3:] for k in ks for e in W(k)
                              if e[0] == "STATE" and e[1][:3] == ["put", "section", "tempo"]]
    A.check("⛔ pressed, the tempo bus carries 500 and nothing else",
            tempo("FAST-PRESS", "FAST-HELD", "FAST-KNOB") == [500.0],
            "the tempo bus: %s" % tempo("FAST-PRESS", "FAST-HELD", "FAST-KNOB"))
    A.check("⛔ ... the last step, step 3, plays over and over, at 30 ms a step, in the steps' place",
            moved("FAST-HELD", "FAST-KNOB") == [] and ons("FAST-HELD")[:1] == [(1, 20)]
            and 3 <= len(ons("FAST-HELD")) <= 7, "steps %s, note-ons %s"
            % (moved("FAST-HELD", "FAST-KNOB"), ons("FAST-HELD")))
    A.check("⛔ ... and its tails with it: one step at 120 BPM, told to c_sampler once",
            [f for k in ("FAST-PRESS", "FAST-HELD", "FAST-KNOB") for f in kitfx(k)]
            == [["tape", "125", "1"]], "KITFX %s" % [f for k in ("FAST-PRESS", "FAST-HELD",
                                                                 "FAST-KNOB") for f in kitfx(k)])
    rows = knob_rows("FAST-KNOB", "bpm")
    A.check("⛔ knob 1 turned does nothing: it is held at 500, its row says so",
            len(rows) == 1 and rows[0][1] == "500" and tempo("FAST-KNOB") == [],
            "rows %s, the tempo bus %s" % (rows, tempo("FAST-KNOB")))
    A.check("⛔ let go, the tempo bus carries what it was, 120, and nothing else",
            tempo("FAST-OFF", "FAST-KNOB2", "FAST-STOP") == [120.0],
            "the tempo bus: %s" % tempo("FAST-OFF", "FAST-KNOB2", "FAST-STOP"))
    A.check("... and the tails stop", kitfx("FAST-OFF") == [["tape-off"]],
            "KITFX %s" % kitfx("FAST-OFF"))
    rows = knob_rows("FAST-KNOB2", "bpm")
    A.check("⛔ knob 1 is held at 120 now: its turn moves nothing, its row says so",
            len(rows) == 1 and rows[0][1] == "120", "rows %s" % rows)
    A.check("⛔ nothing of it is put in the section: no draft of 500, and none of going back",
            tempo_puts("FAST-PRESS", "FAST-HELD", "FAST-KNOB", "FAST-OFF", "FAST-KNOB2",
                       "FAST-STOP") == [],
            "puts: %s" % tempo_puts("FAST-PRESS", "FAST-HELD", "FAST-KNOB", "FAST-OFF",
                                    "FAST-KNOB2", "FAST-STOP"))
    A.check("⛔ ... and the pattern goes on from the step it was pressed on: 1 2 3 after step 3",
            moved("FAST-OFF", "FAST-KNOB2")[:3] == [1, 2, 3],
            "steps %s" % moved("FAST-OFF", "FAST-KNOB2"))
    def lamp(k, role):
        fs = frames(k)
        return G.drum_page(fs[-1], lay, ROW)[2][role] if fs else "no frame"
    A.check("⛔ its lamp the repeat's purple, whiter while it is held, and no repeat pad's with it",
            (lamp("FAST-HELD", "fast"), lamp("FAST-STOP", "fast"), lamp("FAST-HELD", "rep"))
            == ({1: G.REP_HELD}, {1: G.REP_DIM}, {k: G.REP_DIM for k in range(1, 5)}),
            "held %s and let go %s; the repeat pads held %s"
            % (lamp("FAST-HELD", "fast"), lamp("FAST-STOP", "fast"), lamp("FAST-HELD", "rep")))

    print("\n--- the saved tempo, pad-38 ---")
    A.check("⛔ pressed while playing, step 1 sounds at once, within 5 ms, between two steps due",
            ons("RX-PRESS") != [], "before 5 ms: %s, after: %s" % (ons("RX-PRESS"), ons("RX-SOON")[:2]))
    U = lambda k: A.unsaved(by, WINDOWS, k)
    A.check("saved at 120 and moved to 200, the draft holds 200, unsaved",
            tempo_puts("RC-MOVE") == [["200"]] and U("RC-MOVE") == 1,
            "puts %s, unsaved %s" % (tempo_puts("RC-MOVE"), U("RC-MOVE")))
    got = [e[1] for e in W("RC-PRESS") if e[0] == "STATE" and e[1][:1] == ["restore"]]
    A.check("⛔ pressed: u_song hands back the saved tempo as a section starting does, restore tempo "
            "120, and no other part", got == [["restore", "tempo", "120"]], "restores %s" % got)
    A.check("⛔ ... the tempo bus carries it", tempo("RC-PRESS") == [120.0],
            "the tempo bus: %s" % tempo("RC-PRESS"))
    A.check("⛔ ... the draft takes it as any tempo change, and it is as saved again, it being the "
            "save's", tempo_puts("RC-PRESS") == [["120"]] and U("RC-PRESS") == 0,
            "puts %s, unsaved %s" % (tempo_puts("RC-PRESS"), U("RC-PRESS")))
    rows = knob_rows("RC-KNOB", "bpm")
    A.check("⛔ ... and knob 1 is held there: its turn moves nothing, its row says so",
            len(rows) == 1 and rows[0][1] == "120" and tempo("RC-KNOB") == [],
            "rows %s, the tempo bus %s" % (rows, tempo("RC-KNOB")))
    A.check("⛔ its lamp its own blue, bright while it is held; the release acts on nothing else",
            (lamp("RC-PRESS", "recall"), lamp("RC-OFF", "recall")) == ({1: G.RECALL_HELD},
                                                                       {1: G.RECALL_DIM})
            and tempo("RC-OFF") == [], "held %s and let go %s, the tempo bus %s"
            % (lamp("RC-PRESS", "recall"), lamp("RC-OFF", "recall"), tempo("RC-OFF")))

    print("\n--- a track's random pitch ---")
    got = [l[KITROLLED] for l in kitputs("ROLL")]
    A.check("⛔ rnd-pitch 1 1, sent to u_net over OSC as the phone sends it, is put with the song's sampler",
            got[:1] == [1], "flags: %s" % got)
    rolled = [p for pad, p in kits("RO-PLAY", "KITPITCH")]
    A.check("⛔ sixteen coins: c_sampler is told a pitch for the hits they play, within a track's range, "
            "not always the same", rolled and all(-12 <= p <= 12 for p in rolled) and len(set(rolled)) > 1
            and all(pad == 1 for pad, p in kits("RO-PLAY", "KITPITCH")),
            "pitches told: %s" % rolled)
    A.check("⛔ with no randomness every hit is back at its set pitch, 0: the last pitch told is it",
            kits("RO-BACK", "KITPITCH")[-1:] in ([[1, 0]], []) and (kits("RO-BACK", "KITPITCH")
                                                                    or [[1, rolled[-1]]])[-1][1] == 0
            and ons("RO-BACK") != [], "told %s after %s, note-ons %s"
            % (kits("RO-BACK", "KITPITCH"), rolled[-1:], ons("RO-BACK")))

    print("\n--- the disk ---")
    draft = os.path.join(opt.state, "cut-it-song-draft.txt")
    disk = read_key(draft)
    with open(draft, encoding="utf-8") as fh:
        whole = fh.read().splitlines()
    lines = [l for l in whole if l.split()[:1] == [KEY]]
    kitline = next((l.split()[1:] for l in whole if l.split()[:1] == ["sampler"]), None)
    kit = kitline and numbers(kitline)
    vol = list(seed[VOL:VOL + 16])
    pitch = list(seed[PITCH:PITCH + 16])
    vol[1], pitch[1] = -6, 7
    # the swing back at 50% (SW-STOP), sober again since TF-SOBER, the global last step at 3 since
    # LAST-3, track 1 muted and soloed since SOLO, track 4 fold since CHAR, the reverb gigaverb
    # since VTYPE, and track 1's random pitch on since ROLL
    A.check("⛔ the pattern reaches the song's draft as section 1's ONE drums line, its pattern, the "
            "tracks' last steps and the time signature as they ended, track 1 muted and soloed, and the "
            "song's sampler beside it, with its effects as seeded, track 4 fold, the reverb gigaverb, "
            "track 1's random pitch on, and the kit it plays, drums",
            disk is not None and len(lines) == 1 and disk[:CELLS] == final[:CELLS]
            and disk[LINE:FLAGGED] == one + one and kit is not None
            and kit[KITCHAR:KITCHAR + 16] == [1, 1, 1, 3] + [1] * 12 and kit[KITTYPE] == 1
            and kit[KITROLLED] == 1 and kitline[KITNAME] == "drums",
            "on disk: %s, kit %s" % (disk if disk is None else "%d values" % len(disk),
                                     kit if kit is None else "%d values, and %s" % (len(kit), kitline[KITNAME])))

    print("\n--- rush, knob 4, through the running patch ---")
    rush = lambda k: knob_rows(k, "rush")
    A.check("⛔ held at load: the tempo in force with its own rate in brackets, and the bus untouched",
            rush("RU-HELD") == [["rush", "120", "(1817)"]] and not tempo("RU-HELD"),
            "%s %s" % (rush("RU-HELD"), tempo("RU-HELD")))
    A.check("⛔ through it, live: the bus at the knob's own rate, its row in BPM",
            tempo("RU-LIVE") == [28.0] and rush("RU-LIVE") == [["rush", "28", "bpm"]],
            "%s %s" % (tempo("RU-LIVE"), rush("RU-LIVE")))
    A.check("⛔ and knob 1 is held there: its row reads 28, and the bus is untouched",
            knob_rows("RU-K1", "bpm") == [["bpm", "28", "(82)"]] and not tempo("RU-K1"),
            "%s %s" % (knob_rows("RU-K1", "bpm"), tempo("RU-K1")))
    A.check("⛔ past the handoff: the bus at 1000", tempo("RU-RACE", "RU-PAST") == [227.0, 1000.0],
            tempo("RU-RACE", "RU-PAST"))
    ru = kitfx("RU-PAST")
    span3 = 3 * 15000.0 / 227
    f0 = 1000.0 / span3
    at = math.log(100) / math.log(33000)
    want_hz = f0 * (22000 / f0) ** ((0.8 - at) / (1 - at))
    A.check("⛔ ... c_sampler told rush at the next step: the whole pattern, last step 3, as it ran at 227 BPM, at the "
            "knob's place between speed 1 and 22 kHz, and the row the same frequency, and the playhead still",
            ru[:1] and ru[0][0] == "rush" and ru[1:] == [["rush-mix", "1", "0"]] and abs(float(ru[0][1]) - span3) < 0.2
            and abs(float(ru[0][2]) - want_hz) < 0.01 * want_hz
            and rush("RU-PAST")[-1:] == [["rush", "%d" % (want_hz + 0.5), "Hz"]] and not moved("RU-LOOP"),
            "KITFX %s, want %.1f; row %s; the playhead %s" % (ru, want_hz, rush("RU-PAST"), moved("RU-LOOP")))
    pages = lambda *ks: [e[1] for k in ks for e in W(k) if e[0] == "MODE"]
    A.check("⛔ pad-38 while playing restarts on the start bus, and that's no PLAY: the page stays",
            pages("RX-PRESS", "RX-SOON", "RU-HOME") == [], pages("RX-PRESS", "RX-SOON", "RU-HOME"))
    A.check("⛔ pad-38: the loop off, the saved tempo, and the playhead moving again",
            kitfx("RU-HOME") == [["rush-off"]] and tempo("RU-HOME") == [120.0] and moved("RU-HOME"),
            "%s %s %s" % (kitfx("RU-HOME"), tempo("RU-HOME"), moved("RU-HOME")))
    A.check("⛔ and both knobs held there, whichever way they are turned",
            rush("RU-AFTER")[:1] == [["rush", "120", "(46k)"]] and knob_rows("RU-AFTER", "bpm")[:1] == [["bpm", "120", "(248)"]]
            and not tempo("RU-AFTER"), "%s %s %s" % (rush("RU-AFTER"), knob_rows("RU-AFTER", "bpm"), tempo("RU-AFTER")))
    A.check("⛔ none of rush was put in the section",
            not tempo_puts("RU-HELD", "RU-LIVE", "RU-K1", "RU-RACE", "RU-PLAY", "RU-PAST", "RU-LOOP", "RU-AGAIN"),
            tempo_puts("RU-HELD", "RU-LIVE", "RU-K1", "RU-RACE", "RU-PLAY", "RU-PAST", "RU-LOOP", "RU-AGAIN"))
    A.check("⛔ knob 1 turned through its hold takes the tempo back, on the record, and knob 4 is held at it",
            tempo("RU-K1-ON") == [103.0] and tempo_puts("RU-K1-ON") == [["103"]]
            and rush("RU-K4")[:1] == [["rush", "103", "(46k)"]] and not tempo("RU-K4"),
            "%s %s %s %s" % (tempo("RU-K1-ON"), tempo_puts("RU-K1-ON"), rush("RU-K4"), tempo("RU-K4")))

    was = moved("RB-PLAY", "RB-PAST")[-1:]
    A.check("⛔ the way down: the loop is asked where it is, and the steps land there: a tenth of the way round "
            "three steps is the first, so the next is the one before where they stopped",
            kitfx("RB-BACK")[-1:] == [["rush-back"]] and was and moved("RB-BACK")[:1] == [(was[0] - 2) % 3 + 1],
            "KITFX %s, stopped on %s, then %s" % (kitfx("RB-BACK"), was, moved("RB-BACK")))

    errs = [e[1] for k in order for e in W(k) if e[0] == "ERR"
            and ("c_steps" in e[1] or "layout-miss" in e[1] or "g_grid" in e[1])]
    A.check("nothing on err from c_steps, the layout or the page", not errs, errs)
    return A.report()


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
