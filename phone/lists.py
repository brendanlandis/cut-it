#!/usr/bin/env python3
"""The phone's choice lists and ranges, written from the Lua that takes them.

    python3 phone/lists.py            write phone/CutIt/Lists.swift
    python3 phone/lists.py --print    print it instead

The app sends a key, a mode, a drum effect's character, note or feel and the reverb's type as its place
in a list, and a volume, a pitch or a scaled control as a fraction of a range. The Lua that takes them
names each list and range once (c_melody, c_steps, u_voices, u_song); this writes them into the app as
Swift constants, so a list reordered or grown in the Lua moves the app with it: run this, and build the
app. state-at.py does the same for the states the patch sends back. cut-it/phone-lists-from-the-lua.
"""
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "phone", "CutIt", "Lists.swift")
# The Lua the gates run, test/gate/lib_scratch.py's: LUA= points a run at another.
LUA_BIN = os.environ.get("LUA") or shutil.which("lua5.4") or shutil.which("lua") or "lua"

# Each constant: its Swift name, its kind, the Lua module and the expression there that holds it, and
# what the app's doc comment says of it.
#   words   a list of words
#   names   a list of { name, ... } entries: their names
#   ints    a table of a word to a whole number, in sorted order
#   ranges  a table of a word to { lowest, highest }, in sorted order
#   range   two numbers, lowest and highest
#   lists   a table of a word to a list of words, in sorted order
#   set     a table of words to true: those words, in the order of the list named after the colon
#   int     a whole number
CONSTANTS = [
    ("keys", "words", "c_melody", "R.KEYS", "A song's key, sent as its place, 1 the first."),
    ("modes", "names", "c_melody", "R.MODES", "A song's mode, sent as its place, 1 the first."),
    ("scaled", "ranges", "c_melody", "R.SCALED",
     "The generator's controls with a scale of their own, lowest and highest; the rest are 0 to 100."),
    ("chars", "words", "c_steps", "R.CHARS",
     "A drum track's distortion character, sent as its place, 1 the first."),
    ("noteNames", "words", "c_steps", "R.NOTE_NAMES",
     "A drum track's delay time as a note value, sent as its place, 1 the first."),
    ("feelNames", "words", "c_steps", "R.FEEL_NAMES",
     "A drum track's delay feel, sent as its place, 1 the first."),
    ("verbTypes", "words", "c_steps", "R.VERB_TYPES",
     "The kit's reverb engine, sent as its place, 0 the first."),
    ("vol", "range", "c_steps", "{ R.VOL_MIN, R.VOL_MAX }", "A drum track's volume, in dB."),
    ("pitch", "range", "c_steps", "{ R.PITCH_MIN, R.PITCH_MAX }", "A drum track's pitch, in semitones."),
    ("behaviors", "words", "u_voices", "R.BEHAVIORS", "What a voice does."),
    ("instruments", "words", "u_voices", "R.INSTRUMENTS", "What a voice plays on."),
    ("room", "ints", "u_voices", "R.ROOM",
     "How many voices a behavior takes; one not here takes any number."),
    ("plays", "lists", "u_voices", "R.PLAYS",
     "What each behavior plays on, in the order a new voice starts on them: the first no other voice has."),
    ("hardware", "set", "u_voices", "R.HARDWARE:R.INSTRUMENTS",
     "The instruments that are one voice's: the app asks before a second voice takes one."),
    ("setlistSize", "int", "u_song", "R.KEYS", "How many songs a setlist holds: one an Organelle key."),
]

LUA = r"""
local function out(...) print(table.concat({ ... }, "\t")) end
local function sorted(t)
  local ks = {}
  for k in pairs(t) do ks[#ks + 1] = k end
  table.sort(ks)
  return ks
end
local mods = {}
for spec in string.gmatch(os.getenv("LISTS"), "[^\n]+") do
  local name, kind, mod, expr = spec:match("^(%S+)\t(%S+)\t(%S+)\t(.+)$")
  mods[mod] = mods[mod] or dofile("Cut It/" .. mod .. ".lua")
  local function get(e) return assert(load("return " .. e, e, "t", { R = mods[mod] }))() end
  local order
  if kind == "set" then expr, order = expr:match("^(.-):(.+)$") end
  local v = get(expr)
  if v == nil then error(mod .. ".lua has no " .. expr) end
  if kind == "words" then
    out(name, table.unpack(v))
  elseif kind == "names" then
    local t = {}
    for i, e in ipairs(v) do t[i] = e[1] end
    out(name, table.unpack(t))
  elseif kind == "ints" or kind == "lists" or kind == "ranges" then
    for _, k in ipairs(sorted(v)) do
      local e = v[k]
      if type(e) == "table" then out(name, k, table.unpack(e)) else out(name, k, e) end
    end
  elseif kind == "range" then
    out(name, v[1], v[2])
  elseif kind == "set" then
    local t = {}
    for _, k in ipairs(get(order)) do if v[k] then t[#t + 1] = k end end
    out(name, table.unpack(t))
  elseif kind == "int" then
    out(name, v)
  else
    error("no kind " .. kind)
  end
end
"""


def read():
    """{name: [rows of words]}, from the Lua itself."""
    specs = "\n".join("\t".join((name, kind, mod, expr)) for name, kind, mod, expr, _ in CONSTANTS)
    try:
        run = subprocess.run([LUA_BIN, "-e", LUA], cwd=ROOT, capture_output=True, text=True,
                             env=dict(os.environ, LISTS=specs))
    except OSError as e:
        sys.exit("lists: no Lua: %s" % e)
    if run.returncode != 0:
        sys.exit("lists: lua failed: %s" % run.stderr.strip())
    got = {}
    for line in run.stdout.splitlines():
        name, *rest = line.split("\t")
        got.setdefault(name, []).append(rest)
    return got


def word(s):
    return '"%s"' % s.replace("\\", "\\\\").replace('"', '\\"')


def whole(s, what):
    try:
        n = float(s)
    except ValueError:
        n = None
    if n is None or n != int(n):
        sys.exit("lists: %s: %r is no whole number" % (what, s))
    return int(n)


def swift(name, kind, rows):
    """The Swift declaration of one constant."""
    if kind in ("words", "names", "set"):
        (row,) = rows
        return "static let %s = [%s]" % (name, ", ".join(word(w) for w in row))
    if kind == "ints":
        return "static let %s: [String: Int] = [%s]" % (
            name, ", ".join("%s: %d" % (word(k), whole(v, name)) for k, v in rows))
    if kind == "ranges":
        return "static let %s: [String: ClosedRange<Int>] = [%s]" % (
            name, ", ".join("%s: %d...%d" % (word(k), whole(lo, name), whole(hi, name)) for k, lo, hi in rows))
    if kind == "range":
        ((lo, hi),) = rows
        return "static let %s = %d...%d" % (name, whole(lo, name), whole(hi, name))
    if kind == "lists":
        body = ",\n".join("        %s: [%s]" % (word(k), ", ".join(word(w) for w in ws)) for k, *ws in rows)
        return "static let %s: [String: [String]] = [\n%s,\n    ]" % (name, body)
    if kind == "int":
        ((n,),) = rows
        return "static let %s = %d" % (name, whole(n, name))
    sys.exit("lists: no kind %s" % kind)


def render():
    got = read()
    lines = ["// Written by phone/lists.py from the Lua that takes each choice: don't edit it.",
             "// The choices the app offers, in the Lua's own order, and the ranges it scales to.",
             "",
             "enum Lists {"]
    for name, kind, mod, expr, doc in CONSTANTS:
        rows = got.get(name)
        if not rows:
            sys.exit("lists: %s.lua gave nothing for %s" % (mod, expr))
        source = expr.split(":")[0].strip("{} ").replace(", ", " to ")
        lines.append("    /// %s %s.lua's %s." % (doc, mod, source))
        lines.append("    " + swift(name, kind, rows))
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
