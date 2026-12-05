#!/usr/bin/env python3
"""The no-lua alarm's analyzer -- ref/conventions.md, C-12. Reads a capture on stdin.

⛔ WHAT THIS IS FOR: the only alarm for a component whose Lua never loaded is its u_nolua, and
before this gate nothing made one fire, so a copy corded wrong stayed silent on the device
(the refactor audit, 2026-11-28). scratch-gates.py breaks every rule file in a copy and boots it;
each Lua component must then say fail <component> no-lua on err, by its own name, once (Brendan,
2026-11-28: break every component's Lua, not the abstraction alone, since the cords are what was
never proved).

The components are named twice, on purpose: COMPONENTS below, updated by hand when one is added, and
the faces on disk, each <component>-lua.pd_lua. A component added with Lua and no u_nolua fails here.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib_assert as A                                         # noqa: E402
import lib_pd                                                  # noqa: E402

TAG = "NOLUA"
WINDOWS = ["BOOTED", "DONE"]
# Every component with rules in Lua, which is every component with a face (C-12), and how many copies
# of it the patch runs: c_melody eight times, melody and melody-2 to melody-8, one an engine (H.ENGINES,
# 2026-11-28: every row can be a line of its own), and c_steps four times, drums to drums-4, one a
# sequencer patch (H.SAMPLERS, 2026-11-29), each with its own alarm. Exact, as the MIDI
# inventory's counts are: grown deliberately, never to make a red run green.
COPIES = {"c_melody": 8, "c_steps": 4, "c_synth": 1, "g_grid": 1, "m_nano": 1, "m_organelle": 1,
          "u_map": 1, "u_once": 1, "u_patches": 1, "u_perform": 1, "u_song": 1, "u_sound": 1,
          "u_tempo": 1}
COMPONENTS = sorted(COPIES)
PATCH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "Cut It")


def static():
    print("--- every Lua component carries its own alarm (no Pd) ---")
    faces = sorted(n[:-len("-lua.pd_lua")] for n in os.listdir(PATCH) if n.endswith("-lua.pd_lua"))
    A.check("the faces on disk are the components this gate expects, %d" % len(COMPONENTS),
            faces == COMPONENTS, "faces %s, expected %s" % (faces, COMPONENTS))
    wrong = {}
    for m in faces:
        boxes = [ln for ln in lib_pd.read(os.path.join(PATCH, m + ".pd"))
                 if re.match(r"^#X obj \d+ \d+ u_nolua\b", ln)]
        if boxes != [b for b in boxes if b.endswith(" u_nolua %s;" % m)] or len(boxes) != 1:
            wrong[m] = boxes
    A.check("each holds one [u_nolua <its own name>]", not wrong, wrong)
    left = {}
    for m in faces:
        old = [ln for ln in lib_pd.read(os.path.join(PATCH, m + ".pd")) if "no-lua" in ln
               and ln.startswith("#X msg")]
        if old:
            left[m] = old
    A.check("... and no copy of the old boxes' message", not left, left)
    boxes = {m: 0 for m in faces}
    for n in os.listdir(PATCH):
        if n.endswith(".pd"):
            for ln in lib_pd.read(os.path.join(PATCH, n)):
                hit = re.match(r"^#X obj \d+ \d+ (\S+?)[ ;,]", ln)
                if hit and hit.group(1) in boxes:
                    boxes[hit.group(1)] += 1
    A.check("the patch runs each as many times as COPIES says", boxes == COPIES,
            "boxes %s" % {m: n for m, n in boxes.items() if n != COPIES.get(m)})


def main():
    static()
    cap = A.require_capture(sys.stdin.read())
    print("\n--- every component's Lua broken: each says so, by name, once a copy ---")
    order, by = A.parse(cap, TAG)
    A.check("the driver reached every window", order == WINDOWS, order)
    said = [v[1] for k in ["PRE"] + order for kind, v in by.get(k, [])
            if kind == "ERR" and v[:1] == ["fail"] and v[2:] == ["no-lua"]]
    A.check("the boot ran: something said no-lua at all", said, "nothing on err said no-lua")
    A.check("⛔ every Lua component says fail <component> no-lua, and nothing else does",
            sorted(set(said)) == COMPONENTS,
            "missing %s, unexpected %s" % (sorted(set(COMPONENTS) - set(said)),
                                           sorted(set(said) - set(COMPONENTS))))
    off = {m: said.count(m) for m in set(said) | set(COMPONENTS) if said.count(m) != COPIES.get(m)}
    A.check("... once for each copy the patch runs (c_melody eight times, c_steps four)", not off,
            "said %s" % off)
    sys.exit(A.report())


if __name__ == "__main__":
    main()
