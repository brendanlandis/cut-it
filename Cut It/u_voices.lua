-- u_voices.lua -- a section's voices and the page on show. A row of the Launchpad is a voice: its
-- right button chooses the voice's instrument, names it and sets it, and the button across from it, on
-- the left, is what it does (Brendan, 2026-11-06). Plain Lua with no Pd in it, so
-- test/gate/lua/u_voices_test.lua runs it on the Mac with lua.org's interpreter. u_voices-lua.pd_lua
-- is its Pd face, and u_voices.pd keeps the cords. ref/module/voices.md.
--
-- The state is a plain table and every rule a function of it. Every rule returns what leaves, in
-- order, as {outlet, selector, atoms}:
--   {"mode", <page>, {}}                     the mode bus: the page, the map's key and g_grid's
--   {"grid", "voices", {row, kind, 8 kinds}} g_grid: the row on show and each row's behavior
--   {"save", "voices", {atoms}}              the state bus: put section voices, with the section
--   {"save", "rows", {from, to}}             the state bus: put rows, a voice moved, to u_song
--   {"seed", "seed", {atoms}}                the state bus: put seed-section voices, what it starts as
--   {"page", "page", {kind, row}}            the state bus: put auto page, across a power cycle
--   {"engine", "assign", {e, line, instrument}}   c_melody <e>: this line plays on this instrument, or off
--   {"engine", "active", {e}}                the c_melody the page's voice is in, 0 for neither
--   {"synth", "instrument", {instrument}}    c_synth: the instrument the nanoKEY plays
--   {"perform", "rows", {row, 8 engines}}    u_perform: the row on show and each row's engine
--   {"sound", "rows", {row, 8 of instrument, engine, line}}   u_sound: the same, and each row's instrument
--   {"perform" | "sound", "move", {from, to}}   u_perform, u_sound: a voice moved, and what they keep of it
--   {"phone", "voices", {atoms}}             u_net: /cutit/voices
--   {"drums", "voiced", {1 or 0}}            c_steps: whether a row is a sequencer voice, so the kit plays
--   {"drums", "clear", {}}                   c_steps: the sequencer voice went, and the section's pattern
--   {"err", "fail" | "warn", {"u_voices", text}}   err (C-12)

local R = {}
-- The rules' shared helpers, from beside this file (lua-rules.lua).
local H = dofile((debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "") .. "lua-rules.lua")

R.ROWS = 8
-- How many of each generator line there are: c_melody is built this many times, a harmony line and
-- a melody line in each (u_root.pd), as many as there are rows.
R.ENGINES = H.ENGINES
-- What a voice does, and what it can do that on. Harmony, melody and the drum page are ways of doing
-- that, not voices. There is one drum sequencer for now, and so one voice of it.
R.BEHAVIORS = { "sequencer", "harmony", "melody", "keys" }
R.INSTRUMENTS = { H.KIT, table.unpack(H.melodic()) }
-- What each behavior plays on, in the order a voice starts on them: the first one no other voice has.
R.PLAYS = { sequencer = { H.KIT }, harmony = { "strings", "fm", "sine", "saw", "square" },
            melody = { "fm", "strings", "saw", "square", "sine" },
            keys = { "fm", "strings", "sine", "saw", "square" } }
local FOR, START = {}, R.PLAYS
for behavior, list in pairs(R.PLAYS) do
  FOR[behavior] = {}
  for _, m in ipairs(list) do FOR[behavior][m] = true end
end
-- How many voices a behavior takes: one drum sequencer, a line of each engine, which is a row's worth,
-- and any number of keys, which have none here (Brendan, 2026-11-28: as many as like of any voice but
-- hardware).
R.ROOM = { sequencer = 1, harmony = R.ENGINES, melody = R.ENGINES }
-- The sequencer's behavior was drums until 2026-11-29: a section saved then, or a phone not yet
-- reinstalled, still says it.
local function renamed(m)
  return m == "drums" and "sequencer" or m
end
-- The behaviors that play a generator line, each voice of them on an engine of its own.
local LINED = { harmony = true, melody = true }
-- Hardware is one voice's; the phone warns before a second voice takes it (Brendan, 2026-11-06).
R.HARDWARE = H.HARDWARE

-- A name, as a song's: lowercase, one symbol, spaces as _, this long at most.
R.MAX_NAME = 16

local num = H.num

local function report(level, text) return H.report("u_voices", level, text) end
function R.fail(text) return report("fail", text) end

local function clean(words)
  local t = {}
  for _, w in ipairs(words) do
    if type(w) == "number" then w = string.format("%g", w) end
    if type(w) == "string" then t[#t + 1] = w end
  end
  local s = table.concat(t, "_"):lower():gsub("[^%w_%-']", "")
  s = s:sub(1, R.MAX_NAME)
  return s ~= "" and s or nil
end

-- The page on show: perform, a voice's left page, its right page, the songs page or the diagnostics.
function R.new()
  return { voices = {}, kind = "perform", row = 0, back = {} }
end

-- The map's name for a page: perform, drums, harmony, melody, keys, sound, songs, diag. A sequencer
-- voice's page is the map's drums page, which kept its name when the behavior was renamed (2026-11-29).
function R.page_name(st)
  if st.kind == "voice" then
    local v = st.voices[st.row]
    if v and v.behavior == "sequencer" then return "drums" end
    return v and v.behavior or "perform"
  elseif st.kind == "setup" then
    return "sound"
  end
  return st.kind
end

-- The voices as a section saves them: name, behavior, instrument and engine a row, - - - 0 for one with
-- none, and 0 for a voice in no engine.
function R.line(st)
  local a = {}
  for r = 1, R.ROWS do
    local v = st.voices[r]
    a[#a + 1] = v and v.name or "-"
    a[#a + 1] = v and v.behavior or "-"
    a[#a + 1] = v and v.instrument or "-"
    a[#a + 1] = v and v.engine or 0
  end
  return a
end

-- Each generator line's voice: { harmony = {[e] = row}, melody = {[e] = row} }.
local function lines(st)
  local out = { harmony = {}, melody = {} }
  for r = 1, R.ROWS do
    local v = st.voices[r]
    if v and v.engine and out[v.behavior] then out[v.behavior][v.engine] = r end
  end
  return out
end

-- The engine a row's voice is in, or nil. A voice keeps its own, wherever it moves, so it plays on as it
-- was; a voice made, or made to play a line, takes the first one free (free_engine).
function R.engine_of(st, row)
  local v = st.voices[row]
  return v and LINED[v.behavior] and v.engine or nil
end

-- The first engine whose line of this behavior no voice but row r's plays, or nil for none.
local function free_engine(st, behavior, r)
  if not LINED[behavior] then return nil end
  local used = {}
  for x = 1, R.ROWS do
    local v = st.voices[x]
    if x ~= r and v and v.behavior == behavior and v.engine then used[v.engine] = true end
  end
  for e = 1, R.ENGINES do
    if not used[e] then return e end
  end
  return nil
end

-- An instrument another voice has, as the phone needs to warn: the row, or nil.
function R.taken(st, instrument, row)
  for r = 1, R.ROWS do
    local v = st.voices[r]
    if r ~= row and v and v.instrument == instrument then return r end
  end
  return nil
end

local function first_free(st, behavior, row)
  for _, m in ipairs(START[behavior]) do
    if not R.taken(st, m, row) then return m end
  end
  return START[behavior][1]
end

-- What the engines play on: each line of each engine, its voice's instrument or off.
local function assign(st)
  local out = {}
  local l = lines(st)
  for e = 1, R.ENGINES do
    local h, m = st.voices[l.harmony[e] or 0], st.voices[l.melody[e] or 0]
    out[#out + 1] = { "engine", "assign", { e, "h", h and h.instrument or "off" } }
    out[#out + 1] = { "engine", "assign", { e, "m", m and m.instrument or "off" } }
  end
  return out
end

-- u_perform and u_sound: the row on show, and each row's engine and instrument.
local function tell_rows(st, out)
  local rows = { (st.kind == "voice" or st.kind == "setup") and st.row or 0 }
  for r = 1, R.ROWS do rows[r + 1] = R.engine_of(st, r) or 0 end
  out[#out + 1] = { "perform", "rows", rows }
  local sound = { rows[1] }
  for r = 1, R.ROWS do
    local v = st.voices[r]
    sound[#sound + 1] = v and v.instrument or "-"
    sound[#sound + 1] = R.engine_of(st, r) or 0
    sound[#sound + 1] = v and (v.behavior == "harmony" and "h" or (v.behavior == "melody" and "m" or "-")) or "-"
  end
  out[#out + 1] = { "sound", "rows", sound }
  return out
end

-- Everything that follows the page: the mode bus, the grid, the engine the phone and the Launchpad
-- talk to, the instrument the nanoKEY plays. The perform page keeps the last of those.
local function show(st, out)
  out = out or {}
  local name = R.page_name(st)
  out[#out + 1] = { "mode", name, {} }
  local v = st.voices[st.row]
  if v and (st.kind == "voice" or st.kind == "setup") then
    out[#out + 1] = { "engine", "active", { R.engine_of(st, st.row) or 0 } }
    if R.HARDWARE[v.instrument] or v.behavior == "keys" then
      out[#out + 1] = { "synth", "instrument", { v.instrument } }
    end
  end
  out[#out + 1] = { "page", "page", { st.kind, st.row } }
  return tell_rows(st, out)
end

local function go(st, kind, row, out)
  st.kind, st.row = kind, row
  return show(st, out)
end

-- Whether a row is a sequencer voice. With none the kit plays nothing (Brendan, 2026-11-26), as the
-- generator's lines play nothing with no voice of theirs (assign): c_steps is told when it changes.
function R.has_sequencer(st)
  for r = 1, R.ROWS do
    local v = st.voices[r]
    if v and v.behavior == "sequencer" then return true end
  end
  return false
end

local function tell_drums(st, out)
  local on = R.has_sequencer(st) and 1 or 0
  if st.drums_told ~= on then
    st.drums_told = on
    out[#out + 1] = { "drums", "voiced", { on } }
  end
  return out
end

local function changed(st, out)
  out[#out + 1] = { "save", "voices", R.line(st) }
  for _, e in ipairs(assign(st)) do out[#out + 1] = e end
  tell_drums(st, out)
  return tell_rows(st, out)
end

-- A sequencer voice gone, removed or made another: the section's drum pattern goes with it (Brendan,
-- 2026-11-26), so one added back starts from an empty pattern. c_steps clears it, and puts that as
-- a change to the section, which revert brings back.
local function lost_drums(was, out)
  if was == "sequencer" then out[#out + 1] = { "drums", "clear", {} } end
  return out
end

-- ------------------------------------------------------------------ the buttons

-- A left button: what that voice does. The lit one again goes back to the performance page. A row
-- with no voice does nothing.
function R.left(st, n)
  local r = math.floor(num(n))
  if not st.voices[r] then return {} end
  if st.kind == "voice" and st.row == r then return go(st, "perform", 0) end
  return go(st, "voice", r)
end

-- A right button: that voice's setup; the lit one again goes back to the performance page. An unused
-- row's is the setup of a voice not made yet, where the phone chooses what it does and on what: no
-- voice until its add (Brendan, 2026-11-25; it made a keys voice at once, to be put right after).
function R.right(st, n)
  local r = math.floor(num(n))
  if r < 1 or r > R.ROWS then return {} end
  if st.kind == "setup" and st.row == r then return go(st, "perform", 0) end
  return go(st, "setup", r)
end

-- A page of its own, opened from anywhere and closed by the same button, back to where it was, each
-- keeping its own way back, so songs and the diagnostics can be opened over each other. A voice that
-- has gone since is the performance page.
local function toggle(st, kind)
  if st.kind == kind then
    local b = st.back[kind] or { kind = "perform", row = 0 }
    if (b.kind == "voice" or b.kind == "setup") and not st.voices[b.row] then
      return go(st, "perform", 0)
    end
    return go(st, b.kind, b.row)
  end
  st.back[kind] = { kind = st.kind, row = st.row }
  return go(st, kind, 0)
end

-- The phone's songs button, voices aux: the songs and sections page (Brendan, 2026-11-24). The
-- Organelle's aux opened it too, and lit white while it was open, until 2026-11-28 (Brendan: "let's
-- free it up").
function R.aux(st) return toggle(st, "songs") end

-- Setup, on the Launchpad: the diagnostics and test mode (Brendan, 2026-11-06).
function R.setup(st) return toggle(st, "diag") end

-- PLAY: the performance page comes up by itself (Brendan, 2026-11-06). A start while the transport
-- runs is no PLAY: the saved tempo's pad restarts it by the same bus, under a finger on the drum page.
function R.start(st)
  if st.kind == "perform" or st.kind == "songs" or st.kind == "diag" then return {} end
  return go(st, "perform", 0)
end


-- ------------------------------------------------------------------ the phone's voice page

local function row_of(a)
  local r = math.floor(num(a[1]))
  return (r >= 1 and r <= R.ROWS) and r or nil
end

-- Whether a behavior has no room for another voice than row r's (R.ROOM).
local function full(st, m, r)
  if not R.ROOM[m] then return false end
  local count = 0
  for x = 1, R.ROWS do
    local o = st.voices[x]
    if x ~= r and o and o.behavior == m then count = count + 1 end
  end
  return count >= R.ROOM[m]
end

-- A name no other voice but row r's has: the instrument's, then sine_2, the first number from 2 free.
local function new_name(st, base, r)
  local has = {}
  for x = 1, R.ROWS do
    if x ~= r and st.voices[x] then has[st.voices[x].name] = true end
  end
  if not has[base] then return base end
  local n = 2
  while has[base .. "_" .. n] do n = n + 1 end
  return base .. "_" .. n
end

-- A voice's name as new_name gave it, never one typed: the instrument's, alone or with a number.
local function default_name(name, instrument)
  if name == instrument then return true end
  local head, n = name:sub(1, #instrument + 1), name:sub(#instrument + 2)
  return head == instrument .. "_" and n:match("^%d+$") ~= nil
end

-- A voice's instrument changed: a name it was given for the old one goes with it, so the right column, which
-- shows the name, never names an instrument it isn't on (Brendan, 2026-11-29). A name typed stays.
local function follow_name(st, r, was)
  local v = st.voices[r]
  if default_name(v.name, was) then v.name = new_name(st, v.instrument, r) end
end

function R.rename(st, a)
  local r = row_of(a)
  local v = r and st.voices[r]
  if not v then return {} end
  local name = clean({ table.unpack(a, 2) })
  if not name or name == v.name then return {} end
  v.name = name
  return changed(st, {})
end

-- What a voice does: its instrument stays if the behavior can play on it, else the first one free. The
-- page follows, if it is this voice's left page.
function R.set_behavior(st, a)
  local r = row_of(a)
  local v = r and st.voices[r]
  local m = renamed(a[2])
  if not v then return {} end
  if not FOR[m] then return { R.fail("bad-behavior") } end
  if v.behavior == m then return {} end
  if full(st, m, r) then return { report("warn", "too-many-" .. m) } end
  local was = v.behavior
  v.behavior = m
  v.engine = free_engine(st, m, r)
  if not FOR[m][v.instrument] then
    local before = v.instrument
    v.instrument = first_free(st, m, r)
    follow_name(st, r, before)
  end
  local out = lost_drums(was, changed(st, {}))
  if st.row == r then show(st, out) end
  return out
end

-- A voice's instrument. The phone has already asked, if another voice has it.
function R.set_instrument(st, a)
  local r = row_of(a)
  local v = r and st.voices[r]
  local m = a[2]
  if not v then return {} end
  if not FOR[v.behavior][m] then return { R.fail("bad-instrument") } end
  if v.instrument == m then return {} end
  local before = v.instrument
  v.instrument = m
  follow_name(st, r, before)
  local out = changed(st, {})
  if st.row == r then show(st, out) end
  return out
end

-- add <row> <behavior> <instrument>: a voice on an unused row, as the phone chose it, named for what
-- it plays on (Brendan, 2026-11-29: the left column shows the behavior, the right the name), and its
-- setup page. The phone has already asked, if another voice has the instrument.
function R.add(st, a)
  local r = row_of(a)
  local m, i = renamed(a[2]), a[3]
  if not r or st.voices[r] then return {} end
  if not FOR[m] then return { R.fail("bad-behavior") } end
  if not FOR[m][i] then return { R.fail("bad-instrument") } end
  if full(st, m, r) then return { report("warn", "too-many-" .. m) } end
  st.voices[r] = { name = new_name(st, i, r), behavior = m, instrument = i, engine = free_engine(st, m, r) }
  return go(st, "setup", r, changed(st, {}))
end

-- A voice gone: back to the performance page if it was on show.
function R.remove(st, a)
  local r = row_of(a)
  if not (r and st.voices[r]) then return {} end
  local was = st.voices[r].behavior
  st.voices[r] = nil
  local out = lost_drums(was, changed(st, {}))
  if st.row == r then go(st, "perform", 0, out) end
  return out
end

-- move <from> <to>: a voice held on the phone's rails and dragged to another row (Brendan, 2026-11-28:
-- "just as with songs and sections"), the rows between closing up behind it (H.row_moved). Its engine
-- goes with it, so it plays on as it was, and so does all that is kept a row: its sound (u_sound), its
-- controls in play (u_perform), whether its knobs reset as each section starts (u_song), and the page on
-- show, if it was this voice's. Those are told first, so the rows that follow find them in place.
function R.move(st, a)
  local from, to = math.floor(num(a[1])), math.floor(num(a[2]))
  if from == to or from < 1 or from > R.ROWS or to < 1 or to > R.ROWS or not st.voices[from] then return {} end
  st.voices = H.moved(st.voices, from, to, R.ROWS)
  st.row = H.row_moved(st.row, from, to)
  for _, b in pairs(st.back) do b.row = H.row_moved(b.row, from, to) end
  local out = { { "sound", "move", { from, to } }, { "perform", "move", { from, to } },
                { "save", "rows", { from, to } }, { "save", "voices", R.line(st) } }
  if st.kind == "voice" or st.kind == "setup" then out[#out + 1] = { "page", "page", { st.kind, st.row } } end
  return tell_rows(st, out)
end

-- ------------------------------------------------------------------ a section's voices

-- A section with no voices yet, one from before there were any: what a song held then, a drum page,
-- and the generator's two lines on the instruments they played on. Only what a new song needs to
-- start with.
local function seed(st)
  st.voices = {
    [1] = { name = "drums", behavior = "sequencer", instrument = "kit" },
    [2] = { name = "chords", behavior = "harmony", instrument = "strings", engine = 1 },
    [3] = { name = "melody", behavior = "melody", instrument = "fm", engine = 1 },
  }
end

-- What the page on show hangs on: its name, kind and row, and its voice's engine and instrument.
local function shown(st)
  local v = st.voices[st.row]
  return table.concat({ R.page_name(st), st.kind, st.row, R.engine_of(st, st.row) or 0,
                        v and v.instrument or "-" }, " ")
end

-- restore voices <atoms>: the section starting holds these (Brendan, 2026-11-25: a section's own,
-- where the song held one set for all of them), four atoms a row (R.line), or three in a section saved
-- before a voice kept its engine (2026-11-28), whose voices take theirs by row order, as they had them.
-- None: it is seeded, and saved so, which is no change to it. It comes at every section's start, so the same voices again say nothing; voices that differ
-- are assigned, and the page on show follows only if what it hangs on changed. A voice's page from
-- the last power-off waited for the first: the auto file is read before the song is.
function R.restore(st, a)
  local was = st.restored and table.concat(R.line(st), " ") or nil
  local page = shown(st)
  st.restored = true
  st.voices = {}
  local stride = #a >= 4 * R.ROWS and 4 or 3
  for r = 1, R.ROWS do
    local i = (r - 1) * stride
    local name, behavior, instrument = a[i + 1], a[i + 2], a[i + 3]
    behavior = renamed(behavior)
    if type(name) == "number" then name = string.format("%g", name) end
    if type(name) == "string" and name ~= "-" and FOR[behavior] and FOR[behavior][instrument] then
      local e = stride == 4 and math.floor(num(a[i + 4])) or 0
      st.voices[r] = { name = name, behavior = behavior, instrument = instrument,
                       engine = LINED[behavior] and e >= 1 and e <= R.ENGINES and e or nil }
    end
  end
  -- A voice of a line with no engine, or one an earlier row's voice has, takes the first free.
  local had = { harmony = {}, melody = {} }
  for r = 1, R.ROWS do
    local v = st.voices[r]
    if v and LINED[v.behavior] then
      if not v.engine or had[v.behavior][v.engine] then
        v.engine = nil
        v.engine = free_engine(st, v.behavior, r)
      end
      if v.engine then had[v.behavior][v.engine] = true end
    end
  end
  -- A section that holds no line is given the seed's. One whose line names no voice has none: a new
  -- song's blank section, or the last voice removed (Brendan, 2026-11-25).
  local out = {}
  if #a == 0 then
    seed(st)
    out[1] = { "seed", "seed", R.line(st) }
  end
  tell_drums(st, out)
  local due = st.page_due
  st.page_due = nil
  if was == table.concat(R.line(st), " ") and not due then return out end
  for _, e in ipairs(assign(st)) do out[#out + 1] = e end
  if due and st.voices[due.row] then st.kind, st.row = due.kind, due.row end
  if (st.kind == "voice" or st.kind == "setup") and not st.voices[st.row] then
    return go(st, "perform", 0, out)
  end
  if was and shown(st) == page then return tell_rows(st, out) end
  return show(st, out)
end

-- restore page <kind> <row>: where it was at the last power-off. A voice's page waits for the section's
-- voices, if they haven't come yet.
function R.restore_page(st, a)
  local kind, row = a[1], math.floor(num(a[2]))
  if kind == "voice" or kind == "setup" then
    if not st.voices[row] then
      st.page_due = { kind = kind, row = row }
      return {}
    end
  elseif kind ~= "perform" and kind ~= "songs" and kind ~= "diag" then
    return {}
  end
  return go(st, kind, row)
end

-- ------------------------------------------------------------------ what the surfaces show

-- g_grid: the row on show, 0 for none; whether it is the left or right page; each row's behavior.
function R.grid(st)
  local a = { st.row, st.kind }
  for r = 1, R.ROWS do
    local v = st.voices[r]
    a[#a + 1] = v and v.behavior or "-"
  end
  return a
end

-- /cutit/voices, field by field, in the order it goes: a name, how many atoms it takes, what writes
-- them and, for a field of groups, what each group holds. The page's name, its kind and row, then the
-- section's voices, name, behavior and instrument a row (not their engines, which the phone needn't know).
-- The phone knows from these which rows to light and what an instrument's other voice is. 27 atoms. The app reads the list by position, and takes each
-- field's place from this table: phone/state-at.py writes them into phone/CutIt/StateAt.swift, and
-- test/gate/app-assert.py fails when that file is behind.
R.PHONE_FIELDS = {
  { "page", 1, function(st, a) a[#a + 1] = R.page_name(st) end },
  { "kind", 1, function(st, a) a[#a + 1] = st.kind end },
  { "row", 1, function(st, a) a[#a + 1] = st.row end },
  { "voice", 3 * R.ROWS, function(st, a)
    for r = 1, R.ROWS do
      local v = st.voices[r]
      a[#a + 1] = v and v.name or "-"
      a[#a + 1] = v and v.behavior or "-"
      a[#a + 1] = v and v.instrument or "-"
    end
  end, { "name", "behavior", "instrument" } },
}
R.PHONE, R.PHONE_AT = H.laid(R.PHONE_FIELDS)
function R.phone(st) return H.written(R.PHONE_FIELDS, st) end

-- ------------------------------------------------------------------ what arrives

-- From u_map, <arg> <value>: left-N, right-N and setup, a press, any non-zero value.
R.controls = {}
for r = 1, R.ROWS do
  R.controls["left-" .. r] = function(st) return R.left(st, r) end
  R.controls["right-" .. r] = function(st) return R.right(st, r) end
end
R.controls.setup = function(st) return R.setup(st) end

-- From u_net: the app's own rails and voice page.
R.phone_cmds = {
  left = function(st, a) return R.left(st, a[1]) end,
  right = function(st, a) return R.right(st, a[1]) end,
  aux = function(st) return R.aux(st) end,
  setup = function(st) return R.setup(st) end,
  name = function(st, a) return R.rename(st, a) end,
  add = function(st, a) return R.add(st, a) end,
  behavior = function(st, a) return R.set_behavior(st, a) end,
  instrument = function(st, a) return R.set_instrument(st, a) end,
  remove = function(st, a) return R.remove(st, a) end,
  move = function(st, a) return R.move(st, a) end,
}

R.internal = {
  init = function() return {} end,
  play = function(st) return R.start(st) end,
  restore = function(st, a)
    local key = a[1]
    if key == "voices" then return R.restore(st, { table.unpack(a, 2) }) end
    if key == "page" then return R.restore_page(st, { table.unpack(a, 2) }) end
    return {}
  end,
}

return R
