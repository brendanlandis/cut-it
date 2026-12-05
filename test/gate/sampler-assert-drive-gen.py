#!/usr/bin/env python3
"""Generates the driver, the harness and the five samples for the sampler gate.

    sampler-assert-drive-gen.py OUT-DRIVE.pd OUT-HARNESS.pd STATEDIR WAVPATH

The harness holds c_sampler alone, told the kit drums at load as c_steps tells it, and
records its outlet~; the samples go where c_pad reads them, kits/drums/ in the
scratch state directory, which holds no kit of the Mac's. Pads 1, 5, 7, 9 and 10 only, so
the count c_sampler reports is a number no other run could give, and a pad with no
sample is there to be silent. Pad 5's is a quarter of the others' level, so the
distortion's scaling to a sample's peak shows, and 441 Hz, a hundred samples a
cycle, so a sound held at a rate of its own, the crush, shows as one that no
longer repeats. Pad 9's is a click and pad 10's a burst of pink noise, for the
reverb.

One recording, cut by time: each hit lands at a known instant after the
recording starts, and the analyzer reads a window inside each sample. The last
four windows of the first eight set a track's volume or pitch first, as c_steps does, then hit
it; the rest set its effects the same way: the distortion on pad 1, a delay on pad 7 at a tempo
of 240 off the tempo bus, and a delay with feedback on pad 1 whose level goes to 0 once its hit has
gone into it, so its echoes ring out; then the distortion again, pad 1 at half the drive, and
pad 5 through each of its four characters; then a hit told a length, a staccato pad's, that
falls silent at it, and a hit cut short, a drag pad's at the end of its steps; then the reverb, each of its three types in turn, the
plate, gigaverb and freeverb (Brendan, 2026-11-05): pad 10's send into it, a burst of pink noise,
whose tail is weighed as the research weighed the types' levels on Brendan's drums, then pad 9's,
a click, whose reverb is heard alone, so when it starts tells the engine; then the plate left for
freeverb while its tail rings, and a burst after; and a send of 0. Then the grid: pad 9's click
through its delay with feedback, at two tempos and note values, every repeat to be read where it
falls. Last, a held repeat's tails, as
c_steps tells them (Brendan, 2026-11-05): a hit under a hold, whose echo must never come; a tail
ringing silently under a hold and heard again after it; a loop's bursts in their place at their
level, a tempo moved under it each way; one tail that runs through a seam and both crossings; and a
reverb's tail looped, recorded after the holds before it. Then rush (Brendan, 2026-11-05): one cycle
of a tone frozen and looped at rates up to 20 kHz, a hit under it unheard, and the sampler back after.
"""
import math
import os
import random
import struct
import sys
import wave

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib_drive as D                                          # noqa: E402

GAP = 40
RATE = 44100

# The samples: a tone each on pads 1, 5 and 7, so the analyzer can tell them apart by pitch, pad
# 5's at a quarter of the others' level; a click on pad 9, one sample CLICK_S into silence, past
# c_pad's 2 ms dip and 1 ms rise, so what follows it is the reverb alone; and on pad 10 BURST_S
# of pink noise from there, its spectrum near enough a drum kit's that the reverb's types are as
# loud on it as on Brendan's drums, where a click or a tone is not: a click's flat top end makes
# gigaverb 2 to 3 dB quieter, a tone's tail rises and falls with the room's modes.
AMP = 0.25
SAMPLE_S = 0.3
SAMPLES = {1: 440.0, 5: 441.0, 7: 660.0, 9: "click", 10: "pink"}
AMPS = {5: AMP / 4}
CLICK_S, CLICK_AMP = 0.01, 0.5
BURST_S, BURST_SEED = 0.1, 20261105

# The driver's times, absolute from load. c_sampler reports its count at 2 s.
DSP_MS = 300
REC_MS = 2800
# writesf~ starts on the window's second body: 20 ms, then one GAP later.
REC_START_MS = REC_MS + 20 + GAP

# Each hit, in seconds after REC_MS: (window, [(offset_ms, pad, velocity)]).
SET_MS = 10
# The reverb's types, e_verb's type 0 to 2 (Brendan, 2026-11-05), a window of each from VERB_S;
# and, in RING, when the type changes after its first hit, and its second hit, late enough that
# the plate's tail is heard first for longer than e_tail's 300 ms, which a switch~ turned off at
# the change would cut.
TYPES = ["PLATE", "GIGA", "FREE"]
VERB_S = 21.0
RING_CHANGE_MS, RING_AGAIN_MS = 400, 900
# A hit's length, as c_steps tells a staccato pad's (pad <n> <velocity> <ms>), and how long
# after its hit a drag pad's is cut (cut <n>): each well inside the sample's 300 ms.
LENGTH_MS, CUT_MS = 100, 120
# The grid (Brendan, 2026-12-04: the delay "doesn't snap exactly to the grid"), from GRID_S: pad
# 9's click through its delay at feedback GRID_FEEDBACK, so every repeat after the first has been
# round the feedback, at a 1/32 at 240 BPM and a 1/16 triplet at 133, neither a whole number of
# samples: (window, seconds after GRID_S, BPM, the delay's time in steps as c_steps tells it,
# repeats measured). Each is told GRID_LEAD_MS before its hit, past the delay's 50 ms glide.
GRID_S = VERB_S + 14.0
GRID_LEAD_MS = 100
GRID_FEEDBACK = 60
GRID = [("GRID-32", 0.0, 240, 0.5, 6), ("GRID-TRIP", 0.7, 133, 2.0 / 3, 5)]
# A held repeat's tails, from TAPE_S. How long after a hit each hold begins, and how long it is.
TAPE_S = VERB_S + 16.0
TAPE_HIT_MS = 50
TAPE_HOLD_MS = 450
RING_HOLD_S, RING_HOLD_FOR_S = 0.85, 0.45
LOOP_S = 0.85
SEAM_S, SEAM_SPAN, SEAM_UNITS = 1.4, 1000.4, 8.0032
# Rush: from RUSH_S, after all that. When the loop starts after its hit, each rate's turn, and how far
# into the first a hit comes, in ms; and when, in s, the next hit that should be heard.
RUSH_S = TAPE_S + 17.0
RUSH_AT, RUSH_TURN, RUSH_HIT = 100, 200, 50
RUSH_RATES = [1000, 5000, 20000]
RUSH_CYCLE_MS = 1000.0 / 660.0
RUSH_BACK_S = 1.0
# The way down, how long after the hit the loop is let go. A slow loop's rate and how long it plays.
RUSH_DOWN_MS = 200
WHERE_HZ, WHERE_MS = 2, 300
# The top: each (rate, loop's gain, sine's gain), RUSH_TURN apart.
RUSH_TOP = [(12000, 0.5, 0), (16000, 0, 1), (19000, 0, 0.4), (19000, 0, 0)]
# ... and held again soon after, over the place the recording stopped and started
SEAM_AGAIN_S, SEAM_AGAIN_FOR_S, SEAM_AGAIN_SPAN, SEAM_AGAIN_UNITS = 0.15, 0.4, 300, 2.4
TAIL_HOLD_S, TAIL_SPAN = 0.5, 300
HITS = [
    ("FULL", 0.5, [(0, 1, 127)]),
    ("SOFT", 1.5, [(0, 7, 16)]),
    ("MISSING", 2.5, [(0, 3, 127)]),
    ("PAST", 3.0, [(0, 17, 127)]),
    ("ZERO", 3.5, [(0, 1, 0)]),
    ("RETRIG", 4.0, [(0, 1, 127), (50, 1, 127)]),
    ("VOL", 5.0, [(SET_MS, 1, 127)]),
    ("BOOST", 5.5, [(SET_MS, 1, 127)]),
    ("UP", 6.0, [(SET_MS, 7, 127)]),
    ("DOWN", 6.5, [(SET_MS, 7, 127)]),
    ("DIST", 7.5, [(SET_MS, 1, 127)]),
    ("DARK", 8.0, [(SET_MS, 1, 127)]),
    ("DRY", 8.5, [(SET_MS, 1, 127)]),
    ("ECHO", 9.0, [(SET_MS, 7, 127)]),
    ("TAIL-1", 10.5, [(SET_MS, 1, 127)]),
    ("HALF", 16.5, [(SET_MS, 1, 127)]),
    ("PEAK", 17.0, [(SET_MS, 5, 127)]),
    ("HARD", 17.5, [(SET_MS, 5, 127)]),
    ("FOLD", 18.0, [(SET_MS, 5, 127)]),
    ("CRUSH", 18.5, [(SET_MS, 5, 127)]),
    ("SOFT-AGAIN", 19.0, [(SET_MS, 5, 127)]),
    # pad 7, as it was once its delay went to 0: told a length, then cut
    ("LENGTH", 19.5, [(SET_MS, 7, 127, LENGTH_MS)]),
    ("CUT", 20.0, [(SET_MS, 7, 127)]),
] + [w for k, t in enumerate(TYPES) for w in (
    ("VERB-" + t, VERB_S + 2.0 * k, [(SET_MS, 10, 127)]),
    ("CLICK-" + t, VERB_S + 1.2 + 2.0 * k, [(SET_MS, 9, 127)]))] + [
    # the plate left for freeverb while it rings, a burst before the change and one after, and
    # freeverb's burst alone once the plate's tail has died and it has switched itself off
    ("RING", VERB_S + 6.0, [(SET_MS, 10, 127), (SET_MS + RING_AGAIN_MS, 10, 127)]),
    ("RING-REF", VERB_S + 11.0, [(SET_MS, 10, 127)]),
    ("VERB-OFF", VERB_S + 13.5, [(SET_MS, 10, 127)]),
] + [(name, GRID_S + at, [(GRID_LEAD_MS, 9, 127)]) for name, at, _, _, _ in GRID] + [
    # e_tape: what a hit does under a hold. c_steps says tape with the first replayed hit; here
    # the hold is told first, TAPE_HIT_MS before the hit, and let go before the echo would come.
    ("HOLD-HIT", TAPE_S, [(SET_MS + TAPE_HIT_MS, 7, 127)]),
    ("HOLD-AFTER", TAPE_S + 1.0, [(SET_MS, 7, 127)]),
    # a hit whose tail rings under a hold: echoes every 500 ms; held from after the first until
    # before the third
    ("RING-TAIL", TAPE_S + 2.0, [(SET_MS, 7, 127)]),
    ("RING-OFF", TAPE_S + 4.4, []),
    # the loop: a hit's one echo, then 1000 ms of tape held for 1000 ms' worth of steps, twice
    # round; then twice as fast for two rounds, then half as fast for one
    ("LOOP", TAPE_S + 5.0, [(SET_MS, 7, 127)]),
    ("LOOP-240", TAPE_S + 5.0 + LOOP_S + 2.0, []),
    ("LOOP-60", TAPE_S + 5.0 + LOOP_S + 3.0, []),
    ("LOOP-END", TAPE_S + 5.0 + LOOP_S + 5.0, []),
    # a tone with no gaps in it, echoes running on from each other, to look for a click in
    ("SEAM", TAPE_S + 11.0, [(SET_MS, 7, 127)]),
    ("SEAM-OFF", TAPE_S + 11.0 + SEAM_S + 1.2 + SEAM_AGAIN_S + SEAM_AGAIN_FOR_S, []),
    # a reverb's tail, a loop of it, after all those holds
    ("TAIL", TAPE_S + 15.0, [(SET_MS, 10, 127)]),
    # rush: pad 7's tone, one cycle of it frozen RUSH_AT in, at each rate in RUSH_RATES; a hit of
    # pad 5 under the first; and after the rush-off, pad 7 as it was
    ("RUSH", RUSH_S, [(SET_MS, 7, 127), (SET_MS + RUSH_AT + RUSH_HIT, 5, 127)]),
    ("RUSH-BACK", RUSH_S + RUSH_BACK_S, [(SET_MS, 7, 127)]),
    # a tail loop under it: pad 7's one echo, a second of tape with its first 250 ms last, rushed over
    ("RUSH-TAPE", RUSH_S + RUSH_BACK_S + 1.0, [(SET_MS, 7, 127)]),
    ("RUSH-TAPE-END", RUSH_S + RUSH_BACK_S + 4.0, []),
    # the way down: one cycle looped, let go slowly; then a slow loop, whose place can be read
    ("RUSH-DOWN", RUSH_S + RUSH_BACK_S + 5.0, [(SET_MS, 7, 127)]),
    ("RUSH-WHERE", RUSH_S + RUSH_BACK_S + 6.0, []),
    # the top: last, since it leaves the mix at nothing, as c_steps never does at a new capture
    ("RUSH-TOP", RUSH_S + RUSH_BACK_S + 7.0, [(SET_MS, 7, 127)]),
]
# What a window sends c_sampler before its hits, SET_MS before them: a track's volume
# in dB, -30 to +6, and its pitch in semitones, -12 to +12, as c_steps sends them.
SETS = {"VOL": ["vol 1 -6"], "BOOST": ["vol 1 6"], "UP": ["pitch 7 12"], "DOWN": ["pitch 7 -12"],
        # the distortion, as c_steps tells it (c_steps.lua's R.FX): driven all the way and mixed
        # all the way in, then darkened, then mixed out
        "DIST": ["vol 1 0", "drive 1 100", "dist 1 100"], "DARK": ["tone 1 0"],
        "DRY": ["dist 1 0"],
        # pad 7's delay: a half note, eight steps, at 240 BPM is 500 ms, at full level, one echo
        "ECHO": ["pitch 7 0", "delay-time 7 8", "feedback 7 0", "delay 7 100"],
        # pad 1's: the same half note, feedback 50, an echo each 500 ms at 0.475 of the last
        "TAIL-1": ["delay 7 0", "delay-time 1 8", "feedback 1 50", "delay 1 100"],
        # the distortion at half the drive on pad 1, its tone open again; then pad 5, a quarter
        # of pad 1's level, at the same drive and mix, soft as a track starts; then its
        # characters, as c_steps tells them: hard at drive 0, fold and crush at 50, and soft again
        "HALF": ["tone 1 100", "drive 1 50", "dist 1 100"],
        "PEAK": ["drive 5 50", "dist 5 100"], "HARD": ["char 5 2", "drive 5 0"],
        "FOLD": ["char 5 3", "drive 5 50"], "CRUSH": ["char 5 4"], "SOFT-AGAIN": ["char 5 1"],
        # each type at size 20, a decay of about 0.9 s, pad 9's send and pad 10's at 100
        "VERB-PLATE": ["verb-type 0", "size 20", "send 9 100", "send 10 100"],
        "VERB-GIGA": ["verb-type 1"], "VERB-FREE": ["verb-type 2"],
        # the plate at size 50, 2.2 s, so it is still ringing when the type changes to freeverb;
        # then freeverb alone at size 50, the level a hit after the change should have
        "RING": ["verb-type 0", "size 50"], "RING-REF": ["verb-type 2"],
        "VERB-OFF": ["send 9 0", "send 10 0", "size 20"],
        # pad 7's delay, four steps at 120 BPM, 500 ms, one echo
        "HOLD-HIT": ["delay-time 7 4", "feedback 7 0", "delay 7 100", "tape 1000 8"],
        "RING-TAIL": ["feedback 7 50"], "RING-OFF": ["feedback 7 0"],
        # echoes of its 0.3 s sample that start as the one before ends: 2.4 steps, feedback 100
        "SEAM": ["delay-time 7 2.4", "feedback 7 100"], "SEAM-OFF": ["feedback 7 0"],
        # a reverb's tail, at its size 20, and pad 7's delay off
        "TAIL": ["delay 7 0", "send 10 100"],
        "RUSH-TAPE": ["delay-time 7 4", "feedback 7 0", "delay 7 100"], "RUSH-TAPE-END": ["delay 7 0"]}
# What a window sends the tempo bus with its settings: 240 BPM, a step 62.5 ms.
TEMPO = {"ECHO": 240, "HOLD-HIT": 120, "LOOP-240": 240, "LOOP-60": 60, "LOOP-END": 120, "RUSH-TAPE": 120}
ECHO_BPM = 240
# What a window sends after its hit, (ms after the window, message): pad 1's level to 0 once its
# 0.3 s sample has gone into the delay, before the first echo.
AFTER = {"TAIL-1": [(SET_MS + 350, "delay 1 0")], "CUT": [(SET_MS + CUT_MS, "cut 7")], "RING": [(SET_MS + RING_CHANGE_MS, "verb-type 2")],
         "HOLD-HIT": [(SET_MS + TAPE_HOLD_MS, "tape-off")],
         "RING-TAIL": [(SET_MS + int(RING_HOLD_S * 1000), "tape 1000 8"),
                       (SET_MS + int((RING_HOLD_S + RING_HOLD_FOR_S) * 1000), "tape-off")],
         "LOOP": [(SET_MS + int(LOOP_S * 1000), "tape 1000 8")],
         "LOOP-END": [(100, "tape-off")],
         "SEAM": [(SET_MS + int(SEAM_S * 1000), "tape %g %g" % (SEAM_SPAN, SEAM_UNITS)),
                  (SET_MS + int((SEAM_S + 1.2) * 1000), "tape-off"),
                  (SET_MS + int((SEAM_S + 1.2 + SEAM_AGAIN_S) * 1000),
                   "tape %g %g" % (SEAM_AGAIN_SPAN, SEAM_AGAIN_UNITS)),
                  (SET_MS + int((SEAM_S + 1.2 + SEAM_AGAIN_S + SEAM_AGAIN_FOR_S) * 1000),
                   "tape-off")],
         "TAIL": [(SET_MS + int(TAIL_HOLD_S * 1000), "tape %d %g" % (TAIL_SPAN, TAIL_SPAN / 125.0)),
                  (SET_MS + int((TAIL_HOLD_S + 1.0) * 1000), "tape-off")],
         "RUSH": [(SET_MS + RUSH_AT, "rush %.5f %d" % (RUSH_CYCLE_MS, RUSH_RATES[0]))]
         + [(SET_MS + RUSH_AT + RUSH_TURN * k, "rush-rate %d" % hz)
            for k, hz in enumerate(RUSH_RATES) if k]
         + [(SET_MS + RUSH_AT + RUSH_TURN * len(RUSH_RATES), "rush-off")],
         "RUSH-TAPE": [(SET_MS + 750, "tape 1000 8"), (SET_MS + 850, "rush 15 66"), (SET_MS + 850, "tape-run 0"),
                       (SET_MS + 1050, "rush-off"), (SET_MS + 1050, "tape-run 1"), (SET_MS + 2500, "tape-off")],
         "RUSH-DOWN": [(SET_MS + RUSH_AT, "rush %.5f 1000" % RUSH_CYCLE_MS),
                       (SET_MS + RUSH_DOWN_MS, "rush-back")],
         "RUSH-WHERE": [(SET_MS, "rush 100 %d" % WHERE_HZ), (SET_MS + WHERE_MS, "rush-back")],
         "RUSH-TOP": [(SET_MS + RUSH_AT, "rush %.5f 1000" % RUSH_CYCLE_MS)]
         + [(SET_MS + RUSH_AT + RUSH_TURN * (k + 1), m) for k, t in enumerate(RUSH_TOP)
            for m in ("rush-rate %d" % t[0], "rush-mix %g %g" % t[1:])]
         + [(SET_MS + RUSH_AT + RUSH_TURN * (len(RUSH_TOP) + 1), "rush-off")]}
# The grid's windows: pad 9's delay at the window's tempo and time, its send to the reverb 0 since
# VERB-OFF. Half a repeat after the last one measured the feedback goes to 0, so the next starts
# from a line that has emptied; after the last window the level too, so nothing rings into the
# tails' windows.
for _name, _at, _bpm, _steps, _n in GRID:
    SETS[_name] = ["delay-time 9 %g" % _steps, "feedback 9 %d" % GRID_FEEDBACK, "delay 9 100"]
    TEMPO[_name] = _bpm
    AFTER[_name] = [(GRID_LEAD_MS + int((_n + 0.5) * _steps * 15000.0 / _bpm), "feedback 9 0")]
AFTER[GRID[-1][0]].append((700, "delay 9 0"))
STOP_S = RUSH_S + RUSH_BACK_S + 8.5
DONE_S = RUSH_S + RUSH_BACK_S + 9.0


def hit_time(at_s, off_ms=0):
    """A hit's time in the recording, in seconds: its window's body fires 20 ms
    after the window, plus its offset (lib_drive)."""
    return (REC_MS + at_s * 1000 + 20 + off_ms - REC_START_MS) / 1000.0


def pink(n):
    """n samples of pink noise, peak 0.5, the same every run: Paul Kellet's economy filter on
    seeded white noise."""
    r = random.Random(BURST_SEED)
    b0 = b1 = b2 = 0.0
    out = []
    for _ in range(n):
        w = r.uniform(-1, 1)
        b0 = 0.99765 * b0 + w * 0.0990460
        b1 = 0.96300 * b1 + w * 0.2965164
        b2 = 0.57000 * b2 + w * 1.0526913
        out.append(b0 + b1 + b2 + w * 0.1848)
    top = max(abs(v) for v in out)
    return [0.5 * v / top for v in out]


def write_samples(statedir):
    d = os.path.join(statedir, "kits", "drums")
    os.makedirs(d, exist_ok=True)
    n = int(SAMPLE_S * RATE)
    for pad, hz in SAMPLES.items():
        if hz == "click":
            at = int(CLICK_S * RATE)
            frames = b"".join(struct.pack("<h", int(32767 * CLICK_AMP) if i == at else 0)
                              for i in range(n))
        elif hz == "pink":
            x = pink(int(BURST_S * RATE))
            at = int(CLICK_S * RATE)
            frames = b"".join(struct.pack("<h", int(32767 * x[i - at]) if 0 <= i - at < len(x)
                                          else 0) for i in range(n))
        else:
            amp = AMPS.get(pad, AMP)
            frames = b"".join(struct.pack("<h", int(32767 * amp * math.sin(2 * math.pi * hz * i
                                                                           / RATE)))
                              for i in range(n))
        with wave.open(os.path.join(d, "%02d.wav" % pad), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes(frames)


def _seq(wav):
    at = lambda s: REC_MS + int(s * 1000)
    seq = [
        (DSP_MS, "DSP", ["\\; pd dsp 1"], GAP),
        # The open before the start: writesf~ writes nothing to a file it was never given.
        (REC_MS, "REC", ["\\; sampler-cmd open %s" % wav, "\\; sampler-cmd start"], GAP),
    ]
    for name, s, hits in HITS:
        seq.append((at(s), name, [(0, "\\; tempo %d" % TEMPO[n]) for n in [name] if n in TEMPO]
                    + [(0, "\\; sampler-pad %s" % m) for m in SETS.get(name, [])]
                    + [(h[0], "\\; sampler-pad pad %s" % " ".join("%d" % v for v in h[1:])) for h in hits]
                    + [(off, "\\; sampler-pad %s" % m) for off, m in AFTER.get(name, [])],
                    GAP))
    # Stop before quit: writesf~ fixes up the WAV header on stop.
    seq.append((at(STOP_S), "STOP", ["\\; sampler-cmd stop"], GAP))
    seq.append((at(DONE_S), "DONE", [], GAP))
    return seq


BLURB = ("sampler-assert-drive -- GENERATED by sampler-assert-drive-gen.py. Do not edit this "
         "file. It plays c_sampler in the harness beside it: a full hit \\, a soft hit \\, "
         "a pad with no sample \\, pad 17 \\, velocity 0 and a retrigger \\, then a "
         "track's volume down and up and its pitch up and down \\, then its distortion \\, "
         "a delay \\, a delay's tail \\, the distortion's drive and its characters \\, "
         "a hit told a length and one cut \\, the reverb \\, each of its three types \\, "
         "a delay's repeats on the grid \\, a held repeat's tails and rush \\, while the harness records c_sampler's output.")

NOTES = [
    "Run it through test/gate/sampler-assert.sh \\, which loads the harness beside it "
    "and writes the samples: on its own this drives receives nothing listens to.",
]

HARNESS_BLURB = (
    "sampler-assert-harness -- GENERATED by sampler-assert-drive-gen.py. Do not edit this "
    "file. It holds c_sampler alone \\, told the kit drums at load \\, and records its "
    "outlet~. sampler-pad and sampler-cmd are "
    "bare globals outside the C-2 allowlist: this file exists only in a scratch "
    "directory.")


def write_harness(path, statedir):
    B, C = [], []

    def obj(x, y, s):
        B.append("#X obj %d %d %s;" % (x, y, s)); return len(B) - 1

    B.append("#X text 20 20 %s, f 92;" % HARNESS_BLURB)
    pad = obj(20, 260, "r sampler-pad")
    sampler = obj(20, 300, "c_sampler %s" % statedir)
    load = obj(300, 180, "loadbang")
    B.append("#X msg 300 220 kit drums;")
    which = len(B) - 1
    cmd = obj(600, 260, "r sampler-cmd")
    wsf = obj(400, 340, "writesf~ 1")
    at = obj(100, 340, "print RUSHAT")
    C += [(pad, 0, sampler, 0), (sampler, 0, wsf, 0), (cmd, 0, wsf, 0), (sampler, 1, at, 0),
          (load, 0, which, 0), (which, 0, sampler, 0)]
    out = ["#N canvas 20 20 1200 600 12;"] + B + ["#X connect %d %d %d %d;" % t for t in C]
    with open(path, "w") as fh:
        fh.write("\n".join(out) + "\n")
    return len(B), len(C)


if __name__ == "__main__":
    if len(sys.argv) < 5:
        sys.exit("usage: sampler-assert-drive-gen.py OUT-DRIVE.pd OUT-HARNESS.pd STATEDIR "
                 "WAVPATH  (run it through test/gate/sampler-assert.sh)")
    w, b, c = D.build(sys.argv[1], _seq(sys.argv[4]), tag="KIT", taps=["err"],
                      quit_ms=REC_MS + int((DONE_S + 0.5) * 1000), blurb=BLURB, notes=NOTES)
    print("%s  %d windows  %d boxes  %d connects" % (sys.argv[1], w, b, c))
    hb, hc = write_harness(sys.argv[2], sys.argv[3])
    print("%s  c_sampler + writesf~  %d boxes  %d connects" % (sys.argv[2], hb, hc))
    write_samples(sys.argv[3])
    print("samples for pads %s in %s" % (sorted(SAMPLES), sys.argv[3]))
