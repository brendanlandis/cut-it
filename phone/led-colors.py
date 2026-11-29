#!/usr/bin/env python3
"""The Launchpad's lights for the app's info screens, written from the patch that paints them.

    python3 phone/led-colors.py            write phone/CutIt/LedColors.swift
    python3 phone/led-colors.py --print    print it instead

g_grid paints the Launchpad from its own RGB table (Cut It/g_grid.pd, array define $0-rgb), and
g_grid.lua names its entries (R.PAD, R.LEVEL, R.PATCH...). The app's info screens draw the same
pages, so this writes both as Swift: a color changed in the patch moves the app's with it, run this,
and build the app. test/gate/app-assert.py fails while the file is behind. ref/device/phone.md,
*The info screens*.
"""
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "phone", "CutIt", "LedColors.swift")
PATCH = os.path.join(ROOT, "Cut It", "g_grid.pd")
LUA_BIN = os.environ.get("LUA") or shutil.which("lua5.4") or shutil.which("lua") or "lua"

# g_grid.lua's names the info screens paint with.
NAMES = ["DARK", "DIM", "PLAYHEAD", "WHITE", "LEVEL", "QUARTER", "PAD", "PAD_ON", "BLUE", "REP",
         "REP_HELD", "RECALL", "RECALL_HELD", "PATCH"]

LUA = r"""
local R = dofile("Cut It/g_grid.lua")
for name in string.gmatch(os.getenv("LED_NAMES"), "%S+") do print(name, tostring(R[name])) end
"""


def camel(name):
    """PAD_ON as padOn."""
    head, *rest = name.lower().split("_")
    return head + "".join(w.capitalize() for w in rest)


def table():
    """g_grid.pd's RGB entries, each (red, green, blue), 0 to 127."""
    text = open(PATCH, encoding="utf-8").read()
    m = re.search(r"\n#X msg \d+ \d+ ([\d ]+);\n#X obj \d+ \d+ array set \\\$0-rgb;", text)
    if not m:
        sys.exit("led-colors: no RGB table in g_grid.pd")
    v = [int(x) for x in m.group(1).split()]
    if len(v) % 3:
        sys.exit("led-colors: g_grid.pd's RGB table is %d numbers, not threes" % len(v))
    return [tuple(v[i:i + 3]) for i in range(0, len(v), 3)]


def names():
    try:
        run = subprocess.run([LUA_BIN, "-e", LUA], cwd=ROOT, capture_output=True, text=True,
                             env=dict(os.environ, LED_NAMES=" ".join(NAMES)))
    except OSError as e:
        sys.exit("led-colors: no Lua: %s" % e)
    if run.returncode != 0:
        sys.exit("led-colors: lua failed: %s" % run.stderr.strip())
    out = []
    for line in run.stdout.splitlines():
        name, value = line.split("\t")
        if not re.fullmatch(r"\d+", value):
            sys.exit("led-colors: g_grid.lua has no R.%s" % name)
        out.append((name, int(value)))
    return out


def render():
    rgb = table()
    lines = ["// Written by phone/led-colors.py from Cut It/g_grid.pd's RGB table and g_grid.lua's names: don't",
             "// edit it.",
             "",
             "/// A Launchpad light as g_grid paints it: a palette index below 128, and 128 + k for entry k of",
             "/// g_grid.pd's RGB table, each part 0 to 127.",
             "enum Led {",
             "    static let rgb: [(Int, Int, Int)] = ["]
    for k in range(0, len(rgb), 4):
        lines.append("        " + " ".join("(%d, %d, %d)," % c for c in rgb[k:k + 4]))
    lines.append("    ]")
    for name, value in names():
        if value >= 128 and value - 128 >= len(rgb):
            sys.exit("led-colors: R.%s is %d, past g_grid.pd's table" % (name, value))
        lines.append("    static let %s = %d" % (camel(name), value))
    lines.append("}")
    return "\n".join(lines) + "\n"


def main():
    text = render()
    if "--print" in sys.argv[1:]:
        sys.stdout.write(text)
        return
    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write(text)
    print("wrote %s" % os.path.relpath(OUT, ROOT))


if __name__ == "__main__":
    main()
