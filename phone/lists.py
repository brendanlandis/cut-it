#!/usr/bin/env python3
"""The phone's choice lists and ranges, written from the Lua that takes them.

    python3 phone/lists.py            write phone/CutIt/Lists.swift
    python3 phone/lists.py --print    print it instead

The app sends a key, a mode, a drum effect's character, note or feel and the reverb's type as its place
in a list, and a volume, a pitch or a scaled control as a fraction of a range. The Lua that takes them
names each list and range once (c_melody, c_steps, u_patches, u_song); this writes them into the app as
Swift constants, so a list reordered or grown in the Lua moves the app with it: run this, and build the
app. state-at.py does the same for the states the patch sends back. test/gate/app-assert.py fails while
the file is behind, and when the app sends a place or offers a list of its own. ref/device/phone.md,
*The app's choices come from the Lua*.
"""
import os
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "phone", "CutIt", "Lists.swift")
# The Lua the gates run, test/gate/lib_scratch.py's: LUA= points a run at another.
LUA_BIN = os.environ.get("LUA") or shutil.which("lua5.4") or shutil.which("lua") or "lua"

# Each constant: its Swift name, its kind, the component whose Lua holds it and the expression there that holds it, what
# the app's doc comment says of it, and for a list of choices, the lowest and highest place the Lua
# takes, an expression too.
#   choices  a list of words, or of { name, ... } entries, sent as a place: Choices(first:names:), the
#            first its lowest place, and its places as many as its words, or lists.py fails
#   words    a list of words
#   numbers  a list of whole numbers
#   ints     a table of a word to a whole number, in sorted order
#   names    a table of a word to a word, in sorted order
#   ranges   a table of a word to { lowest, highest }, in sorted order
#   range    two numbers, lowest and highest
#   lists    a table of a word to a list of words, in sorted order
#   set      a table of words to true: those words, in the order of the list named after the colon
#   int      a whole number
# A choice's places: its R.FX range where c_steps keeps one (fx), else what the rule that takes it
# holds it to: c_melody's set_key and set_mode, 1 to the list's length, and c_steps' set_verb_type,
# 0 to one less.
CONSTANTS = [
    ("keys", "choices", "c_melody", "R.KEYS", "A song's key, and a note's pitch class, C first.",
     "{ 1, #R.KEYS }"),
    ("modes", "choices", "c_melody", "R.MODES", "A song's mode.", "{ 1, #R.MODES }"),
    ("rollLast", "range", "c_melody", "{ 1, R.STEPS }",
     "The notes line's loop, in steps: as many as the piano roll has columns."),
    ("scaled", "ranges", "c_melody", "R.SCALED",
     "The generator's controls with a scale of their own, lowest and highest; the rest are 0 to 100."),
    ("chars", "choices", "c_steps", "R.CHARS", "A drum track's distortion character.", 'fx("char")'),
    ("noteNames", "choices", "c_steps", "R.NOTE_NAMES", "A drum track's delay time as a note value.",
     'fx("note")'),
    ("feelNames", "choices", "c_steps", "R.FEEL_NAMES", "A drum track's delay feel.", 'fx("feel")'),
    ("verbTypes", "choices", "c_steps", "R.VERB_TYPES", "The sampler's reverb types.",
     "{ 0, #R.VERB_TYPES - 1 }"),
    ("padModes", "choices", "c_steps", "R.MODES", "How a drum track's sample plays: trigger, drag or staccato.",
     "{ 1, #R.MODES }"),
    ("staccato", "range", "c_steps", "{ R.STACCATO_MIN, R.STACCATO_MAX }",
     "How much of its step a drum track's staccato hit sounds for, in percent."),
    ("vol", "range", "c_steps", "{ R.VOL_MIN, R.VOL_MAX }", "A drum track's volume, in dB."),
    ("pitch", "range", "c_steps", "{ R.PITCH_MIN, R.PITCH_MAX }", "A drum track's pitch, in semitones."),
    ("trackLast", "range", "c_steps", "{ 1, R.STEPS }", "A drum track's own last step."),
    ("swing", "range", "c_steps", "{ R.SWING_MIN, R.SWING_MAX }", "The swing, in percent."),
    ("timeTop", "range", "c_steps", "{ 1, R.MAX_NUM }", "The time signature's top number."),
    ("tempo", "range", "u_tempo", "{ R.MIN, R.MAX }", "The tempo, in BPM, as u_tempo holds it."),
    ("behaviors", "words", "u_patches", "R.BEHAVIORS", "What a patch does."),
    ("shown", "names", "u_patches", "R.SHOWN", "A behavior's name on screen, where it isn't its own."),
    ("instruments", "words", "u_patches", "R.INSTRUMENTS", "What a patch plays on."),
    ("noPresets", "words", "u_sound", "R.NO_PRESETS", "The behaviors with no presets of their own."),
    ("room", "ints", "u_patches", "R.ROOM",
     "How many patches a behavior takes; one not here takes any number."),
    ("plays", "lists", "u_patches", "R.PLAYS",
     "What each behavior plays on, in the order a new patch starts on them: the first no other patch has."),
    ("hardware", "set", "u_patches", "R.HARDWARE:R.INSTRUMENTS",
     "The instruments that are one patch's: the app asks before a second patch takes one."),
    ("sectionLength", "range", "u_song", "{ 0, R.MAX_LENGTH }", "A section's cycles, each one pass from its first step to its last, 0 a loop."),
    ("setlistSize", "int", "u_song", "R.KEYS", "How many songs a setlist holds: one an Organelle key."),
    ("families", "words", "u_sound", "R.FAMILIES",
     "The families the DX7 library's voices are listed in, each voice's sent as its place, 1 the first."),
    ("voiceParams", "words", "u_sound", "R.VOICE_NAMES",
     "A DX7 voice's settings, in the DX7's order: the voice's state sends them so, and a control names one."),
    ("voiceTops", "numbers", "u_sound", "R.VOICE_TOPS", "Each of those settings' highest, from 0."),
    ("lfoWaves", "words", "u_sound", "R.LFO_WAVES", "A DX7 voice's LFO waves, by their values from 0."),
    ("curves", "words", "u_sound", "R.CURVES", "A DX7 operator's keyboard scaling curves, by their values from 0."),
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
  local name, kind, mod, expr, span = (spec .. "\t"):match("^(%S+)\t(%S+)\t(%S+)\t([^\t]+)\t([^\t]*)")
  mods[mod] = mods[mod] or dofile("Cut It/" .. mod .. ".lua")
  local R = mods[mod]
  -- An effect's lowest and highest, as c_steps' R.FX holds them.
  local function fx(field)
    for _, f in ipairs(R.FX or {}) do if f[1] == field then return { f[2], f[3] } end end
    error(mod .. ".lua's R.FX has no " .. field)
  end
  local function get(e) return assert(load("return " .. e, e, "t", { R = R, fx = fx }))() end
  local order
  if kind == "set" then expr, order = expr:match("^(.-):(.+)$") end
  local v = get(expr)
  if v == nil then error(mod .. ".lua has no " .. expr) end
  if kind == "words" or kind == "numbers" then
    out(name, table.unpack(v))
  elseif kind == "choices" then
    local t = {}
    for i, e in ipairs(v) do t[i] = type(e) == "table" and e[1] or e end
    local lo, hi = table.unpack(get(span))
    if hi - lo + 1 ~= #t then
      error(string.format("%s.lua's %s has %d, and %s takes %s to %s", mod, expr, #t, span, lo, hi))
    end
    out(name, lo, table.unpack(t))
  elseif kind == "ints" or kind == "names" or kind == "lists" or kind == "ranges" then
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
    specs = "\n".join("\t".join((name, kind, mod, expr, (span or [""])[0]))
                      for name, kind, mod, expr, _, *span in CONSTANTS)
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


def wrapped(head, items):
    """head [items], across lines where it is long."""
    one = "%s[%s]" % (head, ", ".join(items))
    if len(one) <= 110:
        return one
    lines, cur = [], ""
    for i in items:
        if cur and len(cur) + len(i) + 2 > 108:
            lines.append(cur + ",")
            cur = ""
        cur = cur + ", " + i if cur else i
    lines.append(cur)
    return "%s[\n%s,\n    ]" % (head, "\n".join("        " + l for l in lines))


def swift(name, kind, rows):
    """The Swift declaration of one constant."""
    if kind in ("words", "set"):
        (row,) = rows
        return wrapped("static let %s = " % name, [word(w) for w in row])
    if kind == "numbers":
        (row,) = rows
        return wrapped("static let %s: [Int] = " % name, [str(whole(n, name)) for n in row])
    if kind == "choices":
        ((first, *names),) = rows
        return "static let %s = Choices(first: %d, names: [%s])" % (
            name, whole(first, name), ", ".join(word(w) for w in names))
    if kind == "ints":
        return "static let %s: [String: Int] = [%s]" % (
            name, ", ".join("%s: %d" % (word(k), whole(v, name)) for k, v in rows))
    if kind == "names":
        return "static let %s: [String: String] = [%s]" % (
            name, ", ".join("%s: %s" % (word(k), word(v)) for k, v in rows))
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
             "// The choices the app offers, in the Lua's own order, and the ranges it scales to. A list of",
             "// Choices goes out as a place: its first as `first`, the next one more (App.swift's Choices).",
             "",
             "enum Lists {"]
    for name, kind, mod, expr, doc, *span in CONSTANTS:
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
