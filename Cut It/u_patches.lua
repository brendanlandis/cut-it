-- u_patches.lua -- a section's patches and the page on show. A row of the Launchpad is a patch: its
-- right button chooses the patch's instrument, names it and sets it, and the button across from it, on
-- the left, is what it does (Brendan, 2026-11-06). Plain Lua with no Pd in it, so
-- test/gate/lua/u_patches_test.lua runs it on the Mac with lua.org's interpreter. u_patches-lua.pd_lua
-- is its Pd face, and u_patches.pd keeps the cords. ref/component/patches.md.
--
-- The state is a plain table and every rule a function of it. Every rule returns what leaves, in
-- order, as {outlet, selector, atoms}:
--   {"mode", <page>, {}}                     the mode bus: the page, the map's key and g_grid's
--   {"grid", "patches", {row, kind, 8 kinds, 8 colors}} g_grid: the row on show, each row's behavior and color
--   {"save", "patches", {atoms}}             the state bus: put section patches, with the section
--   {"save", "rows", {from, to}}             the state bus: put rows, a patch moved, to u_song
--   {"seed", "seed", {atoms}}                the state bus: put seed-section patches, what it starts as
--   {"page", "page", {kind, row}}            the state bus: put auto page, across a power cycle
--   {"engine", "assign", {e, line, instrument}}   c_melody <e>: this line plays on this instrument, or off
--   {"engine", "active", {e}}                the c_melody the page's patch is in, 0 for neither
--   {"synth", "instrument", {instrument}}    c_synth: the instrument the nanoKEY plays
--   {"perform", "rows", {row, 8 engines}}    u_perform: the row on show and each row's engine, its line's or its sampler's
--   {"sound", "names", {8 names}}            u_sound: each row's name, - for none, just before rows
--   {"sound", "rows", {row, 8 of instrument, engine, line}}   u_sound: the same, and each row's instrument
--   {"sound", "rename", {row, name}}         u_sound: a row renamed, and the saved patch it plays with it
--   {"perform" | "sound", "move", {from, to}}   u_perform, u_sound: a patch moved, and what they keep of it
--   {"phone", "patches", {atoms}}            u_net: /cutit/patches
--   {"drums", "seq-row", {e, row}}           c_steps <e>: the row of its sequencer patch, 0 for none, so its sampler plays
--   {"drums", "clear", {e}}                  c_steps <e>: its sequencer patch went or came, and its pattern
--   {"drums", "active", {e}}                 c_steps <e>: the sequencer patch's page on show is its
--   {"err", "fail" | "warn", {"u_patches", text}}   err (C-12)

local R = {}
-- The rules' shared helpers, from beside this file (lua-rules.lua).
local H = dofile((debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "") .. "lua-rules.lua")

R.ROWS = 8
-- How many of each generator line there are: c_melody is built this many times, a harmony line and
-- a melody line in each (u_root.pd), as many as there are rows.
R.ENGINES = H.ENGINES
-- What a patch does, and what it can do that on. Harmony, melody and the drum page are ways of doing
-- that, not patches. There are four drum sequencers, c_steps' engines, each its own sampler (Brendan,
-- 2026-11-29: "4, sounds up to 6 s"), and so four patches of it.
-- notes is the notes line, a piano roll (Brendan, 2026-12-04), in a c_melody of its own.
R.BEHAVIORS = { "sequencer", "notes", "harmony", "melody", "keys" }
-- Each behavior's name on the phone, where it isn't the behavior's own (Brendan, 2026-12-04: the sequencer
-- shown as sequencer (samples), beside sequencer (notes)).
R.SHOWN = { sequencer = "sequencer (samples)", notes = "sequencer (notes)" }
R.INSTRUMENTS = { H.SAMPLER, table.unpack(H.melodic()) }
-- What each behavior plays on, in the order a patch starts on them: the first one no other patch has.
R.PLAYS = { sequencer = { H.SAMPLER }, harmony = { "strings", "fm", "sine", "saw", "square" },
            melody = { "fm", "strings", "saw", "square", "sine" },
            notes = { "fm", "strings", "saw", "square", "sine" },
            keys = { "fm", "strings", "sine", "saw", "square" } }
local FOR, START = {}, R.PLAYS
for behavior, list in pairs(R.PLAYS) do
  FOR[behavior] = {}
  for _, m in ipairs(list) do FOR[behavior][m] = true end
end
-- The engines each behavior's patches are in: c_steps' four, and c_melody's, a line of each a row's worth.
local COUNT = { sequencer = H.SAMPLERS, harmony = R.ENGINES, melody = R.ENGINES, notes = R.ENGINES }
-- How many patches a behavior takes: one an engine, and any number of keys, which have none here
-- (Brendan, 2026-11-28: as many as like of any patch but hardware).
R.ROOM = { sequencer = H.SAMPLERS, harmony = R.ENGINES, melody = R.ENGINES, notes = R.ENGINES }
-- The sequencer's behavior was drums until 2026-11-29: a section saved then, or a phone not yet
-- reinstalled, still says it.
local function renamed(m)
  return m == "drums" and "sequencer" or m
end
-- The behaviors that play a c_melody line, each patch of them on an engine of its own. A harmony patch and a
-- melody patch can share one; a notes patch has its engine to itself, all five of its Pd voices.
local LINED = { harmony = true, melody = true, notes = true }
local function apart(a, b)
  return a ~= b and (a == "notes" or b == "notes")
end
-- Hardware is one patch's; the phone warns before a second patch takes it (Brendan, 2026-11-06).
R.HARDWARE = H.HARDWARE

-- A name, as lua-rules.lua makes it: lowercase, one symbol, spaces as _, this long at most.
R.MAX_NAME = H.MAX_NAME

local num = H.num

local function report(level, text) return H.report("u_patches", level, text) end
function R.fail(text) return report("fail", text) end

local clean = H.name

-- The page on show: perform, a patch's behavior page (its left button's) or its setup (its right's),
-- the songs page or the diagnostics.
-- told: what each engine's lines were last told they play on (assign), "<engine><h, m or n>" each.
function R.new()
  return { patches = {}, kind = "perform", row = 0, back = {}, told = {} }
end

-- The map's name for a page: perform, drums, harmony, melody, keys, sound, songs, diag. A sequencer
-- patch's page is the map's drums page, which kept its name when the behavior was renamed (2026-11-29).
function R.page_name(st)
  if st.kind == "behavior" then
    local v = st.patches[st.row]
    if v and v.behavior == "sequencer" then return "drums" end
    return v and v.behavior or "perform"
  elseif st.kind == "setup" then
    return "sound"
  end
  return st.kind
end

-- The patches as a section saves them: name, behavior, instrument, engine and color a row, - - - 0 0 for
-- one with none, and 0 for a patch in no engine.
function R.line(st)
  local a = {}
  for r = 1, R.ROWS do
    local v = st.patches[r]
    a[#a + 1] = v and v.name or "-"
    a[#a + 1] = v and v.behavior or "-"
    a[#a + 1] = v and v.instrument or "-"
    a[#a + 1] = v and v.engine or 0
    a[#a + 1] = v and v.color or 0
  end
  return a
end

-- A patch's color, one of the eight on the phone and the Launchpad, its own wherever it moves (Brendan,
-- 2026-11-29: "they should keep their assigned colors"): a new patch takes its row's, unless another
-- patch has it, and then the first no patch has.
R.COLORS = 8
local function free_color(st, r)
  local used = {}
  for x = 1, R.ROWS do
    local v = st.patches[x]
    if x ~= r and v and v.color then used[v.color] = true end
  end
  if not used[r] then return r end
  for c = 1, R.COLORS do
    if not used[c] then return c end
  end
  return r
end

-- Each c_melody line's patch: { harmony = {[e] = row}, melody = {[e] = row}, notes = {[e] = row} }.
local function lines(st)
  local out = { harmony = {}, melody = {}, notes = {} }
  for r = 1, R.ROWS do
    local v = st.patches[r]
    if v and v.engine and out[v.behavior] then out[v.behavior][v.engine] = r end
  end
  return out
end

-- The c_melody a row's patch is in, or nil. A patch keeps its engine, wherever it moves, so it plays on
-- as it was; a patch made, or made to do something else, takes the first one free (free_engine).
function R.engine_of(st, row)
  local v = st.patches[row]
  return v and LINED[v.behavior] and v.engine or nil
end

-- The c_steps a row's sequencer patch is in, or nil.
function R.drums_of(st, row)
  local v = st.patches[row]
  return v and v.behavior == "sequencer" and v.engine or nil
end

-- The first engine of this behavior no patch but row r's is in, or nil for none.
-- A patch going back to a behavior it left takes the engine it left, while no other patch has, so
-- that behavior's settings are as it left them (Brendan, 2026-11-29: switching keeps each one's settings
-- intact); the engine kept its line's state (c_melody's assign off). Any other patch takes the first engine
-- no patch has or left, else the first no patch has. A notes patch's engine is no other line's, and theirs
-- not its (LINED).
local function free_engine(st, behavior, r, was)
  if not COUNT[behavior] then return nil end
  local used, left = {}, {}
  for x = 1, R.ROWS do
    local v = st.patches[x]
    if x ~= r and v and v.engine and (v.behavior == behavior
       or LINED[behavior] and LINED[v.behavior] and apart(behavior, v.behavior)) then
      used[v.engine] = true
    end
    if x ~= r and v and v.was and v.was[behavior] then left[v.was[behavior]] = true end
  end
  if was and was <= COUNT[behavior] and not used[was] then return was end
  for e = 1, COUNT[behavior] do
    if not used[e] and not left[e] then return e end
  end
  for e = 1, COUNT[behavior] do
    if not used[e] then return e end
  end
  return nil
end

-- An instrument another patch has, as the phone needs to warn: the row, or nil.
function R.taken(st, instrument, row)
  for r = 1, R.ROWS do
    local v = st.patches[r]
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

-- What the engines play on: each line of each engine, its patch's instrument or off, said where it isn't what
-- that line was last told. Each goes to all eight engines, and a section starting says them on its downbeat:
-- all 24 every time were 192 calls there (Brendan, 2026-12-04: a glitch on a section's first step).
local function assign(st)
  local out = {}
  local l = lines(st)
  for e = 1, R.ENGINES do
    local h, m, n = st.patches[l.harmony[e] or 0], st.patches[l.melody[e] or 0], st.patches[l.notes[e] or 0]
    for _, x in ipairs({ { "h", h }, { "m", m }, { "n", n } }) do
      local key, now = e .. x[1], x[2] and x[2].instrument or "off"
      if st.told[key] ~= now then
        st.told[key] = now
        out[#out + 1] = { "engine", "assign", { e, x[1], now } }
      end
    end
  end
  return out
end

-- u_perform and u_sound: the row on show, and each row's engine and instrument. u_perform's names a
-- sequencer patch's c_steps too, so a sampler's control in play reaches its own sampler (u_perform's route).
local function tell_rows(st, out)
  local at = (st.kind == "behavior" or st.kind == "setup") and st.row or 0
  local rows = { at }
  for r = 1, R.ROWS do rows[r + 1] = R.engine_of(st, r) or R.drums_of(st, r) or 0 end
  out[#out + 1] = { "perform", "rows", rows }
  -- Each row's name first, so a patch going back to an instrument finds its name as it now is.
  local names = {}
  for r = 1, R.ROWS do names[r] = st.patches[r] and st.patches[r].name or "-" end
  out[#out + 1] = { "sound", "names", names }
  local sound = { at }
  for r = 1, R.ROWS do
    local v = st.patches[r]
    sound[#sound + 1] = v and v.instrument or "-"
    sound[#sound + 1] = R.engine_of(st, r) or 0
    sound[#sound + 1] = v and ({ harmony = "h", melody = "m", notes = "n" })[v.behavior] or "-"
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
  local v = st.patches[st.row]
  if v and (st.kind == "behavior" or st.kind == "setup") then
    out[#out + 1] = { "engine", "active", { R.engine_of(st, st.row) or 0 } }
    -- A sequencer patch's: its c_steps draws the drum page and tells the phone. Any other's leaves the last.
    if R.drums_of(st, st.row) then out[#out + 1] = { "drums", "active", { R.drums_of(st, st.row) } } end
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

-- Each c_steps' sequencer patch's row, 0 for none. With none its sampler plays nothing (Brendan, 2026-11-26),
-- as the generator's lines play nothing with no patch of theirs (assign); the row is whose knobs it
-- keeps as a section starts (u_song's tweaks). Each is told when it changes.
function R.drum_rows(st)
  local rows = {}
  for e = 1, H.SAMPLERS do rows[e] = 0 end
  for r = 1, R.ROWS do
    local e = R.drums_of(st, r)
    if e then rows[e] = r end
  end
  return rows
end

local function tell_drums(st, out)
  st.drums_told = st.drums_told or {}
  for e, r in ipairs(R.drum_rows(st)) do
    if st.drums_told[e] ~= r then
      st.drums_told[e] = r
      out[#out + 1] = { "drums", "seq-row", { e, r } }
    end
  end
  return out
end

local function changed(st, out)
  out[#out + 1] = { "save", "patches", R.line(st) }
  for _, e in ipairs(assign(st)) do out[#out + 1] = e end
  tell_drums(st, out)
  return tell_rows(st, out)
end

-- A sequencer patch gone, removed or made another, or one made: its engine's pattern goes (Brendan,
-- 2026-11-26), so a patch starts from an empty pattern, whatever the section held in that engine
-- before. c_steps clears it, and puts that as a change to the section, which revert brings back.
local function clear_drums(e, out)
  if e then out[#out + 1] = { "drums", "clear", { e } } end
  return out
end

-- ------------------------------------------------------------------ the buttons

-- A left button: what that patch does, its behavior's page. The lit one again goes back to the
-- performance page. A row with no patch does nothing.
function R.left(st, n)
  local r = math.floor(num(n))
  if not st.patches[r] then return {} end
  if st.kind == "behavior" and st.row == r then return go(st, "perform", 0) end
  return go(st, "behavior", r)
end

-- A right button: that patch's setup; the lit one again goes back to the performance page. An unused
-- row's is the setup of a patch not made yet, where the phone chooses what it does and on what: no
-- patch until its add (Brendan, 2026-11-25; it made a keys patch at once, to be put right after).
function R.right(st, n)
  local r = math.floor(num(n))
  if r < 1 or r > R.ROWS then return {} end
  if st.kind == "setup" and st.row == r then return go(st, "perform", 0) end
  return go(st, "setup", r)
end

-- A page of its own, opened from anywhere and closed by the same button, back to where it was, each
-- keeping its own way back, so songs and the diagnostics can be opened over each other. A patch that
-- has gone since is the performance page.
local function toggle(st, kind)
  if st.kind == kind then
    local b = st.back[kind] or { kind = "perform", row = 0 }
    if (b.kind == "behavior" or b.kind == "setup") and not st.patches[b.row] then
      return go(st, "perform", 0)
    end
    return go(st, b.kind, b.row)
  end
  st.back[kind] = { kind = st.kind, row = st.row }
  return go(st, kind, 0)
end

-- The phone's songs button, patches aux: the songs and sections page (Brendan, 2026-11-24). The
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


-- ------------------------------------------------------------------ the phone's patch page

local function row_of(a)
  local r = math.floor(num(a[1]))
  return (r >= 1 and r <= R.ROWS) and r or nil
end

-- show <row> <behavior or setup>: a tab of the phone's screen for a patch (Brendan, 2026-11-29), its
-- behavior's page or its setup; never the performance page, as a rail's lit button is.
function R.show_tab(st, a)
  local r, kind = row_of(a), a[2]
  if not (r and st.patches[r]) or (kind ~= "behavior" and kind ~= "setup") then return {} end
  if st.kind == kind and st.row == r then return {} end
  return go(st, kind, r)
end

-- Whether a behavior has no room for another patch than row r's (R.ROOM).
local function full(st, m, r)
  if not R.ROOM[m] then return false end
  local count = 0
  for x = 1, R.ROWS do
    local o = st.patches[x]
    if x ~= r and o and o.behavior == m then count = count + 1 end
  end
  return count >= R.ROOM[m]
end

-- A name no other patch but row r's has: the instrument's, then sine_2, the first number from 2 free.
local function new_name(st, base, r)
  local has = {}
  for x = 1, R.ROWS do
    if x ~= r and st.patches[x] then has[st.patches[x].name] = true end
  end
  if not has[base] then return base end
  local n = 2
  while has[base .. "_" .. n] do n = n + 1 end
  return base .. "_" .. n
end

-- A patch's name as new_name gave it, never one typed: the instrument's, alone or with a number.
local function default_name(name, instrument)
  if name == instrument then return true end
  local head, n = name:sub(1, #instrument + 1), name:sub(#instrument + 2)
  return head == instrument .. "_" and n:match("^%d+$") ~= nil
end

-- A patch's instrument changed: a name it was given for the old one goes with it, so the right column, which
-- shows the name, never names an instrument it isn't on (Brendan, 2026-11-29). A name typed stays.
local function follow_name(st, r, was)
  local v = st.patches[r]
  if default_name(v.name, was) then v.name = new_name(st, v.instrument, r) end
end

-- name <row> <words>, from the phone, or from u_sound as a saved patch is recalled or saved under another
-- name. The saved patch the row plays takes the name too, last, as the rows have it (Brendan, 2026-11-29:
-- one name for both). Each side stops at a name it already has.
function R.rename(st, a)
  local r = row_of(a)
  local v = r and st.patches[r]
  if not v then return {} end
  local name = clean({ table.unpack(a, 2) })
  if not name or name == v.name then return {} end
  v.name = name
  local out = changed(st, {})
  out[#out + 1] = { "sound", "rename", { r, name } }
  return out
end

-- What a patch does: its instrument stays if the behavior can play on it, else the first one free. The
-- page follows, if it is this patch's behavior page.
function R.set_behavior(st, a)
  local r = row_of(a)
  local v = r and st.patches[r]
  local m = renamed(a[2])
  if not v then return {} end
  if not FOR[m] then return { R.fail("bad-behavior") } end
  if v.behavior == m then return {} end
  if full(st, m, r) then return { report("warn", "too-many-" .. m) } end
  local lost = R.drums_of(st, r)
  v.was = v.was or {}
  -- A sequencer's pattern is cleared as its patch leaves it, so there's nothing to go back to.
  if v.engine and LINED[v.behavior] then v.was[v.behavior] = v.engine end
  v.behavior = m
  v.engine = free_engine(st, m, r, v.was[m])
  if not FOR[m][v.instrument] then
    local before = v.instrument
    v.instrument = first_free(st, m, r)
    follow_name(st, r, before)
  end
  local out = clear_drums(R.drums_of(st, r), clear_drums(lost, changed(st, {})))
  if st.row == r then show(st, out) end
  return out
end

-- A patch's instrument. The phone has already asked, if another patch has it.
function R.set_instrument(st, a)
  local r = row_of(a)
  local v = r and st.patches[r]
  local m = H.instrument(a[2])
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

-- add <row> <behavior> <instrument>: a patch on an unused row, as the phone chose it, named for what
-- it plays on (both of its columns show the name, Brendan, 2026-11-29), and its setup page. The phone has already asked, if another patch has the instrument.
function R.add(st, a)
  local r = row_of(a)
  local m, i = renamed(a[2]), H.instrument(a[3])
  if not r or st.patches[r] then return {} end
  if not FOR[m] then return { R.fail("bad-behavior") } end
  if not FOR[m][i] then return { R.fail("bad-instrument") } end
  if full(st, m, r) then return { report("warn", "too-many-" .. m) } end
  st.patches[r] = { name = new_name(st, i, r), behavior = m, instrument = i, engine = free_engine(st, m, r),
                   color = free_color(st, r) }
  return go(st, "setup", r, clear_drums(R.drums_of(st, r), changed(st, {})))
end

-- A patch gone: back to the performance page if it was on show.
function R.remove(st, a)
  local r = row_of(a)
  if not (r and st.patches[r]) then return {} end
  local lost = R.drums_of(st, r)
  st.patches[r] = nil
  local out = clear_drums(lost, changed(st, {}))
  if st.row == r then go(st, "perform", 0, out) end
  return out
end

-- move <from> <to>: a patch held on the phone's rails and dragged to another row (Brendan, 2026-11-28:
-- "just as with songs and sections"), the rows between closing up behind it (H.row_moved). Its engine
-- goes with it, so it plays on as it was, and so does all that is kept a row: its sound (u_sound), its
-- controls in play (u_perform), whether its knobs reset as each section starts (u_song), and the page on
-- show, if it was this patch's. Those are told first, so the rows that follow find them in place.
function R.move(st, a)
  local from, to = math.floor(num(a[1])), math.floor(num(a[2]))
  if from == to or from < 1 or from > R.ROWS or to < 1 or to > R.ROWS or not st.patches[from] then return {} end
  st.patches = H.moved(st.patches, from, to, R.ROWS)
  st.row = H.row_moved(st.row, from, to)
  for _, b in pairs(st.back) do b.row = H.row_moved(b.row, from, to) end
  local out = { { "sound", "move", { from, to } }, { "perform", "move", { from, to } },
                { "save", "rows", { from, to } }, { "save", "patches", R.line(st) } }
  if st.kind == "behavior" or st.kind == "setup" then out[#out + 1] = { "page", "page", { st.kind, st.row } } end
  tell_drums(st, out)
  return tell_rows(st, out)
end

-- ------------------------------------------------------------------ a section's patches

-- A section with no patches yet, one from before there were any: what a song held then, a drum page,
-- and the generator's two lines on the instruments they played on. Only what a new song needs to
-- start with.
local function seed(st)
  st.patches = {
    [1] = { name = "drums", behavior = "sequencer", instrument = H.SAMPLER, engine = 1, color = 1 },
    [2] = { name = "chords", behavior = "harmony", instrument = "strings", engine = 1, color = 2 },
    [3] = { name = "melody", behavior = "melody", instrument = "fm", engine = 1, color = 3 },
  }
end

-- What the page on show hangs on: its name, kind and row, and its patch's engine and instrument.
local function shown(st)
  local v = st.patches[st.row]
  return table.concat({ R.page_name(st), st.kind, st.row, R.engine_of(st, st.row) or 0,
                        R.drums_of(st, st.row) or 0, v and v.instrument or "-" }, " ")
end

-- restore patches <atoms>: the section starting holds these (Brendan, 2026-11-25: a section's own,
-- where the song held one set for all of them), five atoms a row (R.line); four in a section saved before
-- a patch kept its color (2026-11-29), whose patches take theirs as a new patch does; or three, before a
-- patch kept its engine (2026-11-28), whose patches take theirs by row order, as they had them.
-- None: it is seeded, and saved so, which is no change to it. It comes at every section's start, so the same patches again say nothing; patches that differ
-- are assigned, and the page on show follows only if what it hangs on changed. A patch's page from
-- the last power-off waited for the first: the auto file is read before the song is.
function R.restore(st, a)
  local was = st.restored and table.concat(R.line(st), " ") or nil
  local page = shown(st)
  st.restored = true
  -- What a patch remembers of the behaviors it left goes with it into the next section, where it's the same patch.
  local before = st.patches
  st.patches = {}
  local stride = #a >= 5 * R.ROWS and 5 or (#a >= 4 * R.ROWS and 4 or 3)
  for r = 1, R.ROWS do
    local i = (r - 1) * stride
    local name, behavior, instrument = a[i + 1], a[i + 2], a[i + 3]
    behavior, instrument = renamed(behavior), H.instrument(instrument)
    if type(name) == "number" then name = string.format("%g", name) end
    if type(name) == "string" and name ~= "-" and FOR[behavior] and FOR[behavior][instrument] then
      local e = stride >= 4 and math.floor(num(a[i + 4])) or 0
      local c = stride == 5 and math.floor(num(a[i + 5])) or 0
      local most = COUNT[behavior]
      st.patches[r] = { name = name, behavior = behavior, instrument = instrument,
                       engine = most and e >= 1 and e <= most and e or nil,
                       color = c >= 1 and c <= R.COLORS and c or nil }
      local o = before[r]
      if o and o.name == name then st.patches[r].was = o.was end
    end
  end
  -- A patch with no color, saved before a patch kept one (2026-11-29), or one an earlier row's patch has,
  -- takes its row's if it's free, else the first free, as a new patch does.
  local colored = {}
  for r = 1, R.ROWS do
    local v = st.patches[r]
    if v and v.color and colored[v.color] then v.color = nil end
    if v and v.color then colored[v.color] = true end
  end
  for r = 1, R.ROWS do
    local v = st.patches[r]
    if v and not v.color then v.color = free_color(st, r) end
  end
  -- A patch with no engine, or one an earlier row's patch has, takes the first free: a sequencer patch
  -- saved before there were four (2026-11-29) says 0, and takes the first.
  -- A notes patch on an engine an earlier row's other line has, or the other way round, does too.
  local had = { harmony = {}, melody = {}, sequencer = {}, notes = {} }
  local function clash(b, e)
    if had[b][e] then return true end
    for other in pairs(LINED) do
      if LINED[b] and had[other][e] and apart(b, other) then return true end
    end
    return false
  end
  for r = 1, R.ROWS do
    local v = st.patches[r]
    if v and COUNT[v.behavior] then
      if not v.engine or clash(v.behavior, v.engine) then
        v.engine = nil
        v.engine = free_engine(st, v.behavior, r)
      end
      if v.engine then had[v.behavior][v.engine] = true end
    end
  end
  -- A section that holds no line is given the seed's. One whose line names no patch has none: a new
  -- song's blank section, or the last patch removed (Brendan, 2026-11-25).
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
  if due and st.patches[due.row] then st.kind, st.row = due.kind, due.row end
  if (st.kind == "behavior" or st.kind == "setup") and not st.patches[st.row] then
    return go(st, "perform", 0, out)
  end
  if was and shown(st) == page then return tell_rows(st, out) end
  return show(st, out)
end

-- restore page <kind> <row>: where it was at the last power-off. A patch's page waits for the section's
-- patches, if they haven't come yet. An auto file saved before 2026-11-29 calls the behavior page voice.
function R.restore_page(st, a)
  local kind, row = a[1], math.floor(num(a[2]))
  if kind == "voice" then kind = "behavior" end
  if kind == "behavior" or kind == "setup" then
    if not st.patches[row] then
      st.page_due = { kind = kind, row = row }
      return {}
    end
  elseif kind ~= "perform" and kind ~= "songs" and kind ~= "diag" then
    return {}
  end
  return go(st, kind, row)
end

-- ------------------------------------------------------------------ what the surfaces show

-- Each row's color for the phone and the Launchpad: its patch's, or for a row with none, the one a patch
-- made there would take.
function R.colors(st)
  local a = {}
  for r = 1, R.ROWS do
    local v = st.patches[r]
    a[r] = v and v.color or free_color(st, r)
  end
  return a
end

-- g_grid: the row on show, 0 for none; whether it is the left or right page, behavior or setup; each row's behavior, then
-- each row's color (R.colors).
function R.grid(st)
  local a = { st.row, st.kind }
  for r = 1, R.ROWS do
    local v = st.patches[r]
    a[#a + 1] = v and v.behavior or "-"
  end
  for _, c in ipairs(R.colors(st)) do a[#a + 1] = c end
  return a
end

-- /cutit/patches, field by field, in the order it goes: a name, how many atoms it takes, what writes
-- them and, for a field of groups, what each group holds. The page's name, its kind and row, then the
-- section's patches, name, behavior and instrument a row (not their engines, which the phone needn't know),
-- then each row's color (R.colors). The phone knows from these which rows to light, in what color, and
-- what an instrument's other patch is. 35 atoms. The app reads the list by position, and takes each
-- field's place from this table: phone/state-at.py writes them into phone/CutIt/StateAt.swift, and
-- test/gate/app-assert.py fails when that file is behind.
R.PHONE_FIELDS = {
  { "page", 1, function(st, a) a[#a + 1] = R.page_name(st) end },
  { "kind", 1, function(st, a) a[#a + 1] = st.kind end },
  { "row", 1, function(st, a) a[#a + 1] = st.row end },
  { "patch", 3 * R.ROWS, function(st, a)
    for r = 1, R.ROWS do
      local v = st.patches[r]
      a[#a + 1] = v and v.name or "-"
      a[#a + 1] = v and v.behavior or "-"
      a[#a + 1] = v and v.instrument or "-"
    end
  end, { "name", "behavior", "instrument" } },
  { "color", R.ROWS, function(st, a)
    for _, c in ipairs(R.colors(st)) do a[#a + 1] = c end
  end },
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

-- From u_net: the app's own rails and patch page.
R.phone_cmds = {
  left = function(st, a) return R.left(st, a[1]) end,
  right = function(st, a) return R.right(st, a[1]) end,
  show = function(st, a) return R.show_tab(st, a) end,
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
    -- A section saved before 2026-11-29 holds its patches as voices.
    if key == "patches" or key == "voices" then return R.restore(st, { table.unpack(a, 2) }) end
    if key == "page" then return R.restore_page(st, { table.unpack(a, 2) }) end
    return {}
  end,
}

return R
