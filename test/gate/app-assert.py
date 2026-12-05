#!/usr/bin/env python3
"""The Cut It app's commands, read against the patch's -- ref/device/phone.md. No Pd, no phone, ~1 s.

    python3 test/gate/app-assert.py [-v]     (run it as app-assert.sh)

Everything the app's Swift sends the patch, every cut.press, cut.send and cut.control in
phone/CutIt/, is read from the source and checked, word by word, against what takes it: u_net's
route of commands, then the Lua tables behind each outlet -- c_steps'
presses, c_synth's synths and velocity, u_tempo's number, u_song's sections and songs, c_melody's
inputs, u_patches', u_perform's and u_sound's phone commands -- and, for a control the app moves
through u_perform, u_map's route of destinations and the destination's own table. The two ends
deploy by different routes (TestFlight, tools/deploy.sh), so a misspelled command fails here, not
on the rig as bad-selector. touchosc-assert did this for the TouchOSC layout until it went
(2026-11-19).

The choices it offers too: phone/CutIt/Lists.swift, the keys, modes, drum effects' choices, ranges
and patches' rules the app sends by place or scales to, is what phone/lists.py writes from the Lua's
own today, so a list reordered or grown in the Lua fails here until it is written again; and the app
sends every choice and every value held to a range through that file (SENDS below), never a place
or a bound of its own, and keeps no copy of a list in a literal.

What the app reads is checked too, where it reads a state by position (ref/device/phone.md, *The
app reads each state by name*): phone/CutIt/StateAt.swift is what phone/state-at.py writes from the
Lua's field tables today, the app reads those five states and the drums' numbers only at places
that file names, and every place it names is one the file has. So a field added to a state in the
Lua fails here until StateAt.swift is written again, and the app's reads move with it.

The patch's side is read by loading its Lua under lua.org's Lua 5.4, so a key made in a loop
(c_steps' vol-1 to vol-16) is there as Pd sees it; the Swift's by reading, every argument a
literal, an interpolated string (its \\( ) parts any text), a choice of two literals, or an
expression. An expression where a command's word goes is read through RESOLVE below, from the
Swift that supplies it, or fails: a new one can't pass unread.

And the Simulator's: a Simulator build sends to 127.0.0.1, never the Organelle, and phone/standin.py,
which answers it there, sends every address the app reads, each state as long as the app reads it.
"""
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib_assert as A                                         # noqa: E402
import lib_pd                                                   # noqa: E402
import lib_scratch as S                                         # noqa: E402

ROOT = S.ROOT
SWIFT = os.path.join(ROOT, "phone", "CutIt")
CUT = "Cut.swift"
UNET = os.path.join(ROOT, "Cut It", "u_net.pd")
UMAP = os.path.join(ROOT, "Cut It", "u_map.pd")

# The Lua tables each command's words are looked up in, as each component's face does
# (Cut It/*-lua.pd_lua's answer(sel, R.<table>[sel], ...)).
LUA_DUMP = r"""
local function dump(mod, name, t, list)
  if type(t) ~= "table" then print(mod .. " " .. name .. " MISSING") return end
  if list then
    for _, v in ipairs(t) do print(mod .. " " .. name .. " " .. tostring(v)) end
  else
    for k in pairs(t) do print(mod .. " " .. name .. " " .. tostring(k)) end
  end
end
local wanted = {
  { "c_steps", { "presses" } }, { "c_synth", { "inputs", "VELOCITY", SYNTHS = true } },
  { "u_tempo", { "inputs" } }, { "u_song", { "phone_cmds", "songs_cmds" } },
  { "c_melody", { "inputs", ORDER = true } }, { "u_patches", { "phone_cmds", BEHAVIORS = true, INSTRUMENTS = true } },
  { "u_perform", { "phone_cmds" } }, { "u_sound", { "phone_cmds" } },
}
for _, w in ipairs(wanted) do
  local R = dofile("Cut It/" .. w[1] .. ".lua")
  for k, v in pairs(w[2]) do
    if type(k) == "number" then dump(w[1], v, R[v], false) else dump(w[1], k, R[k], true) end
  end
end
"""


def lua_tables():
    """{(component, table): set of keys, or a list for an ordered one}, or None if Lua failed."""
    try:
        p = subprocess.run([S.LUA, "-e", LUA_DUMP], cwd=ROOT, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=30)
    except (OSError, subprocess.TimeoutExpired) as e:
        return None, str(e)
    out = p.stdout.decode("utf-8", "replace")
    if p.returncode != 0:
        return None, out.strip()
    t = {}
    for line in out.splitlines():
        mod, name, key = line.split(" ", 2)
        if key == "MISSING":
            return None, "%s.lua has no R.%s" % (mod, name)
        t.setdefault((mod, name), []).append(key)
    return t, ""


def route_of(path, first):
    """The arguments of the one `route <first> ...` box in a file, or None."""
    want = re.compile(r"^#X obj -?\d+ -?\d+ route (" + re.escape(first) + r"(?: [^;,]*)?)(?:, f \d+)?;$")
    hits = [m.group(1) for m in (want.match(r) for r in lib_pd.read(path)) if m]
    return hits[0].split() if len(hits) == 1 else None


# ------------------------------------------------------------------ reading the Swift
# Where a call to the patch starts: cut.press( and its kin anywhere, and inside Cut.swift the bare
# press( and send( that Cut's own methods make, but not their definitions or link.send(. The piano
# roll's cut.rollPress( is a press, read as one.
CALL = re.compile(r"(?<![\w.])cut\.(press|rollPress|send|control)\(")


def kind_of(m):
    """A call's kind: press, send or control."""
    return "press" if m.group(1) == "rollPress" else m.group(1)
BARE = re.compile(r"(?<![\w.])(press|send)\(")


def args_at(src, i):
    """The arguments of the call whose ( is at src[i], split at top-level commas, and the index
    after its ). Strings (with \\( ) interpolation in them) and brackets are stepped over whole."""
    depth, j, start, out = 0, i, i + 1, []
    while j < len(src):
        c = src[j]
        if c == '"':
            j = string_end(src, j)
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
            if depth == 0:
                out.append(src[start:j].strip())
                return [a for a in out if a], j + 1
        elif c == "," and depth == 1:
            out.append(src[start:j].strip())
            start = j + 1
        j += 1
    return None, j


def string_end(src, j):
    """The index after the string literal opening at src[j]."""
    j += 1
    while j < len(src):
        c = src[j]
        if c == "\\" and src[j + 1] == "(":
            depth, j = 1, j + 2
            while depth:
                if src[j] == '"':
                    j = string_end(src, j)
                    continue
                depth += {"(": 1, ")": -1}.get(src[j], 0)
                j += 1
            continue
        if c == "\\":
            j += 2
            continue
        if c == '"':
            return j + 1
        j += 1
    return j


LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')
NUM = re.compile(r"-?\d+(?:\.\d+)?")


def word(a):
    """One argument as what it can be: [("lit", text)], [("pat", regex, text)], [("num", text)],
    [("expr", text)], or a choice of two literals' both."""
    t = re.fullmatch(r"(.+?) \? (.+) : (.+)", a)
    if t and all(LIT.fullmatch(x.strip()) for x in t.groups()[1:]):
        return [x for part in t.groups()[1:] for x in word(part.strip())]
    m = LIT.fullmatch(a)
    if m:
        s = m.group(1)
        if "\\(" not in s:
            return [("lit", s)]
        rx, k = "", 0
        while k < len(s):
            if s.startswith("\\(", k):
                k = close_interp(s, k)
                rx += ".+"
            else:
                rx += re.escape(s[k])
                k += 1
        return [("pat", rx, s)]
    if NUM.fullmatch(a):
        return [("num", a)]
    return [("expr", a)]


def close_interp(s, k):
    """The index after the \\( ) starting at s[k]."""
    depth, k = 1, k + 2
    while depth and k < len(s):
        depth += {"(": 1, ")": -1}.get(s[k], 0)
        k += 1
    return k


def control_body(src):
    """(params, call args) of Cut's func control: the one call it makes, which the gate inlines for
    every cut.control(...)."""
    m = re.search(r"func control\(([^)]*)\)\s*\{\s*send\(", src)
    if not m:
        return None
    params = [p.split(":")[0].split()[-1] for p in m.group(1).split(",")]
    a, _ = args_at(src, m.end() - 1)
    return params, a


def calls():
    """[(file, line, kind, [argument text])] for every call to the patch, and how many such
    calls a plain search finds, which the read ones must equal."""
    found, plain, inline = [], 0, None
    for f in sorted(os.listdir(SWIFT)):
        if not f.endswith(".swift"):
            continue
        src = open(os.path.join(SWIFT, f), encoding="utf-8").read()
        plain += len(CALL.findall(src))
        hits = [(m, kind_of(m)) for m in CALL.finditer(src)]
        if f == CUT:
            inline = control_body(src)
            for m in BARE.finditer(src):
                head = src[max(0, m.start() - 5):m.start()]
                if head.endswith("func ") or in_func(src, m.start(), "control"):
                    continue
                plain += 1
                hits.append((m, m.group(1)))
        for m, kind in hits:
            a, _ = args_at(src, m.end() - 1)
            if a is not None:
                found.append((f, src.count("\n", 0, m.start()) + 1, kind, a))
    return found, plain, inline


def in_func(src, i, name):
    """Is src[i] inside the body of func <name>?"""
    m = None
    for m in re.finditer(r"func (\w+)\(", src[:i]):
        pass
    if not m or m.group(1) != name:
        return False
    body = src.index("{", m.end())
    _, end = args_at(src, body)
    return i < end


# Expressions in a command word's place, and the Swift each is read from. Keyed by file, the
# command's first two words, and the expression; each reads the source, so a value added there is
# checked like a literal.
def swift_list(f, pattern):
    src = open(os.path.join(SWIFT, f), encoding="utf-8").read()
    return [s for m in re.finditer(pattern, src) for s in LIT.findall(m.group(1))]


RESOLVE = {
    # The harmony page's knobs: knob(<label>, <arg>, ...), arg the generator's control.
    ("Pages.swift", "perform ctl", "arg"): lambda: swift_list("Pages.swift", r'\bknob\("[^"]*", ("[^"]*")'),
    # The melody page's rows of knobs: row([<control>, ...]).
    ("Pages.swift", "perform ctl", "n"): lambda: swift_list("Pages.swift", r"\brow\(\[([^\]]*)\]\)"),
    # The setup page's choices, from the Lua's lists (phone/lists.py).
    ("Pages.swift", "patches behavior", "m"): lambda: swift_list("Lists.swift", r"static let behaviors = \[([^\]]*)\]"),
    ("Pages.swift", "patches instrument", "m"): lambda: swift_list("Lists.swift", r"static let instruments = \[([^\]]*)\]"),
    ("Pages.swift", "patches instrument", "sure"): lambda: swift_list("Lists.swift", r"static let instruments = \[([^\]]*)\]"),
    # A patch not made yet: its two columns' choices, from the same lists.
    ("Pages.swift", "patches add", "behavior"): lambda: swift_list("Lists.swift", r"static let behaviors = \[([^\]]*)\]"),
    ("Pages.swift", "patches add", "instrument"): lambda: swift_list("Lists.swift", r"static let instruments = \[([^\]]*)\]"),
}


# ------------------------------------------------------------------ the app's choices
# The choices the app offers and the ranges it scales to, which phone/lists.py writes from the Lua.
LISTS = os.path.join(ROOT, "phone", "lists.py")
LISTS_FILE = "Lists.swift"
# Everything the app sends from Lists.swift, and how: the call's kind and first words (a word ending
# in - is a prefix: vol-\(track)), which argument carries it, counted from 0, and what that argument
# must start with. A choice goes out as its place, Lists.<name>.value(i); a value the app steps or
# drags as Lists.<name>.clamp() or .fraction(); never a place or a bound of the app's own. Every list
# of Choices and every range in Lists.swift must be sent here, and every row match a call.
SENDS = [
    ("press", ("melody", "set", "key"), 3, "Lists.keys.value("),
    ("press", ("melody", "set", "mode"), 3, "Lists.modes.value("),
    ("press", ("melody", "set", "span"), 3, 'Lists.clamp("span", '),
    ("press", ("drums", "char"), 3, "Lists.chars.value("),
    ("press", ("drums", "delay-note"), 3, "Lists.noteNames.value("),
    ("press", ("drums", "delay-feel"), 3, "Lists.feelNames.value("),
    ("press", ("drums", "verb-type"), 2, "Lists.verbTypes.value("),
    ("press", ("drums", "mode"), 3, "Lists.padModes.value("),
    ("control", ("drums", "staccato-"), 2, "Lists.staccato.fraction("),
    ("control", ("drums", "vol-"), 2, "Lists.vol.fraction("),
    ("control", ("drums", "pitch-"), 2, "Lists.pitch.fraction("),
    ("send", ("drums", "set-track-last"), 3, "Lists.trackLast.clamp("),
    ("press", ("drums", "set-swing"), 2, "Lists.swing.clamp("),
    ("press", ("sections", "length"), 2, "Lists.sectionLength.clamp("),
    ("press", ("drums", "set-last"), 2, "Lists.trackLast.clamp("),
    ("press", ("melody", "last-n"), 2, "Lists.rollLast.clamp("),
    ("press", ("tempo",), 1, "Lists.tempo.clamp("),
]
# A range the app only drags within, sending a step at a time: the Bar of that label, and the range it
# must be given. The time signature's top number goes out as one up or down (phone.md).
DRAGS = [("time", "Lists.timeTop")]
BAR = re.compile(r"(?<![\w.])Bar\(")
# Where the app shows a choice it then sends by place: the call that lists them on screen.
OFFERS = re.compile(r"(?<![\w.])(segments|Choice)\(")


def constants():
    """{name: (kind, [words])} for each constant in Lists.swift: kind Choices, range, words or other."""
    out = {}
    src = open(os.path.join(SWIFT, LISTS_FILE), encoding="utf-8").read()
    for m in re.finditer(r"static let (\w+)(: [^=]+)? = (.+)", src):
        name, typed, v = m.groups()
        # A table, typed (scaled's control names, room's behaviors), is no list of words.
        kind = ("Choices" if v.startswith("Choices(") else "range" if re.fullmatch(r"-?\d+\.\.\.-?\d+", v)
                else "words" if v.startswith('["') and not typed else "other")
        out[name] = (kind, LIT.findall(v) if kind in ("Choices", "words") else [])
    return out


def opens(a, w):
    """Is the argument a literal that is the word w, or starts with it where w ends in -?"""
    m = LIT.fullmatch(a)
    return m is not None and (m.group(1) == w or (w.endswith("-") and m.group(1).startswith(w)))


def drags():
    """([a Bar not dragging within its range], [a row no Bar matches], {names dragged within})."""
    bars = []
    for f in sorted(os.listdir(SWIFT)):
        if f.endswith(".swift"):
            src = open(os.path.join(SWIFT, f), encoding="utf-8").read()
            for m in BAR.finditer(src):
                a, _ = args_at(src, m.end() - 1)
                if a:
                    bars.append(("%s:%d" % (f, src.count("\n", 0, m.start()) + 1), a))
    wrong, unmatched = [], []
    for label, must in DRAGS:
        hits = [(w, a) for w, a in bars if a[0] == 'label: "%s"' % label]
        if not hits:
            unmatched.append('Bar(label: "%s" ...)' % label)
        for w, a in hits:
            if "range: " + must not in a:
                wrong.append("%s drags within %s, not %s" % (w, next(
                    (x[len("range: "):] for x in a if x.startswith("range: ")), "nothing"), must))
    return wrong, unmatched, {must.split(".")[1] for _, must in DRAGS}


def sends_from_lists():
    """(rows matched, [a send not from Lists.swift], [a row no call matches], [names sent])."""
    calls_at = []
    for f in sorted(os.listdir(SWIFT)):
        if not f.endswith(".swift"):
            continue
        src = open(os.path.join(SWIFT, f), encoding="utf-8").read()
        for m in CALL.finditer(src):
            a, _ = args_at(src, m.end() - 1)
            if a is not None:
                calls_at.append((f, src, m.start(), kind_of(m), a))
    matched, wrong, unmatched, names = 0, [], [], set()
    for kind, head, k, must in SENDS:
        hits = [c for c in calls_at if c[3] == kind and len(c[4]) > k
                and all(opens(a, w) for a, w in zip(c[4], head))]
        if not hits:
            unmatched.append("cut.%s(%s ...)" % (kind, ", ".join('"%s"' % w for w in head)))
        # The constant a row sends from: Lists.<name>.value(, or Lists.clamp("<scaled's key>", .
        names.add(next(g for g in re.match(r'Lists\.(?:clamp\("(\w+)"|(\w+)\.)', must).groups() if g))
        for f, src, at, _, a in hits:
            matched += 1
            where = "%s:%d" % (f, src.count("\n", 0, at) + 1)
            if not a[k].startswith(must):
                wrong.append("%s sends %s, not %s...)" % (where, a[k], must))
            elif must.endswith(".value("):
                # The list on screen around it shows the same list's names, at the same list's place.
                name = must.split(".")[1]
                box = None
                for o in OFFERS.finditer(src, 0, at):
                    oa, end = args_at(src, o.end() - 1)
                    # Its trailing closure, where the press is, is the call's too.
                    after = re.compile(r"\s*\{").match(src, end)
                    if oa is not None and after:
                        _, end = args_at(src, after.end() - 1)
                    if oa is not None and end > at:
                        box = " ".join(oa)
                shown = box and "Lists.%s.names" % name in box and \
                    ("Lists.%s.index(" % name in box or "Lists.%s.name(" % name in box)
                if not shown:
                    wrong.append("%s sends Lists.%s's place from %s" % (
                        where, name, "a list on screen not Lists.%s's" % name if box else "no list on screen"))
    return matched, wrong, unmatched, names


def copies(known):
    """[a literal of the app's own holding two or more words of one of Lists.swift's lists]: a bracket
    of them anywhere, or two on one line."""
    lists = {n: set(ws) for n, (kind, ws) in known.items() if len(ws) > 1}
    out = []
    for f in sorted(os.listdir(SWIFT)):
        if not f.endswith(".swift") or f == LISTS_FILE:
            continue
        src = open(os.path.join(SWIFT, f), encoding="utf-8").read()
        groups = []
        for i, line in enumerate(src.splitlines(), 1):
            groups.append((i, LIT.findall(line)))
        for m in re.finditer(r"\[", src):
            a, _ = args_at(src, m.start())
            if a:
                groups.append((src.count("\n", 0, m.start()) + 1, [LIT.fullmatch(x).group(1) for x in a
                                                                   if LIT.fullmatch(x)]))
        for line, ws in groups:
            for n, words in lists.items():
                same = sorted(set(ws) & words)
                if len(same) > 1:
                    out.append("%s:%d %s (Lists.%s)" % (f, line, " ".join(same), n))
    return sorted(set(out))


def unused(known):
    """[each constant in Lists.swift the app never names]."""
    rest = " ".join(open(os.path.join(SWIFT, f), encoding="utf-8").read()
                    for f in os.listdir(SWIFT) if f.endswith(".swift") and f != LISTS_FILE)
    # Lists.fraction and Lists.clamp read scaled, in App.swift.
    return [n for n in known if not re.search(r"\bLists\.%s\b" % n, rest)
            and not (n == "scaled" and re.search(r"\bscaled\[", rest))]


# ------------------------------------------------------------------ where the app reads a state
# The Launchpad's lights the info screens draw, phone/led-colors.py's from g_grid.pd and g_grid.lua.
LED_COLORS = os.path.join(ROOT, "phone", "led-colors.py")
LED_FILE = "LedColors.swift"
STATE_AT = os.path.join(ROOT, "phone", "state-at.py")
AT_FILE = "StateAt.swift"
# Each state the app reads by position: its address, and the enum phone/state-at.py writes for it.
READS = [("/cutit/notes", "NotesAt"), ("/cutit/melody", "MelodyAt"), ("/cutit/drums", "DrumsAt"),
         ("/cutit/patches", "PatchesAt"), ("/cutit/perform", "PerformAt")]
ENUMS = [e for _, e in READS]
NUMBER = re.compile(r"(?<![\w$.])\d")
NAMED = re.compile(r"\b(%s)((?:\.[A-Za-z]\w*)+)" % "|".join(ENUMS))


def written(script=STATE_AT):
    """StateAt.swift as phone/state-at.py would write it now (or another file, as its script would),
    or (None, why)."""
    try:
        p = subprocess.run([sys.executable, script, "--print"], cwd=ROOT, stdout=subprocess.PIPE,
                           stderr=subprocess.PIPE, timeout=30, env=dict(os.environ, LUA=S.LUA or ""))
    except (OSError, subprocess.TimeoutExpired) as e:
        return None, str(e)
    if p.returncode != 0:
        return None, p.stderr.decode("utf-8", "replace").strip()
    return p.stdout.decode("utf-8"), ""


def places(text):
    """Every place StateAt.swift names: DrumsAt.vol, MelodyAt.Slot.name."""
    out, path = set(), []
    for line in text.splitlines():
        m = re.match(r"\s*enum (\w+) \{", line)
        if m:
            path.append(m.group(1))
        elif line.strip() == "}":
            path.pop()
        else:
            m = re.match(r"\s*static let (\w+) = \d+$", line)
            if m:
                out.add(".".join(path + [m.group(1)]))
    return out


def state_reads():
    """(reads counted, [a read at a number of the app's own], [a place named that the file hasn't])."""
    sources = {f: open(os.path.join(SWIFT, f), encoding="utf-8").read()
               for f in sorted(os.listdir(SWIFT)) if f.endswith(".swift") and f != AT_FILE}
    known = places(open(os.path.join(SWIFT, AT_FILE), encoding="utf-8").read())
    n, own, unknown = 0, [], []

    def line(f, i):
        return "%s:%d" % (f, sources[f].count("\n", 0, i) + 1)

    # Each state's case in Cut's heard(): its guard and every a[...] in it.
    src = sources[CUT]
    for address, enum in READS:
        m = re.search(r'\n( *)case "%s":\n' % re.escape(address), src)
        if not m:
            own.append("%s has no case for %s" % (CUT, address))
            continue
        end = re.compile(r"\n%s(case |default:)" % m.group(1)).search(src, m.end())
        block, at = src[m.end():end.start() if end else len(src)], m.end()
        lets = dict(re.findall(r"\blet (\w+) = ([^\n]+)", block))
        for other in ENUMS:
            if other != enum and other + "." in block:
                own.append("%s reads %s at %s's places" % (address, address, other))
        g = re.search(r"guard a\.count ([^\n]*)", block)
        if not g or NUMBER.search(g.group(1)) or enum + "." not in g.group(1):
            own.append("%s: its guard is not %s's: %s" % (address, enum, g.group(0) if g else "none"))
        for i in re.finditer(r"(?<![\w.])a\[", block):
            index, _ = args_at(block, i.end() - 1)
            text = " ".join(index or [])
            # A let the index is built from is read with it.
            whole = text + " " + " ".join(v for k, v in lets.items() if re.search(r"\b%s\b" % k, text))
            n += 1
            if index is None or NUMBER.search(whole) or enum + "." not in whole:
                own.append("%s a[%s]" % (line(CUT, at + i.start()), text))

    # The drums' numbers, kept whole and read by the pages: cut.drum(<a place>[, track:]).
    for f, s in sources.items():
        for m in re.finditer(r"(?<!\w)drum\(", s):
            if s[max(0, m.start() - 5):m.start()] == "func ":
                continue
            a, _ = args_at(s, m.end() - 1)
            n += 1
            if not a or not re.fullmatch(r"DrumsAt\.[a-z]\w*", a[0]) \
                    or (len(a) > 1 and not a[1].startswith("track:")) or len(a) > 2:
                own.append("%s drum(%s)" % (line(f, m.start()), ", ".join(a or [])))
        for m in re.finditer(r"drumRaw\[", s):
            if not (f == CUT and in_func(s, m.start(), "drum")):
                own.append("%s reads drumRaw itself" % line(f, m.start()))
        for m in NAMED.finditer(s):
            if (m.group(1) + m.group(2)) not in known:
                unknown.append("%s %s%s" % (line(f, m.start()), m.group(1), m.group(2)))
    return n, own, unknown


def main():
    print("\n=== the app's commands, read against the patch's -- no Pd, no phone ===")
    t, why = lua_tables()
    top = route_of(UNET, "result")
    uonce = route_of(UNET, "once")
    dests = route_of(UMAP, "tempo")
    A.check("u_net's routes, u_map's destinations and the Lua's tables are all readable",
            None not in (t, top, uonce, dests),
            "lua: %s  u_net: %r / %r  u_map: %r" % (why or "ok", top, uonce, dests))
    if None in (t, top, uonce, dests):
        return A.report()

    def keys(mod, name):
        return set(t.get((mod, name), []))

    found, plain, inline = calls()
    per = {}
    for f, *_ in found:
        per[f] = per.get(f, 0) + 1
    A.check("⛔ every call the app makes to the patch is read, none skipped",
            found and len(found) == plain,
            "%d read of %d found: %s" % (len(found), plain, per))
    A.note("%d calls read, %s" % (len(found), ", ".join("%s %d" % kv for kv in sorted(per.items()))))

    src = open(os.path.join(SWIFT, CUT), encoding="utf-8").read()
    A.check("⛔ cut.press sends once <n> before its words, which u_net's route once takes",
            re.search(r'let message: \[OSCValue\] = \[\.text\("once"\), \.number\(Float\(seq\)\)\] \+ '
                      r"values\(words\)", src) is not None and uonce == ["once"],
            "u_net: route %s" % uonce)
    # ref/device/phone.md, The app can hear and not be heard: the state can arrive while no press leaves.
    gave_up = re.search(r"if entry\.tries >= Self\.maxTries \{[^}]*\bunheard = true\b", src)
    answered = re.search(r'case "/cutit/once":[^}]*waiting\.removeValue\(forKey: id\) != nil \{ unheard = false \}', src)
    app = open(os.path.join(SWIFT, "App.swift"), encoding="utf-8").read()
    bar = re.search(r"if !cut\.linked \|\| cut\.unheard \{", app)
    A.check("⛔ a press given up unanswered shows on the page, until a press of the app's own is answered",
            None not in (gave_up, answered, bar),
            "given up sets it: %s  an answer clears it: %s  the bar reads it: %s"
            % (bool(gave_up), bool(answered), bool(bar)))
    # ref/device/phone.md, A socket that can't send keeps what it's given: a press must never leave late.
    link = open(os.path.join(SWIFT, "Link.swift"), encoding="utf-8").read()
    sends = re.findall(r"\bout\?\.send\(", link)
    kept = re.search(r"func send\(_ args: \[OSCValue\]\) \{[^}]*queue\.async \{[^}]*guard ready, viable else \{ return \}"
                     r"\s*out\?\.send\(", link)
    A.check("⛔ nothing is given to a socket that can't send now, which would send it late",
            kept is not None and len(sends) == 1,
            "Link.send's guard: %s  places that send: %d" % (bool(kept), len(sends)))
    # ref/device/phone.md, The app in the Simulator answers a stand-in: a build run on the Mac reaches
    # phone/standin.py, never the rig.
    sim = re.search(r'#if targetEnvironment\(simulator\)\s*static let host = "127\.0\.0\.1"\s*'
                    r'#else\s*static let host = "192\.168\.1\.15"\s*#endif', link)
    swift = "".join(open(os.path.join(SWIFT, f), encoding="utf-8").read()
                    for f in sorted(os.listdir(SWIFT)) if f.endswith(".swift"))
    rig = swift.count('"192.168.1.15"')
    A.check("⛔ a Simulator build sends to 127.0.0.1, and only a phone's to the Organelle",
            sim is not None and rig == 1,
            "Link.host by target: %s  places the Organelle's address is written: %d" % (bool(sim), rig))
    # And nothing moves it there: a host saved in a Simulator's defaults (2026-11-29) sent every press to the
    # Mac's network address, where no stand-in listens, while the stand-in's state still arrived.
    launch = re.search(r"let args = UserDefaults\.standard\.volatileDomain\(forName: UserDefaults\.argumentDomain\)",
                       src)
    pinned = re.search(r'#if targetEnvironment\(simulator\)\s*let host = Link\.host\s*'
                       r'#else\s*let host = arg\("host"\) \?\? Link\.host\s*#endif\s*link\.start\(host: host,', src)
    defaults = swift.count("UserDefaults.")
    starts = len(re.findall(r"\blink\.start\(", swift))
    A.check("⛔ a Simulator build's host is Link.host whatever it's given, and launch options come from the launch alone",
            None not in (launch, pinned) and defaults == 2 and starts == 1,
            "read from the launch: %s  Simulator's host pinned: %s  UserDefaults named: %d  link.start: %d"
            % (bool(launch), bool(pinned), defaults, starts))
    A.check("⛔ cut.control sends perform ctl <row> <dest> <arg> <value>, as u_perform's ctl takes it",
            inline is not None and inline[0] == ["dest", "arg", "value"]
            and inline[1][:2] == ['"perform"', '"ctl"'] and inline[1][3:] == inline[0],
            "func control(%s) sends %s" % inline if inline else "no func control found in Cut.swift")
    if inline is None:
        return A.report()

    # Every call as its words, each a list of what it can be; control's inlined.
    sent = []
    for f, line, kind, a in found:
        if kind == "control":
            sub = dict(zip(inline[0], a))
            a = [sub.get(x, x) for x in inline[1]]
        sent.append((f, line, [word(x) for x in a]))

    bad = {}
    unread = []

    def fail(what, f, line, text):
        bad.setdefault(what, []).append("%s:%d %s" % (f, line, text))

    def literals(f, line, words, k):
        """What words[k] can be, as literal text and patterns; an expression read through RESOLVE,
        or reported unread."""
        out = []
        for w in words[k]:
            if w[0] in ("lit", "num"):
                out.append(("lit", w[1]))
            elif w[0] == "pat":
                out.append(w)
            else:
                head = " ".join(x[0][1] for x in words[:2] if x[0][0] == "lit")
                r = RESOLVE.get((f, head, w[1]))
                if r is None:
                    unread.append("%s:%d %s ... %s" % (f, line, head, w[1]))
                else:
                    vals = r()
                    if not vals:
                        unread.append("%s:%d %s ... %s reads nothing" % (f, line, head, w[1]))
                    out += [("lit", v) for v in vals]
        return out

    def takes(what, f, line, words, k, allowed):
        """Check words[k] is in allowed: a literal exactly, a pattern by matching at least one."""
        seen[what] = seen.get(what, 0) + 1
        if k >= len(words):
            fail(what, f, line, "(nothing at word %d)" % (k + 1))
            return []
        got = literals(f, line, words, k)
        for g in got:
            if g[0] == "lit" and g[1] not in allowed:
                fail(what, f, line, g[1])
            if g[0] == "pat" and not any(re.fullmatch(g[1], x) for x in allowed):
                fail(what, f, line, g[2])
        return [g[1] for g in got if g[0] == "lit"]

    seen = {}
    cmds = set()
    for f, line, words in sent:
        cmd = takes("top", f, line, words, 0, set(top))
        cmds.update(cmd)
        c = cmd[0] if len(cmd) == 1 else None
        if c == "drums":
            takes("drums", f, line, words, 1, keys("c_steps", "presses"))
        elif c == "synth":
            takes("synth", f, line, words, 1, keys("c_synth", "SYNTHS"))
        elif c == "velocity":
            takes("velocity", f, line, words, 1, keys("c_synth", "VELOCITY"))
        elif c == "tempo":
            seen["tempo"] = seen.get("tempo", 0) + 1
            if len(words) < 2 or any(w[0] in ("lit", "pat") for w in words[1]):
                fail("tempo", f, line, "tempo with no number")
        elif c == "sections":
            takes("sections", f, line, words, 1, keys("u_song", "phone_cmds"))
        elif c == "songs":
            takes("songs", f, line, words, 1, keys("u_song", "songs_cmds"))
        elif c == "melody":
            sub = takes("melody", f, line, words, 1, keys("c_melody", "inputs"))
            if sub == ["set"]:
                takes("melody set", f, line, words, 2, keys("c_melody", "ORDER") | {"arrive", "octave"})
        elif c == "patches":
            sub = takes("patches", f, line, words, 1, keys("u_patches", "phone_cmds"))
            if sub == ["behavior"]:
                takes("patches behavior", f, line, words, 3, keys("u_patches", "BEHAVIORS"))
            elif sub == ["instrument"]:
                takes("patches instrument", f, line, words, 3, keys("u_patches", "INSTRUMENTS"))
            elif sub == ["add"]:
                takes("patches add", f, line, words, 3, keys("u_patches", "BEHAVIORS"))
                takes("patches add", f, line, words, 4, keys("u_patches", "INSTRUMENTS"))
        elif c == "perform":
            sub = takes("perform", f, line, words, 1, keys("u_perform", "phone_cmds"))
            if sub == ["ctl"]:
                dest = takes("perform ctl", f, line, words, 3, set(dests))
                # drums and melody: the destination's own table, as u_map hands the arg on (a
                # melody arg as e<engine>-<arg>, which c_melody's face takes off). instrument's are
                # the instrument's parameters, which the patch tells the app: data, not words.
                if dest == ["drums"]:
                    takes("perform ctl drums", f, line, words, 4, keys("c_steps", "presses"))
                elif dest == ["melody"]:
                    takes("perform ctl melody", f, line, words, 4, keys("c_melody", "inputs"))
        elif c == "sound":
            takes("sound", f, line, words, 1, keys("u_sound", "phone_cmds"))

    A.check("⛔ every word in a command's place is one the gate can read",
            not unread, "add how to read it to RESOLVE: %s" % "; ".join(unread))
    A.check("⛔ the app sends EXACTLY the commands u_net routes",
            not bad.get("top") and cmds == set(top),
            "the app sends %s, u_net routes %s; unknown: %s -- whichever side is short is a button "
            "that does nothing, or a route nothing uses"
            % (" ".join(sorted(cmds)), " ".join(top), bad.get("top")))
    for what, who in [
            ("drums", "c_steps takes (R.presses)"),
            ("synth", "c_synth takes (R.SYNTHS)"),
            ("velocity", "c_synth takes (R.VELOCITY)"),
            ("tempo", "u_tempo takes: a number"),
            ("sections", "u_song takes (R.phone_cmds)"),
            ("songs", "u_song takes after songs (R.songs_cmds)"),
            ("melody", "c_melody takes (R.inputs)"),
            ("melody set", "c_melody's set knows (R.ORDER, arrive and octave)"),
            ("patches", "u_patches takes (R.phone_cmds)"),
            ("patches behavior", "u_patches has (R.BEHAVIORS)"),
            ("patches instrument", "u_patches has (R.INSTRUMENTS)"),
            ("patches add", "u_patches has (R.BEHAVIORS, then R.INSTRUMENTS)"),
            ("perform", "u_perform takes (R.phone_cmds)"),
            ("perform ctl", "u_map routes (its destination route)"),
            ("perform ctl drums", "c_steps takes (R.presses)"),
            ("perform ctl melody", "c_melody takes (R.inputs)"),
            ("sound", "u_sound takes (R.phone_cmds)")]:
        n = seen.get(what, 0)
        A.check("⛔ every %s the app sends is one %s" % (what, who),
                not bad.get(what) and n > 0,
                "%d calls; not taken: %s" % (n, "; ".join(bad.get(what, [])) or "-"))

    print("\n=== the app's choice lists ===")
    want, why = written(LISTS)
    path = os.path.join(SWIFT, LISTS_FILE)
    have = open(path, encoding="utf-8").read() if os.path.exists(path) else None
    A.check("⛔ %s is what phone/lists.py writes from the Lua's lists and ranges today" % LISTS_FILE,
            want is not None and want == have,
            why or "a list or a range changed in the Lua: run python3 phone/lists.py, and build the app")
    if have is not None:
        known = constants()
        kinds = {}
        for n, (kind, _) in known.items():
            kinds[kind] = kinds.get(kind, 0) + 1
        A.note("%d constants: %s" % (len(known), ", ".join("%d %s" % (v, k) for k, v in sorted(kinds.items()))))
        matched, wrong, unmatched, names = sends_from_lists()
        dw, du, dn = drags()
        wrong, unmatched, names = wrong + dw, unmatched + du, names | dn
        A.note("%d sends from Lists.swift, by %d rows" % (matched, len(SENDS)))
        A.check("⛔ every choice the app sends by place, and every value it holds to a range, comes from "
                "Lists.swift, never a number of its own",
                matched >= len(SENDS) and not wrong and not unmatched,
                "; ".join(wrong + ["no call matches %s: the button went, or SENDS is behind" % u
                                   for u in unmatched]) or "%d sends" % matched)
        owed = sorted(n for n, (kind, _) in known.items() if kind in ("Choices", "range") and n not in names)
        A.check("⛔ every list of choices and every range in Lists.swift is one SENDS checks",
                not owed, "not in SENDS: " + (" ".join(owed) or "-"))
        own = copies(known)
        A.check("⛔ the app keeps no copy of a Lua list: no two words of one in a literal of its own",
                not own, "; ".join(own) or "-")
        idle = unused(known)
        A.check("⛔ every list and range Lists.swift holds is one the app reads",
                not idle, "never named: " + (" ".join(idle) or "-"))

    print("\n=== the Launchpad's colors, on the info screens ===")
    want, why = written(LED_COLORS)
    path = os.path.join(SWIFT, LED_FILE)
    have = open(path, encoding="utf-8").read() if os.path.exists(path) else None
    A.check("⛔ %s is what phone/led-colors.py writes from g_grid's RGB table and names today" % LED_FILE,
            want is not None and want == have,
            why or "a color changed in g_grid.pd or g_grid.lua: run python3 phone/led-colors.py, and build "
                   "the app")

    print("\n=== where the app reads each state ===")
    want, why = written()
    have = open(os.path.join(SWIFT, AT_FILE), encoding="utf-8").read() \
        if os.path.exists(os.path.join(SWIFT, AT_FILE)) else None
    A.check("⛔ %s is what phone/state-at.py writes from the Lua's fields today" % AT_FILE,
            want is not None and want == have,
            why or "a state's fields changed in the Lua: run python3 phone/state-at.py, and build "
                   "the app")
    if have is None:
        return A.report()
    n, own, unknown = state_reads()
    A.note("%d reads by position" % n)
    A.check("⛔ the app reads each state at the places %s names, never at a number of its own" % AT_FILE,
            n > 0 and not own, "; ".join(own) or "%d reads" % n)
    A.check("⛔ every place the app names is one %s has" % AT_FILE,
            not unknown, "; ".join(unknown) or "-")

    print("\n=== the Simulator's stand-in ===")
    standin_check()
    return A.report()


def standin_check():
    """phone/standin.py sends every address the app reads: its own, and the states phone/standin.lua writes from
    the patch's Lua, each with as many atoms as the app reads."""
    src = open(os.path.join(SWIFT, CUT), encoding="utf-8").read()
    reads = set(re.findall(r'case "(/cutit/[a-z]+)":', src))
    py = open(os.path.join(ROOT, "phone", "standin.py"), encoding="utf-8").read()
    sent = set(re.findall(r'send\("(/cutit/[a-z]+)"', py))
    try:
        p = subprocess.run([S.LUA, os.path.join("phone", "standin.lua")], cwd=ROOT, input="", text=True,
                           capture_output=True, timeout=30)
        out, err = p.stdout, p.stderr.strip() or ("exit %d" % p.returncode if p.returncode else "")
    except (OSError, subprocess.TimeoutExpired) as e:
        out, err = "", str(e)
    states = {}
    for line in out.splitlines():
        if line != ".":
            parts = line.split("\t")
            states[parts[0]] = len(parts) - 1
    A.check("⛔ phone/standin.lua runs the patch's Lua and writes its states, saying nothing wrong",
            states and not err, err or "%d states" % len(states))
    missing = sorted(reads - sent - set(states))
    A.check("⛔ the stand-in sends every address the app reads",
            reads and not missing, "missing: %s" % " ".join(missing) if missing else "%d addresses" % len(reads))
    at = os.path.join(SWIFT, AT_FILE)
    text = open(at, encoding="utf-8").read()
    counts = dict(re.findall(r"enum (\w+)At \{.*?static let count = (\d+)", text, re.S))
    short = ["%s %d of %s" % (a, states.get(a, 0), counts[e]) for e, a in
             (("Drums", "/cutit/drums"), ("Melody", "/cutit/melody"), ("Notes", "/cutit/notes"),
              ("Perform", "/cutit/perform"), ("Patches", "/cutit/patches"))
             if e in counts and states.get(a, 0) < int(counts[e])]
    A.check("⛔ each state the stand-in writes is as long as the app reads it",
            len(counts) == 5 and not short, "; ".join(short) or "%d states measured" % len(counts))


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
