-- u_song.lua -- the songs: each one's sections, its draft and its saved copy; the one loaded, its
-- section playing and the one queued; the setlists, and the song a key, the next arrow or the phone
-- loads; and the text of their files. Plain Lua with no Pd in it, so
-- test/gate/lua/u_song_test.lua runs it on the Mac with lua.org's interpreter. u_song-lua.pd_lua
-- is its Pd face, which reads and writes the files, and u_song.pd keeps the cords, the state bus,
-- the transport and the draft's timer. ref/component/songs.md.
--
-- A song holds what all its sections share, under each part's key, its saved patches (song-patches) and
-- each sampler's sound (put song <key>). A section is its name, its length in bars (0 loops until another is
-- queued) and its parts: what each part of the instrument put while it played, under the part's own key
-- (patches, sounds, drums to drums-4, tempo, synth, velocity), as the atoms it put. The store knows nothing about what a key means, as
-- u_state knows nothing (ref/component/state.md): a part puts `put section <key> <atoms...>` on the
-- state bus, which lands in the playing section, and a section starting sends every part it holds
-- back as `restore <key> <atoms...>`.
--
-- Several songs (Brendan, 2026-11-05), each its own draft: every song is a record in st.songs, of
-- its draft and its saved copy, and the one loaded is st.cur, its draft st.cur.song and its saved
-- copy st.cur.saved, which the rules for one song work on. The record is the only place a song
-- lives, loaded or not (2026-11-28): nothing of it is kept beside it in st to be put back by hand.
-- Setlists are songs in order.
--
-- The state is a plain table and every rule a function of it, so a live reload of the rules keeps
-- the songs. Every rule returns what leaves, in order, as {outlet, selector, atoms}:
--   {"state", "restore", {key, atoms...}}         to the state bus: a section starting
--   {"state", "stage", {key, atoms...}}           to the state bus: the same, read ahead (R.STAGED)
--   {"state", "commit", {key}}                    to the state bus: step 1, starting what was staged
--   {"state", "saved", {}}                        to the state bus: the song saved, as it stands
--   {"err", "fail" | "warn" | "info", {"u_song", text}}   to err (C-12)
--   {"files", "swap", {kit, a, b}}                the face: two pads' files in the kit's folder swapped
--   {"kit", "kit-move", {kit, a, b, fallback}}    to the kit-move bus: the same pads, to c_steps and u_sound
-- The top row's lamps (R.top) and the phone's lists (R.lists), with whether the song loaded is
-- unsaved (R.unsaved), are worked out from the state after every answer, by the face, and sent
-- when they change; and the face writes the files the state asks for (each song's dirty and
-- write_saved, st.index_dirty, st.removed).

local R = {}
-- The rules' shared helpers, from beside this file (lua-rules.lua).
local H = dofile((debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "") .. "lua-rules.lua")

-- The top row (Brendan, 2026-11-02): buttons 1 and 2 the arrows, back and forward a section,
-- 3 to 8 the six section buttons, which scroll a section at a time with the one playing.
R.BUTTONS = 6
-- A top-row button's lamp, as g_grid paints it: dark, a section, the section playing, the
-- section queued (blinking), an arrow that has somewhere to go, the next arrow when that is the next
-- song, blue, and that song queued (blinking) (Brendan, 2026-11-06).
R.DARK, R.SECTION, R.PLAYING, R.QUEUED, R.ARROW, R.NEXT_SONG, R.NEXT_QUEUED = 0, 1, 2, 3, 4, 5, 6
-- A section's length, in bars, each the pattern's loop, the global last step's steps (Brendan,
-- 2026-11-05): 0 loops until another is queued; the phone drags 0 to 64.
R.MAX_LENGTH = 64
-- A name, typed on the phone's keyboard: A to Z, space, - and ', and 0 to 9, lowercase here, at
-- most this long.
R.MAX_NAME = 20
-- With no song saved yet: one section, named so a copy of it is "section 2".
R.SONG, R.FIRST = "song 1", "section 1"
-- A section with no patches, in u_patches' words: eight rows, each no name, no behavior, no instrument.
-- A section that holds no patches line at all is given the seed's instead.
R.ROWS = 8
R.NO_PATCHES = {}
for i = 1, R.ROWS * 3 do R.NO_PATCHES[i] = "-" end
-- A new setlist is "set 2", and the first "set 1".
R.SET = "set 1"
-- The Organelle's keys, og-key-60 to og-key-84: key N loads the Nth song of the setlist chosen,
-- the lowest the opener, so a setlist holds at most this many.
R.KEYS = 25
local clip = H.clip

-- A number from a message, as Pd's [f] reads one: a symbol is 0.
local num = H.num

-- An atom as the files write it: a whole number as one, any other with %g, as Pd's own [text]
-- writes a float; a symbol as it is.
function R.fmt(x)
  if type(x) == "number" then
    if x == math.floor(x) and math.abs(x) < 1e15 then return string.format("%d", x) end
    return string.format("%g", x)
  end
  return tostring(x)
end

local function same_atoms(a, b)
  if a == b then return true end
  if #a ~= #b then return false end
  for i = 1, #a do
    if a[i] ~= b[i] then return false end
  end
  return true
end

-- A name from the atoms the phone sent: lowercase, the keyboard's characters only, single spaces,
-- at most R.MAX_NAME long. -> the name, or nil for one with nothing left in it.
function R.clean(atoms)
  local words = {}
  for _, a in ipairs(atoms or {}) do words[#words + 1] = R.fmt(a) end
  local s = table.concat(words, " "):lower()
  s = (s:gsub("[^a-z0-9 '%-]", ""))
  s = (s:gsub("%s+", " "))
  s = (s:gsub("^ ", ""))
  s = (s:sub(1, R.MAX_NAME):gsub(" $", ""))
  if s == "" then return nil end
  return s
end

-- A copy's name (Brendan, 2026-11-05): named after the one it copies, "verse" -> "verse 2", with
-- the first number from 2 that no section of the song has. A copy of "verse 2" is "verse 3". A
-- new song is "song 2" the same way, among the songs' names, and a new setlist "set 2".
function R.copy_name(song, name)
  local names = {}
  for i, s in ipairs(song.sections) do names[i] = s.name end
  return R.next_name(names, name)
end

function R.next_name(names, name)
  local base = name:match("^(.-) %d+$") or name
  local used = {}
  for _, n in ipairs(names) do used[n] = true end
  local n = 2
  while true do
    local suffix = " " .. n
    local cand = (base:sub(1, R.MAX_NAME - #suffix):gsub(" $", "")) .. suffix
    if not used[cand] then return cand end
    n = n + 1
  end
end

-- Parts are copied by reference: a part's atoms are never changed in place, only replaced by a
-- put, so a copy shares what has not changed, and comparing the draft with the saved song is a
-- glance at what has.
local function copy_parts(parts)
  local out = {}
  for k, v in pairs(parts) do out[k] = v end
  return out
end

-- A restore's atoms: the part's key, then its atoms, copied whole. A section starting sends some 5,000 on
-- its downbeat, and a copy an atom at a time cost 1.5 ms of it on the Organelle (Brendan, 2026-12-04: a
-- glitch on a section's first step).
local function keyed(k, atoms)
  if not atoms then return { k } end
  return { k, table.unpack(atoms) }
end

-- A copy of a song, keeping its sections' ids: the saved song's sections are the draft's, by id.
local function copy_song(song)
  local out = { name = song.name, parts = copy_parts(song.parts or {}), sections = {} }
  for i, s in ipairs(song.sections) do
    out.sections[i] = { id = s.id, name = s.name, length = s.length, parts = copy_parts(s.parts) }
  end
  return out
end

local function section(st, name, length, parts)
  local s = { id = st.cur.next_id, name = name, length = length or 0, parts = parts or {} }
  st.cur.next_id = st.cur.next_id + 1
  return s
end

-- A song's record: its id, which names its files, its draft and its saved copy, its next section
-- id, and what the face has to write for it: dirty its draft, write_saved both files. unsaved is
-- whether the draft differed from the saved copy when the song was last left, for a song not
-- loaded, as the lists show it (R.lists): the song loaded's is worked out (R.unsaved).
local function record(id, song, saved)
  return { id = id, song = song, saved = saved, next_id = 1, dirty = false, write_saved = false,
           unsaved = false }
end

function R.new()
  local st = { first = 1, bars = 0, running = false, loaded = false, next_song = 2, set = 1,
               entry = 1, index_dirty = false, removed = {}, undo = {}, redo = {} }
  local rec = record(1, nil, nil)
  st.songs, st.cur, st.sel_song = { rec }, rec, rec
  local s = section(st, R.FIRST, 0, {})
  rec.song = { name = R.SONG, parts = {}, sections = { s } }
  st.playing, st.selected = s, s
  st.sets = { { name = R.SET, entries = { { song = rec } } } }
  return st
end

-- Where a section is in the song, 1 the first.
function R.index(st, s)
  for i, x in ipairs(st.cur.song.sections) do
    if x == s then return i end
  end
  return nil
end

-- The six buttons' window, moved as little as it can be: the playing section always in it,
-- and a queued one too where both fit.
local function follow(st)
  local n, w = #st.cur.song.sections, R.BUTTONS
  local function show(first, i)
    if i < first then return i end
    if i > first + w - 1 then return i - w + 1 end
    return first
  end
  local p = R.index(st, st.playing)
  local first = show(st.first, p)
  local q = st.queued and R.index(st, st.queued)
  if q then
    local f = show(first, q)
    if p >= f and p <= f + w - 1 then first = f end
  end
  st.first = clip(first, 1, math.max(1, n - w + 1))
end

-- A section starting: it plays, nothing is queued, its bars count from 0, and every part it
-- holds goes back out, so each part plays what the section saved. Its patches go first, then the
-- presets their sounds came from, then their sounds, since what follows plays on them (Brendan,
-- 2026-11-25: a section holds its own patches, a behavior on an instrument a row, where the song held
-- one set for all its sections); each of the three always, so a section that holds none says so, and
-- is given some. The rest follow in the keys'
-- order. A part puts straight back what it restores (ref/component/state.md), and that put lands here,
-- in the section now playing.
-- A part in R.ON_THE_ONE, while the transport runs, waits for the next step 1 (R.one), so it lands
-- on the beat and the old section's last step plays out at its own tempo (Brendan, 2026-11-05), on
-- its own patches.
R.ON_THE_ONE = { tempo = true, tweaks = true, patches = true, presets = true, sounds = true }
for e = 1, H.ENGINES do R.ON_THE_ONE[H.engine_part(e)] = true end
R.FIRST_PARTS = { "patches", "presets", "sounds" }
-- Of those, the parts whose owner reads its line ahead: at the bar they go as stage <key> <atoms>, with the
-- bar's restores, and step 1 sends only commit <key>, which starts what was read. An engine's melody line is
-- some 360 atoms, and read on the downbeat the eight were a third of it (Brendan, 2026-12-04: a glitch there).
R.STAGED = {}
for e = 1, H.ENGINES do R.STAGED[H.engine_part(e)] = true end

-- Whether each patch's knobs reset as a section starts, a row's place in its patches: 0 resets them to the sound
-- the section saved for it, 1 keeps them as they are (Brendan, 2026-11-28: "per voice, per section", where a
-- section held one for all its patches from 2026-11-06). A section that holds none resets every patch, and one
-- saved with one for all has it for each.
function R.keeps(s)
  local t = s.parts.tweaks or {}
  local k = {}
  for r = 1, R.ROWS do k[r] = num(t[#t == 1 and 1 or r]) == 1 and 1 or 0 end
  return k
end

local function begin(st, s)
  st.playing, st.queued, st.bars = s, nil, 0
  follow(st)
  local out, held = {}, {}
  local function send(k, atoms)
    if not (st.running and R.ON_THE_ONE[k]) then
      out[#out + 1] = { "state", "restore", keyed(k, atoms) }
    elseif R.STAGED[k] then
      out[#out + 1] = { "state", "stage", keyed(k, atoms) }
      held[#held + 1] = { "state", "commit", { k } }
    else
      held[#held + 1] = { "state", "restore", keyed(k, atoms) }
    end
  end
  local first = {}
  for _, k in ipairs(R.FIRST_PARTS) do
    first[k] = true
    send(k, s.parts[k])
  end
  -- A section with no controls in play says so, or the last section's would stay.
  if not s.parts.perform then send("perform") end
  -- And whether each patch's knobs reset as it starts, or are kept (R.keeps), always.
  send("tweaks", R.keeps(s))
  first.tweaks = true
  local keys = {}
  for k in pairs(s.parts) do
    if not first[k] then keys[#keys + 1] = k end
  end
  table.sort(keys)
  for _, k in ipairs(keys) do send(k, s.parts[k]) end
  st.on_one = held
  return out
end

-- What the song holds for all its sections, as begin sends a section's, and before it, so a section
-- starts on its song's saved patches, song-patches: each of these always, so a song that has none says so.
-- Each of the four samplers' sound is its own (H.sampler_part: sampler, sampler-2, sampler-3, sampler-4).
R.SONG_PARTS = { "song-patches" }
for e = 1, H.SAMPLERS do R.SONG_PARTS[#R.SONG_PARTS + 1] = H.sampler_part(e) end
local function song_parts(st, after)
  local parts = st.cur.song.parts or {}
  local out, known = {}, {}
  for _, k in ipairs(R.SONG_PARTS) do
    known[k] = true
    out[#out + 1] = { "state", "restore", keyed(k, parts[k]) }
  end
  local keys = {}
  for k in pairs(parts) do
    if not known[k] then keys[#keys + 1] = k end
  end
  table.sort(keys)
  for _, k in ipairs(keys) do
    out[#out + 1] = { "state", "restore", keyed(k, parts[k]) }
  end
  for _, e in ipairs(after) do out[#out + 1] = e end
  return out
end

-- The next step 1 after a bar, from c_steps: what begin held for it.
function R.one(st)
  local out = st.on_one or {}
  st.on_one = nil
  return out
end

-- A report on err, C-12: one symbol of 21 characters or fewer.
local function report(level, text) return H.report("u_song", level, text) end
function R.fail(text) return report("fail", text) end

-- ------------------------------------------------------------------ the draft and the saved song

-- True when the draft differs from the saved song: its name, its sections' order, a section's
-- name, length or parts. Nothing is unsaved before the files are read.
function R.unsaved(st)
  if not st.loaded or not st.cur.saved then return false end
  return R.differs(st.cur.song, st.cur.saved)
end

-- True when a section differs from its saved copy: its name, length or parts.
local function section_differs(s, t)
  if s.name ~= t.name or s.length ~= t.length then return true end
  for k, v in pairs(s.parts) do
    local w = t.parts[k]
    if not w or not same_atoms(v, w) then return true end
    -- Equal, so they share one table from here on, and the next look is a glance. The draft and
    -- the save come from two files, so nothing shared at load, and this ran on every message,
    -- every number of every section (2026-11-05). Atoms are never changed in place.
    s.parts[k] = w
  end
  for k in pairs(t.parts) do
    if not s.parts[k] then return true end
  end
  return false
end

-- True when a draft differs from its saved copy, as R.unsaved has it.
function R.differs(a, b)
  if not b then return false end
  if a.name ~= b.name or #a.sections ~= #b.sections then return true end
  local ap, bp = a.parts or {}, b.parts or {}
  for k, v in pairs(ap) do
    if not bp[k] or not same_atoms(v, bp[k]) then return true end
  end
  for k in pairs(bp) do
    if not ap[k] then return true end
  end
  for i, s in ipairs(a.sections) do
    local t = b.sections[i]
    if s.id ~= t.id or section_differs(s, t) then return true end
  end
  return false
end

-- True when a section of the song loaded differs from what's saved of it, the saved section of its
-- id, or has never been saved: the phone shows it in italics (Brendan, 2026-11-28). Moving one changes
-- the song, not the section.
function R.section_unsaved(st, s)
  if not st.loaded or not st.cur.saved then return false end
  for _, t in ipairs(st.cur.saved.sections) do
    if t.id == s.id then return section_differs(s, t) end
  end
  return true
end

-- A part's put to the song itself, `put song <key> <atoms...>`: what every section shares.
function R.put_song(st, atoms)
  local key = atoms[1]
  if type(key) ~= "string" then return { R.fail("bad-put") } end
  local a = {}
  for i = 2, #atoms do a[#a + 1] = atoms[i] end
  st.cur.song.parts = st.cur.song.parts or {}
  local cur = st.cur.song.parts[key]
  if cur and same_atoms(cur, a) then return {} end
  st.cur.song.parts[key] = a
  st.cur.dirty = true
  return {}
end

-- `put seed <key> <atoms...>`: what a song that holds none starts as, a song's from before there were
-- any. It is no change to the song, so it goes into what's saved too, and shows as nothing unsaved.
function R.seed_song(st, atoms)
  local key = atoms[1]
  if type(key) ~= "string" then return { R.fail("bad-put") } end
  local a = {}
  for i = 2, #atoms do a[#a + 1] = atoms[i] end
  st.cur.song.parts = st.cur.song.parts or {}
  st.cur.song.parts[key] = a
  if st.cur.saved then
    st.cur.saved.parts = st.cur.saved.parts or {}
    st.cur.saved.parts[key] = { table.unpack(a) }
    st.cur.write_saved = true
  end
  st.cur.dirty = true
  return {}
end

-- `put seed-section <key> <atoms...>`: what a section that holds none starts as (its patches), into
-- the section playing and what's saved of it together, so it shows as nothing unsaved, as put seed
-- does for the song.
function R.seed_section(st, atoms)
  local key = atoms[1]
  if type(key) ~= "string" then return { R.fail("bad-put") } end
  local a = {}
  for i = 2, #atoms do a[#a + 1] = atoms[i] end
  local s = st.playing
  s.parts[key] = a
  for _, t in ipairs(st.cur.saved and st.cur.saved.sections or {}) do
    if t.id == s.id and not t.parts[key] then
      t.parts[key] = a
      st.cur.write_saved = true
    end
  end
  st.cur.dirty = true
  return {}
end

-- A part's put, `put <key> <atoms...>`: into the playing section. The same atoms again change
-- nothing, so a part putting back what it restored leaves the song as it was.
function R.put(st, atoms)
  local key = atoms[1]
  if type(key) ~= "string" then return { R.fail("bad-put") } end
  -- Each atom as the store keeps it: a number read back from how it would be written, so a value
  -- that came from Pd, a 32-bit float, compares equal to the same value read from a file. A
  -- whole number is written as itself, so it is kept as it came, without the round trip through
  -- text: nearly every number in a drum pattern is whole, and formatting all 581 on every put
  -- took about 5 ms on the Organelle, longer than its 6 ms audio buffer allows beside the rest,
  -- so a drag on the phone crackled (2026-11-05). Written out, not a function per atom: the
  -- calls cost 40% more there.
  local a, k = {}, 0
  for i = 2, #atoms do
    local x = atoms[i]
    if type(x) ~= "number" then
      x = tostring(x)
    elseif x % 1 ~= 0 or x >= 1e15 or x <= -1e15 then
      x = tonumber(string.format("%g", x))
    end
    if x ~= nil then
      k = k + 1
      a[k] = x
    end
  end
  local cur = st.playing.parts[key]
  if cur and same_atoms(cur, a) then return {} end
  st.playing.parts[key] = a
  st.cur.dirty = true
  return {}
end

-- Save, the phone's sections menu's: the draft becomes the saved song, written at once, both files, and
-- saved on the state bus, so a part that snaps back to what was last saved, as each sampler does as a section
-- starts, snaps back to this (Brendan, 2026-12-04: the Songs save keeps everything as it is right now). The
-- face's sync has put what each part held back first. Nothing to save, nothing happens.
function R.save(st)
  if not R.unsaved(st) then return {} end
  st.cur.saved = copy_song(st.cur.song)
  st.cur.write_saved, st.cur.dirty = true, true
  return { report("info", "saved"), { "state", "saved", {} } }
end

-- Revert, the lowest row's rightmost (CC 8): every section back to the last save, at once. The
-- section playing plays on as it was saved, or the one now in its place if it was new; the one
-- selected on the phone stays selected the same way.
function R.revert(st)
  if not R.unsaved(st) then return {} end
  local pi, si = R.index(st, st.playing), R.index(st, st.selected)
  local p, s = st.playing.id, st.selected.id
  st.cur.song = copy_song(st.cur.saved)
  local function find(id, i)
    for _, x in ipairs(st.cur.song.sections) do
      if x.id == id then return x end
    end
    return st.cur.song.sections[math.min(i, #st.cur.song.sections)]
  end
  st.selected = find(s, si)
  st.cur.dirty = true
  local out = song_parts(st, begin(st, find(p, pi)))
  table.insert(out, 1, report("info", "reverted"))
  return out
end

-- A part asked to go back to what the section playing holds as saved (Brendan, 2026-11-05: pad-38,
-- for the tempo): the saved song's copy of it, or for a section never saved, or a part its save did
-- not hold, the draft's. It goes back out as a section starting sends it, restore <key> <atoms...>,
-- to whichever part it is: the store still knows nothing of what a key means, and the part puts
-- back what it restores, as ever, so what comes back is in the draft like any change.
function R.recall(st, key)
  local a
  for _, s in ipairs(st.cur.saved and st.cur.saved.sections or {}) do
    if s.id == st.playing.id then a = s.parts[key] end
  end
  a = a or st.playing.parts[key]
  if not a then return {} end
  return { { "state", "restore", keyed(key, a) } }
end

-- ------------------------------------------------------------------ the files
-- One file per song, a line a record, as Pd's [text] writes with -c and as plain text anyone can
-- read or edit:
--   song <name>
--   section <id> <length> <name>
--   <key> <atoms...>                  every part of the section above it, one line each
-- A name runs to the end of its line. The draft, written as it changes, and the saved song are
-- two files of the same shape.

-- A part's line, kept against its atoms: a part is never changed in place, so a line already
-- built for these atoms is still the line.
local lines = setmetatable({}, { __mode = "k" })
local function part_line(key, a)
  local cached = lines[a]
  if cached and cached[1] == key then return cached[2] end
  local words = { key }
  for _, x in ipairs(a) do words[#words + 1] = R.fmt(x) end
  local line = table.concat(words, " ")
  lines[a] = { key, line }
  return line
end

function R.text(song)
  local out = { "song " .. song.name }
  local shared = {}
  for k in pairs(song.parts or {}) do shared[#shared + 1] = k end
  table.sort(shared)
  for _, k in ipairs(shared) do out[#out + 1] = part_line(k, song.parts[k]) end
  for _, s in ipairs(song.sections) do
    out[#out + 1] = string.format("section %d %d %s", s.id, s.length, s.name)
    local keys = {}
    for k in pairs(s.parts) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do out[#out + 1] = part_line(k, s.parts[k]) end
  end
  return table.concat(out, "\n") .. "\n"
end

-- Parts nothing puts any more, left in song files saved before they went, dropped as one loads, so
-- nothing restores them and the song reads as saved: programs, c_synth's, whose program a row's
-- sound has held since 2026-11-06 (Brendan, 2026-11-28).
R.RETIRED = { programs = true }

-- Parts saved under an old name, read under the new one, the song's and a section's: a row's patches were
-- voices until 2026-11-29, when the song's saved patches, patches until then, became song-patches to make
-- room (a song-level voices line is from before a section held its own, and to_sections moves it); and each
-- sampler's sound was kit to kit-4 until Brendan's words (2026-12-05). A part under its new name beats one
-- under its old.
R.RENAMED = { song = { patches = "song-patches", voices = "patches", kit = "sampler", ["kit-2"] = "sampler-2",
                       ["kit-3"] = "sampler-3", ["kit-4"] = "sampler-4" },
              section = { voices = "patches" } }
local function keep(parts, renamed, k, a)
  local new = renamed[k]
  if not new then
    parts[k] = a
  elseif not parts[new] then
    parts[new] = a
  end
end

-- A file's text as a song, or nil when there is none in it: no song line, or no section. A
-- section with no id, or one another section has, takes a new one; a length off 0 to 64 is
-- clipped; a name with nothing in it is the first section's; a retired part is left out; a renamed
-- part is read under its new name (R.RENAMED).
function R.parse(text)
  if type(text) ~= "string" then return nil end
  local song, cur = nil, nil
  for line in text:gmatch("[^\r\n]+") do
    local words = {}
    for w in line:gmatch("%S+") do words[#words + 1] = w end
    local k = words[1]
    if k == "song" then
      song = { name = R.clean({ table.unpack(words, 2) }) or R.SONG, parts = {}, sections = {} }
      cur = nil
    elseif k == "section" and song then
      cur = { id = tonumber(words[2]), length = math.floor(clip(tonumber(words[3]) or 0, 0,
              R.MAX_LENGTH)), name = R.clean({ table.unpack(words, 4) }) or R.FIRST, parts = {} }
      song.sections[#song.sections + 1] = cur
    elseif k and R.RETIRED[k] then
      -- left out
    elseif k and cur then
      local a = {}
      for i = 2, #words do a[#a + 1] = tonumber(words[i]) or words[i] end
      keep(cur.parts, R.RENAMED.section, k, a)
    elseif k and song then
      local a = {}
      for i = 2, #words do a[#a + 1] = tonumber(words[i]) or words[i] end
      keep(song.parts, R.RENAMED.song, k, a)
    end
  end
  if not song or #song.sections == 0 then return nil end
  return song
end

-- Every section an id of its own, whole, and next_id past them all, in the draft and the saved
-- song together: a section in both is the same section.
local function number(songs)
  local seen, top = {}, 0
  for _, song in ipairs(songs) do
    local mine = {}
    for _, s in ipairs(song.sections) do
      local id = s.id
      if type(id) ~= "number" or id < 1 or id ~= math.floor(id) or mine[id] then
        s.id = nil
      else
        mine[id], seen[id] = true, true
        if id > top then top = id end
      end
    end
  end
  local next_id = top + 1
  for _, song in ipairs(songs) do
    for _, s in ipairs(song.sections) do
      if not s.id then s.id = next_id; next_id = next_id + 1 end
    end
  end
  return next_id
end

-- Where the draft and the saved song hold equal parts, one table: comparing them is then a
-- glance (R.unsaved), until a put replaces one.
local function share(song, saved)
  local by = {}
  for _, s in ipairs(saved.sections) do by[s.id] = s end
  for _, s in ipairs(song.sections) do
    local t = by[s.id]
    if t then
      for k, v in pairs(s.parts) do
        local w = t.parts[k]
        if w and same_atoms(v, w) then s.parts[k] = w end
      end
    end
  end
end

-- A song saved while it held one set of patches, and their sounds, for all its sections: each
-- section that has none takes the song's, and the song lets go of them. True if it held any.
local function to_sections(song)
  local moved = false
  for _, k in ipairs(R.FIRST_PARTS) do
    local a = song.parts[k]
    if a then
      for _, s in ipairs(song.sections) do
        if not s.parts[k] then s.parts[k] = a end
      end
      song.parts[k] = nil
      moved = true
    end
  end
  return moved
end

-- One song's two files as a record: the draft and the saved song, either missing made from the
-- other, its sections numbered across both, and their equal parts one table. nil when neither
-- holds a song. A draft missing is to be written, and with the saved song missing both are, as
-- both are for a song whose patches went to its sections.
local function read_song(id, draft_text, saved_text)
  local draft, saved = R.parse(draft_text), R.parse(saved_text)
  if not draft and not saved then return nil end
  local read = {}
  if draft then read[#read + 1] = draft end
  if saved then read[#read + 1] = saved end
  local moved = false
  for _, song in ipairs(read) do moved = to_sections(song) or moved end
  local rec = record(id, nil, nil)
  rec.next_id = number(read)
  rec.song = draft or copy_song(saved)
  rec.saved = saved or copy_song(rec.song)
  share(rec.song, rec.saved)
  rec.dirty = draft == nil or moved
  rec.write_saved = saved == nil or moved
  rec.unsaved = R.differs(rec.song, rec.saved)
  return rec
end

-- The songs' list and the setlists, cut-it-songs.txt: a line a record, as plain text anyone can
-- read or edit.
--   next <id>                 the id the next new song takes
--   current <id>              the song loaded, which loads again at the next load
--   chosen <n>                the setlist chosen, the one the keys play, 1 the first
--   song <id>                 a song, in the songs' order: its files are named for its id
--   set <name>                a setlist, its name to the end of the line, then its entries:
--   entry <song id> [on]      a song of it, in order; on when it goes on to the next by itself (goes_on)
function R.index_text(st)
  local out = { "next " .. st.next_song, "current " .. st.cur.id, "chosen " .. st.set }
  for _, rec in ipairs(st.songs) do out[#out + 1] = "song " .. rec.id end
  for _, set in ipairs(st.sets) do
    out[#out + 1] = "set " .. set.name
    for _, e in ipairs(set.entries) do
      out[#out + 1] = "entry " .. e.song.id .. (e.on and " on" or "")
    end
  end
  return table.concat(out, "\n") .. "\n"
end

-- The index's text as { next, current, chosen, songs = {ids}, sets = {{name, entries}} }, or nil
-- when there is none: no song line. A song named twice is once; an entry's word after its id is on
-- when it goes on to the next by itself, and any other, how it once started, is left; a set with no
-- name is set 1.
function R.parse_index(text)
  if type(text) ~= "string" then return nil end
  local ix = { songs = {}, sets = {} }
  local seen = {}
  for line in text:gmatch("[^\r\n]+") do
    local words = {}
    for w in line:gmatch("%S+") do words[#words + 1] = w end
    local k, n = words[1], tonumber(words[2])
    if k == "next" or k == "current" or k == "chosen" then
      ix[k] = n
    elseif k == "song" and n and n >= 1 and n == math.floor(n) and not seen[n] then
      seen[n] = true
      ix.songs[#ix.songs + 1] = n
    elseif k == "set" then
      local name = R.clean({ table.unpack(words, 2) }) or R.SET
      ix.sets[#ix.sets + 1] = { name = name, entries = {} }
    elseif k == "entry" and n and #ix.sets > 0 then
      local es = ix.sets[#ix.sets].entries
      es[#es + 1] = { id = n, on = words[3] == "on" or nil }
    end
  end
  if #ix.songs == 0 then return nil end
  return ix
end

-- Where a song's files are: song 1's keep the names the one song had before there were several,
-- so a state directory from then is song 1's as it stands; each other's are named for its id.
-- -> the saved song's file, the draft's.
function R.files(id)
  if id == 1 then return "cut-it-song.txt", "cut-it-song-draft.txt" end
  return "cut-it-song-" .. id .. ".txt", "cut-it-song-" .. id .. "-draft.txt"
end
R.INDEX = "cut-it-songs.txt"

-- The entry of the setlist chosen the song loaded is at: the one a key, the arrow or a tap loaded it from,
-- else the first that names it, so a song in a setlist twice goes on from where it was; nil for a song
-- not in it.
local function loaded_entry(st)
  local es = st.sets[st.set].entries
  local at = st.at_entry
  if at and es[at] and es[at].song == st.cur then return at end
  for i, e in ipairs(es) do
    if e.song == st.cur then return i end
  end
  return nil
end

-- One kind of selection (Brendan, 2026-11-29: "There should be only one kind of selection here"): the song
-- selected is the song loaded, and the entry selected the one it's at, 0 for none. Every command on the
-- songs page, and every load, ends here.
local function select_loaded(st)
  st.sel_song = st.cur
  st.entry = loaded_entry(st) or 0
end

-- A song left keeps what the lists show of it: whether its draft differs from its saved copy. Its
-- draft, its saved copy and its files still to write stay on its record, where they always are.
local function leave(st)
  st.cur.unsaved = R.differs(st.cur.song, st.cur.saved)
end

-- The files, read at load (~3.5 s, after u_state's restore): the index, and each song's draft and
-- saved song, song 1's as draft_text and saved_text and the rest in files, { [id] = {draft,
-- saved} }. With no index, the one song before there were several: song 1, from its two files,
-- either missing made from the other, and with neither the one section the parts have put into
-- since load, saved as it is, so a fresh load has one section and nothing to save; and one
-- setlist, song 1 its opener. A song the index names with neither file is gone. Then the song
-- loaded last starts at section 1, and the files missing are written.
function R.load(st, draft_text, saved_text, index_text, files)
  -- What every part put before any song loaded is what it starts as: a blank song's one section, and
  -- the store still knows nothing of what any of it means.
  st.blank = st.blank or { parts = copy_parts(st.cur.song.parts or {}),
                           section = copy_parts(st.cur.song.sections[1].parts) }
  local ix = R.parse_index(index_text)
  files = files or {}
  local recs, by = {}, {}
  if ix then
    for _, id in ipairs(ix.songs) do
      local f = id == 1 and { draft_text, saved_text } or files[id] or {}
      local rec = read_song(id, f[1], f[2])
      if rec then
        recs[#recs + 1], by[id] = rec, rec
      end
    end
  end
  if #recs == 0 then
    local rec = read_song(1, draft_text, saved_text)
    if not rec then
      rec = record(1, st.cur.song, copy_song(st.cur.song))
      rec.next_id = number({ st.cur.song })
      rec.dirty, rec.write_saved = false, true
    end
    recs, by = { rec }, { [1] = rec }
    ix = nil
  end
  st.songs = recs
  local top = 0
  for _, rec in ipairs(recs) do top = math.max(top, rec.id) end
  st.next_song = math.max(ix and ix.next or 0, top + 1)
  st.sets = {}
  for _, set in ipairs(ix and ix.sets or {}) do
    local es = {}
    for _, e in ipairs(set.entries) do
      if by[e.id] and #es < R.KEYS then es[#es + 1] = { song = by[e.id], on = e.on } end
    end
    st.sets[#st.sets + 1] = { name = set.name, entries = es }
  end
  if #st.sets == 0 then
    st.sets[1] = { name = R.SET, entries = { { song = recs[1] } } }
  end
  st.set = math.floor(clip(ix and ix.chosen or 1, 1, #st.sets))
  st.entry = #st.sets[st.set].entries > 0 and 1 or 0
  st.index_dirty = ix == nil or #recs < #ix.songs
  st.removed = {}
  local cur = ix and by[ix.current] or recs[1]
  st.cur, st.sel_song = cur, cur
  st.pending = nil
  st.loaded = true
  st.undo, st.redo, st.mark = {}, {}, nil
  st.selected, st.first = st.cur.song.sections[1], 1
  select_loaded(st)
  return song_parts(st, begin(st, st.cur.song.sections[1]))
end

-- ------------------------------------------------------------------ playing the song

-- Go to a section: at once while the transport is stopped, else queued for the next bar. While
-- stopped, the section playing again is nothing to do.
function R.go(st, s)
  if not st.running then
    if s == st.playing then return {} end
    return begin(st, s)
  end
  st.queued = s
  follow(st)
  return {}
end

-- The entry of the setlist chosen after the song loaded, or nil on its last, or for a song not in it.
local function next_entry(st)
  local at = loaded_entry(st)
  if not at or not st.sets[st.set].entries[at + 1] then return nil end
  return at + 1
end

-- A top-row button, 1 to 8: back and forward one section from the one queued, or the one playing;
-- or the section a button shows. A button with no section does nothing. Forward from the last
-- section is the next song of the setlist (Brendan, 2026-11-06), and back takes back a song queued.
function R.press(st, n)
  local b = math.floor(num(n))
  local count = #st.cur.song.sections
  local at = R.index(st, st.queued or st.playing)
  local target
  if b == 1 then
    if st.pending then
      st.pending = nil
      return {}
    end
    target = at - 1
  elseif b == 2 then
    target = at + 1
    if target > count then
      local k = next_entry(st)
      if not k or st.pending then return {} end
      st.at_entry = k
      return R.ask(st, st.sets[st.set].entries[k].song)
    end
  elseif b >= 3 and b <= 2 + R.BUTTONS then
    target = st.first + b - 3
  else
    return { R.fail("bad-button") }
  end
  if target < 1 or target > count then return {} end
  return R.go(st, st.cur.song.sections[target])
end

-- The end of a bar, from c_steps. A bar is the pattern's loop (Brendan, 2026-11-05): the global
-- last step has just played, and the global loop comes round to its step 1 next, so the whole
-- pattern has played. A song queued for the next bar loads, its section 1 starting; else a queued
-- section starts; else a section with a length that has played its bars hands over to the next. The last
-- section with a length hands over to the setlist's next song where its entry goes on (goes_on); else it
-- has no next, and plays on as a loop, until another is queued.
-- Whether this bar starts another section or song. c_melody puts its drifting loops only when asked,
-- so the face asks before one does.
-- The entry after the song loaded's, when the song goes on to it by itself (Brendan, 2026-12-04: each
-- setlist entry goes on or waits): its entry is on, and there is one after it. A song not in the setlist
-- chosen waits, and so does a last section that loops, which has no last bar.
local function goes_on(st)
  local at = loaded_entry(st)
  local es = st.sets[st.set].entries
  if not at or not es[at].on or not es[at + 1] then return nil end
  return at + 1
end

function R.moves_at_bar(st)
  if st.pending or st.queued then return true end
  local len = st.playing.length
  if len == 0 or st.bars + 1 < len then return false end
  return st.cur.song.sections[R.index(st, st.playing) + 1] ~= nil or goes_on(st) ~= nil
end

function R.bar(st)
  st.bars = st.bars + 1
  if st.pending then return R.load_now(st, st.pending.rec) end
  if st.queued then return begin(st, st.queued) end
  local len = st.playing.length
  if len > 0 and st.bars >= len then
    local nxt = st.cur.song.sections[R.index(st, st.playing) + 1]
    if nxt then return begin(st, nxt) end
    local k = goes_on(st)
    if k then
      st.at_entry = k
      return R.load_now(st, st.sets[st.set].entries[k].song)
    end
  end
  return {}
end

-- PLAY: the section playing counts its bars from the pattern's step 1.
function R.start(st)
  st.running, st.bars = true, 0
  return R.one(st)
end

-- STOP and panic: no next bar is coming, so a song queued loads now, and else a section queued
-- starts now.
function R.stop(st)
  st.running = false
  if st.pending then return R.load_now(st, st.pending.rec) end
  if st.queued then return begin(st, st.queued) end
  return R.one(st)
end

-- The top row's eight lamps: the arrows, lit when there is a section that way from the one
-- queued, or the one playing; forward, past the last section, blue for the setlist's next song, and
-- blinking whenever a song is queued, which back takes back; then the six buttons' sections.
function R.top(st)
  local n = #st.cur.song.sections
  local p = R.index(st, st.playing)
  local q = st.queued and R.index(st, st.queued)
  local at = q or p
  local forward = R.DARK
  if st.pending then
    forward = R.NEXT_QUEUED
  elseif at < n then
    forward = R.ARROW
  elseif next_entry(st) then
    forward = R.NEXT_SONG
  end
  local out = { (at > 1 or st.pending) and R.ARROW or R.DARK, forward }
  for k = 1, R.BUTTONS do
    local i = st.first + k - 1
    local v = R.DARK
    if i == q then
      v = R.QUEUED
    elseif i == p then
      v = R.PLAYING
    elseif i <= n then
      v = R.SECTION
    end
    out[#out + 1] = v
  end
  return out
end

-- ------------------------------------------------------------------ the sections, from the phone

-- A row selected for editing, and no more.
function R.select(st, n)
  local s = st.cur.song.sections[math.floor(num(n))]
  if not s then return {} end
  st.selected = s
  return {}
end

-- A row tapped on the phone (Brendan, 2026-12-04: a tap cues it too): selected, and asked for as a
-- top-row button asks, at once while stopped and at the bar while playing, in place of a song or a
-- section queued. The section playing, tapped, takes back whatever is queued, and doesn't start again.
function R.cue(st, n)
  local s = st.cur.song.sections[math.floor(num(n))]
  if not s then return {} end
  st.selected = s
  st.pending = nil
  if s == st.playing then
    st.queued = nil
    follow(st)
    return {}
  end
  return R.go(st, s)
end

-- The phone's section arrows, step <-1 or 1>: a section back or on from the one queued, or else the one
-- playing, as the top row's arrows step, in place of a song queued; at the song's first or last, nothing.
-- The song's arrows are the song's.
function R.step(st, d)
  local at = R.index(st, st.queued or st.playing)
  local s = st.cur.song.sections[at + (num(d) < 0 and -1 or 1)]
  if not s then return {} end
  st.pending = nil
  return R.go(st, s)
end

-- The phone's + (Brendan, 2026-11-28): blank, copy, and copy with changes, which is save as new.

-- copy: the selected section as it's saved, its length and parts, after it, named after it, and
-- selected; one never saved as it stands.
function R.add(st)
  local src = st.selected
  local i = R.index(st, src)
  local length, parts = src.length, src.parts
  for _, t in ipairs(st.cur.saved and st.cur.saved.sections or {}) do
    if t.id == src.id then length, parts = t.length, t.parts end
  end
  local s = section(st, R.copy_name(st.cur.song, src.name), length, copy_parts(parts))
  table.insert(st.cur.song.sections, i + 1, s)
  st.selected = s
  follow(st)
  st.cur.dirty = true
  return {}
end

-- blank: a section of every part as it starts and no patches, as a new song's, after the selected
-- one, named "section 1", or the first number on from it the song doesn't have, and selected.
function R.blank(st)
  local b = st.blank or { parts = {}, section = {} }
  local parts = copy_parts(b.section)
  parts.patches = R.NO_PATCHES
  local names, has = {}, false
  for k, s in ipairs(st.cur.song.sections) do
    names[k] = s.name
    has = has or s.name == R.FIRST
  end
  local s = section(st, has and R.next_name(names, R.FIRST) or R.FIRST, 0, parts)
  table.insert(st.cur.song.sections, R.index(st, st.selected) + 1, s)
  st.selected = s
  follow(st)
  st.cur.dirty = true
  return {}
end

-- copy with changes, the + menu's (Brendan, 2026-11-06 as save as new; the selected section since
-- 2026-11-28, as the menu's other adds): the selected section, as it stands now, becomes a new section
-- after it, which goes back to what it holds as saved, so playing around leaves it as it was. The new one
-- is selected; if the one copied was playing, the new one takes over, and nothing heard changes. A section
-- never saved has nothing to go back to, and keeps what it has.
function R.save_new(st)
  local src = st.selected
  local i = R.index(st, src)
  local s = section(st, R.copy_name(st.cur.song, src.name), src.length, copy_parts(src.parts))
  table.insert(st.cur.song.sections, i + 1, s)
  for _, t in ipairs(st.cur.saved and st.cur.saved.sections or {}) do
    if t.id == src.id then src.parts = copy_parts(t.parts) end
  end
  if st.playing == src then st.playing = s end
  st.selected = s
  follow(st)
  st.cur.dirty = true
  return {}
end

-- move up and move down: the selected section a place earlier or later, still selected.
local function move(st, d)
  local secs = st.cur.song.sections
  local i = R.index(st, st.selected)
  local j = i + d
  if j < 1 or j > #secs then return {} end
  secs[i], secs[j] = secs[j], secs[i]
  follow(st)
  st.cur.dirty = true
  return {}
end
function R.up(st) return move(st, -1) end
function R.down(st) return move(st, 1) end

-- A place in a list, k, after the row at i is dragged to j: the row itself goes to j, and the rows
-- between close up behind it.
local function shift(k, i, j)
  if k == i then return j end
  if i < j and k > i and k <= j then return k - 1 end
  if i > j and k >= j and k < i then return k + 1 end
  return k
end

-- A row dragged on the phone (Brendan, 2026-11-28): the section at <from> goes to <to>, and is
-- selected; the one playing and the one queued keep playing and queued.
function R.move_section(st, from, to)
  local secs = st.cur.song.sections
  local i, j = math.floor(num(from)), math.floor(num(to))
  if not secs[i] or not secs[j] or i == j then return {} end
  local s = table.remove(secs, i)
  table.insert(secs, j, s)
  st.selected = s
  follow(st)
  st.cur.dirty = true
  return {}
end

-- A section's settings, as the songs page's third column shows and sets them, in the order R.lists sends
-- them (Brendan, 2026-12-04: "It should all always follow which section is selected"): the time signature,
-- the global last step, the swing and the drunkenness, the section's time, which the first engine's part
-- holds at these places (c_steps' R.save: after the 512 velocities and the sixteen tracks' four numbers
-- each), and the tempo, u_tempo's one number. u_song_test.lua checks the places against c_steps' own save.
R.SETTINGS = {
  { "num", "drums", 577 }, { "den", "drums", 578 }, { "last", "drums", 581 },
  { "tempo", "tempo", 1 }, { "swing", "drums", 580 }, { "drunk", "drums", 579 },
}

-- A section's settings as it holds them, in R.SETTINGS' order, -1 for one it holds none of: it plays on
-- at what's in force there.
function R.settings(s)
  local out = {}
  for i, f in ipairs(R.SETTINGS) do
    local a = s.parts[f[2]]
    local v = a and a[f[3]]
    out[i] = v ~= nil and num(v) or -1
  end
  return out
end

-- set <name> <value>, from the phone: a setting of the section selected, set as the section holds it, for
-- when it next starts, while another plays. The section playing's are its owners' to set as they play,
-- which the phone does, and which they put here, so a set of one is nothing. So is a set of one the
-- section holds none of, but its tempo, the whole of its part: a part is its owner's whole state, which
-- the store can't make up. The part is a new table, so an edit's snapshot keeps the old.
function R.setting(st, name, v)
  local s = st.selected
  if type(v) ~= "number" or s == st.playing then return {} end
  for _, f in ipairs(R.SETTINGS) do
    if f[1] == name then
      local a, at, n = s.parts[f[2]], f[3], math.floor(v + 0.5)
      if (not a or a[at] == nil) and at ~= 1 then return {} end
      if a and a[at] ~= nil and num(a[at]) == n then return {} end
      local b = {}
      for i, x in ipairs(a or {}) do b[i] = x end
      b[at] = n
      s.parts[f[2]] = b
      st.cur.dirty = true
      return {}
    end
  end
  return {}
end

-- The selected section's length, as it stands: 0 loops, else bars, up to R.MAX_LENGTH.
function R.length(st, v)
  if type(v) ~= "number" then return {} end
  local n = math.floor(clip(v, 0, R.MAX_LENGTH) + 0.5)
  if n == st.selected.length then return {} end
  st.selected.length = n
  st.cur.dirty = true
  return {}
end

-- delete: the selected section goes, and the one now in its place is selected. A song keeps one
-- section at least. Deleting the section playing starts the one now in its place, at once.
function R.delete(st)
  local secs = st.cur.song.sections
  if #secs == 1 then return { report("warn", "last-section") } end
  local i = R.index(st, st.selected)
  local gone = table.remove(secs, i)
  local k = math.min(i, #secs)
  st.selected = secs[k]
  if st.queued == gone then st.queued = nil end
  st.cur.dirty = true
  if st.playing == gone then return begin(st, secs[k]) end
  follow(st)
  return {}
end

-- A name typed: the selected section renamed. A name with nothing in it, once cleaned,
-- changes nothing.
function R.rename(st, atoms)
  local name = R.clean(atoms)
  if not name or name == st.selected.name then return {} end
  st.selected.name = name
  st.cur.dirty = true
  return {}
end

-- ------------------------------------------------------------------ songs and setlists

local function find(list, x)
  for i, y in ipairs(list) do
    if y == x then return i end
  end
  return nil
end

-- The log's line for a song loaded: its name, a word, in the 21 characters C-12 allows. info
-- draws nothing on the OLED, which is for alerts and warnings (ref/component/error.md).
local function loaded(rec)
  return report("info", "loaded-" .. rec.song.name:gsub(" ", "-"))
end

-- A song loaded now: the one loaded keeps its draft as it stands, unsaved changes and all, and
-- the song taken up starts at its section 1, as a load at power-up does, with its own draft. The
-- song loaded, loaded again, starts again at its section 1.
function R.load_now(st, rec)
  st.pending, st.queued = nil, nil
  if rec ~= st.cur then
    leave(st)
    st.cur = rec
    st.index_dirty = true
    st.selected, st.first = st.cur.song.sections[1], 1
    select_loaded(st)
    local out = song_parts(st, begin(st, st.cur.song.sections[1]))
    table.insert(out, 1, loaded(rec))
    return out
  end
  select_loaded(st)
  return begin(st, st.cur.song.sections[1])
end

-- A song asked for (Brendan, 2026-11-06). Stopped, it loads at once; the song loaded, at its section
-- 1 already, is nothing to do. Playing, it waits for the pattern coming round, as a queued section,
-- the last song playing until then. One song is queued at a time: another asked for takes its place.
function R.ask(st, rec)
  if not st.running then
    st.pending = nil
    if rec == st.cur and st.playing == st.cur.song.sections[1] and not st.queued then return {} end
    return R.load_now(st, rec)
  end
  st.pending = { rec = rec }
  return {}
end

-- An Organelle key, key <n>, 1 the lowest (Brendan, 2026-11-05): the nth song of the setlist
-- chosen. A key past the setlist's end does nothing.
function R.key(st, n)
  local k = math.floor(num(n))
  local e = st.sets[st.set].entries[k]
  if not e then return {} end
  st.at_entry = k
  return R.ask(st, e.song)
end

-- ---- the songs

-- A song's row tapped: asked for, as its key would ask (Brendan, 2026-11-28: a tap that only selected
-- looked like it did nothing): stopped, loaded at once; playing, queued for the bar. It's selected as it
-- loads, as the song selected is the song loaded (select_loaded). The song loaded, tapped, stays at the section
-- it's at, and takes back a song queued (Brendan, 2026-12-04: the phone's song arrows step back to it).
local function tapped(st, rec)
  if rec == st.cur then
    st.pending = nil
    return {}
  end
  return R.ask(st, rec)
end

function R.song_select(st, n)
  local rec = st.songs[math.floor(num(n))]
  if not rec then return {} end
  return tapped(st, rec)
end

-- load: the selected song, which is the song loaded: its section 1 again, at the bar while playing.
function R.song_load(st)
  return R.ask(st, st.sel_song)
end

-- new song: one blank section, every part as it starts and no patches (Brendan, 2026-11-25; a copy of
-- the section playing before, which made the new song's list look like the old one's), after the
-- selected song, named "song 2", the first number from 2 no song has; saved as it is, so there is
-- nothing to save. It joins the setlist chosen, its last entry, while there is room, so it shows on the list
-- the phone has up, and it is asked for as its key would ask: loaded at once, or at the bar while
-- playing (Brendan, 2026-11-25: a new song that was only made, off the setlist and not loaded,
-- looked like a tap that did nothing), and selected as it loads.
function R.song_new(st)
  local blank = st.blank or { parts = {}, section = {} }
  local parts = copy_parts(blank.section)
  parts.patches = R.NO_PATCHES
  local s = { id = 1, name = R.FIRST, length = 0, parts = parts }
  local names = {}
  for i, rec in ipairs(st.songs) do names[i] = rec.song.name end
  local song = { name = R.next_name(names, "song"), parts = copy_parts(blank.parts), sections = { s } }
  local rec = record(st.next_song, song, copy_song(song))
  rec.next_id, rec.write_saved = 2, true
  st.next_song = st.next_song + 1
  local i = find(st.songs, st.sel_song) + 1
  table.insert(st.songs, i, rec)
  st.index_dirty = true
  local set = st.sets[st.set]
  if #set.entries < R.KEYS then
    set.entries[#set.entries + 1] = { song = rec }
    st.at_entry = #set.entries
  end
  return R.ask(st, rec)
end

-- A name typed for a song: the selected song renamed. A song's name is what it
-- is called, not a change to it: the draft and the saved song both take it, at once, so it
-- leaves nothing to save.
function R.song_rename(st, atoms)
  local name = R.clean(atoms)
  local rec = st.sel_song
  if not name or name == rec.song.name then return {} end
  rec.song.name = name
  if rec.saved then rec.saved.name = name end
  rec.write_saved = true
  return {}
end

-- add to set: song <n> of all songs, picked from those not in the setlist (Brendan, 2026-11-28),
-- or with none the selected song, the setlist's last entry. A setlist holds as many songs as there
-- are keys.
function R.song_add(st, n)
  local set = st.sets[st.set]
  local rec = n and st.songs[math.floor(num(n))] or st.sel_song
  if not rec then return {} end
  if #set.entries >= R.KEYS then return { report("warn", "set-full") } end
  set.entries[#set.entries + 1] = { song = rec }
  st.index_dirty = true
  return {}
end

-- delete: the selected song goes, out of every setlist, its files with it, and the one now in
-- its place is selected. There is always a song: the last is warn u_song last-song. Deleting the
-- song loaded loads the one now in its place, at once, as deleting the section playing starts
-- the one in its place.
function R.song_delete(st)
  if #st.songs == 1 then return { report("warn", "last-song") } end
  local i = find(st.songs, st.sel_song)
  local gone = table.remove(st.songs, i)
  for _, set in ipairs(st.sets) do
    for j = #set.entries, 1, -1 do
      if set.entries[j].song == gone then table.remove(set.entries, j) end
    end
  end
  local es = st.sets[st.set].entries
  st.entry = math.min(st.entry, #es)
  if st.entry == 0 and #es > 0 then st.entry = 1 end
  if st.pending and st.pending.rec == gone then st.pending = nil end
  st.removed[#st.removed + 1] = gone.id
  st.index_dirty = true
  local k = math.min(i, #st.songs)
  st.sel_song = st.songs[k]
  if gone == st.cur then return R.load_now(st, st.songs[k]) end
  return {}
end

-- ---- the setlists

-- An entry's row tapped: its song asked for as a song's row is (above), from this entry, so the next
-- arrow goes on from it, and selected with it. The song loaded's other entry, in a setlist twice, is
-- selected at once.
function R.entry_select(st, n)
  local k = math.floor(num(n))
  local e = st.sets[st.set].entries[k]
  if not e then return {} end
  st.at_entry = k
  return tapped(st, e.song)
end

-- move up and move down: the selected entry a place earlier or later, its key with it.
local function move_entry(st, d)
  local es = st.sets[st.set].entries
  local i = st.entry
  local j = i + d
  if not es[i] or j < 1 or j > #es then return {} end
  es[i], es[j] = es[j], es[i]
  st.entry, st.at_entry = j, j
  st.index_dirty = true
  return {}
end

-- An entry's row dragged on the phone: the entry at <from> goes to <to>, its key with it; the entry a
-- song was loaded from stays that entry, so the next arrow goes on from it, and stays selected.
function R.entry_move(st, from, to)
  local es = st.sets[st.set].entries
  local i, j = math.floor(num(from)), math.floor(num(to))
  if not es[i] or not es[j] or i == j then return {} end
  local e = table.remove(es, i)
  table.insert(es, j, e)
  st.entry = j
  if st.at_entry then st.at_entry = shift(st.at_entry, i, j) end
  st.index_dirty = true
  return {}
end

-- remove: the selected entry out of the setlist, and the one now in its place selected.
function R.entry_remove(st)
  local es = st.sets[st.set].entries
  if not es[st.entry] then return {} end
  table.remove(es, st.entry)
  st.entry = math.min(st.entry, #es)
  st.index_dirty = true
  return {}
end

-- on <n> <0 or 1>: entry n of the setlist chosen goes on to the next by itself, 1, or waits for next, 0
-- (Brendan, 2026-12-04; goes_on).
function R.entry_on(st, n, v)
  local e = st.sets[st.set].entries[math.floor(num(n))]
  if not e then return {} end
  local on = num(v) == 1 or nil
  if e.on == on then return {} end
  e.on = on
  st.index_dirty = true
  return {}
end

-- new set: an empty setlist after the one chosen, "set 2" as songs are "song 2", and chosen.
function R.set_new(st)
  local names = {}
  for i, set in ipairs(st.sets) do names[i] = set.name end
  table.insert(st.sets, st.set + 1, { name = R.next_name(names, "set"), entries = {} })
  st.set, st.entry = st.set + 1, 0
  st.index_dirty = true
  return {}
end

-- A name typed for a setlist: the setlist chosen renamed.
function R.set_rename(st, atoms)
  local name = R.clean(atoms)
  local set = st.sets[st.set]
  if not name or name == set.name then return {} end
  set.name = name
  st.index_dirty = true
  return {}
end

-- ---- the lists, /cutit/lists

-- A song's row's words: queued for the next bar, or loaded; and unsaved when
-- its draft differs from its save. - for none. An entry's add goes on, when it does (R.lists).
local function status(st, rec, unsaved_now)
  local w = {}
  local p = st.pending
  if p and p.rec == rec then
    w[1] = "next bar"
  elseif rec == st.cur then
    w[1] = "loaded"
  end
  if (rec == st.cur and unsaved_now) or (rec ~= st.cur and rec.unsaved) then
    w[#w + 1] = "unsaved"
  end
  return #w > 0 and table.concat(w, " · ") or "-"
end

-- The whole lists, for the app, which scrolls: the setlist chosen and how many, their names; the entry
-- selected and how many, each its song's name and words; the song selected and how many, each its name
-- and words; then the song loaded: its name, whether it's unsaved, the section playing, queued (0 for
-- none) and selected, and how many, each its name, its length, 1 while it's unsaved, and each row's 1 to keep
-- its patch's knobs or 0 to reset them (R.keeps); last, how many edits undo and redo have.
function R.lists(st, unsaved_now)
  if unsaved_now == nil then unsaved_now = R.unsaved(st) end
  local a = { st.set, #st.sets }
  for _, set in ipairs(st.sets) do a[#a + 1] = set.name end
  local es = st.sets[st.set].entries
  a[#a + 1] = st.entry
  a[#a + 1] = #es
  for _, e in ipairs(es) do
    a[#a + 1] = e.song.song.name
    local w = status(st, e.song, unsaved_now)
    if e.on then w = w == "-" and "goes on" or w .. " · goes on" end
    a[#a + 1] = w
  end
  a[#a + 1] = find(st.songs, st.sel_song) or 0
  a[#a + 1] = #st.songs
  for _, rec in ipairs(st.songs) do
    a[#a + 1] = rec.song.name
    a[#a + 1] = status(st, rec, unsaved_now)
  end
  local secs = st.cur.song.sections
  a[#a + 1] = st.cur.song.name
  a[#a + 1] = unsaved_now and 1 or 0
  a[#a + 1] = R.index(st, st.playing)
  a[#a + 1] = st.queued and R.index(st, st.queued) or 0
  a[#a + 1] = R.index(st, st.selected)
  a[#a + 1] = #secs
  for _, s in ipairs(secs) do
    a[#a + 1] = s.name
    a[#a + 1] = s.length
    a[#a + 1] = R.section_unsaved(st, s) and 1 or 0
    for _, k in ipairs(R.keeps(s)) do a[#a + 1] = k end
  end
  a[#a + 1] = #(st.undo or {})
  a[#a + 1] = #(st.redo or {})
  for _, v in ipairs(R.settings(st.selected)) do a[#a + 1] = v end
  return a
end

-- tweaks <section> <row> <0 or 1>, from the phone: whether that row's patch keeps its knobs as that section
-- starts (1) or resets them (0), a section and a row by place, 0 for every one.
function R.set_keeps(st, section, row, keep)
  local secs = st.cur.song.sections
  local si, r = math.floor(num(section)), math.floor(num(row))
  if si < 0 or si > #secs or r < 0 or r > R.ROWS then return {} end
  local v = num(keep) == 1 and 1 or 0
  for i, s in ipairs(secs) do
    if si == 0 or si == i then
      local k = R.keeps(s)
      for j = 1, R.ROWS do
        if r == 0 or r == j then k[j] = v end
      end
      s.parts.tweaks = k
    end
  end
  st.cur.dirty = true
  return {}
end

-- rows <from> <to>, from u_patches: a patch of the section playing moved to another row (its R.move), and
-- whether each patch's knobs reset as the section starts moves with it. A section that holds none resets
-- them all, which a move doesn't change.
function R.move_rows(st, from, to)
  local f, t = math.floor(num(from)), math.floor(num(to))
  local s = st.playing
  if f == t or f < 1 or f > R.ROWS or t < 1 or t > R.ROWS or not s.parts.tweaks then return {} end
  s.parts.tweaks = H.moved(R.keeps(s), f, t, R.ROWS)
  st.cur.dirty = true
  return {}
end

-- ------------------------------------------------------------------ undo and redo
-- The songs page's edits, undone and redone from the phone (Brendan, 2026-11-29: the songs page's edits
-- only, not the patterns and sounds): its sections' and songs' adds, copies, deletes, names, order and
-- cycles, the reset knob positions grid, the setlists, discard changes, and the section's settings
-- bars, which the phone marks (R.mark). An edit is kept as what it could change, before and after
-- (snap); undoing it puts back only what the edit itself changed, part by part and atom by atom, so a
-- pattern or a sound changed since stays as it is. The history starts at the load, and holds
-- R.HISTORY edits; a new edit clears what redo had.
R.HISTORY = 50

-- A section as an edit finds it: the section itself, and its name, length and parts as they were.
local function snap_section(s)
  return { s = s, id = s.id, name = s.name, length = s.length, parts = copy_parts(s.parts) }
end

-- What an edit can change: one song's sections and what the song holds for them all, the songs and their
-- names, and the setlists; and what was selected, and loaded.
local function snap(st, rec)
  local secs, songs, names, sets = {}, {}, {}, {}
  for i, s in ipairs(rec.song.sections) do secs[i] = snap_section(s) end
  for i, r in ipairs(st.songs) do
    songs[i] = r
    names[r] = r.song.name
  end
  for i, set in ipairs(st.sets) do
    local es = {}
    for j, e in ipairs(set.entries) do es[j] = { song = e.song, on = e.on } end
    sets[i] = { name = set.name, entries = es }
  end
  return { rec = rec, secs = secs, parts = copy_parts(rec.song.parts or {}), cur = st.cur,
           selected = rec == st.cur and st.selected and st.selected.id or nil, songs = songs,
           names = names, sets = sets, set = st.set, entry = st.entry, sel = st.sel_song }
end

local function same_part(a, b)
  if a == nil or b == nil then return a == b end
  return same_atoms(a, b)
end

local function same_parts(a, b)
  for k, v in pairs(a) do
    if not same_part(v, b[k]) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

local function same_sets(a, b)
  if #a ~= #b then return false end
  for i, set in ipairs(a) do
    local t = b[i]
    if set.name ~= t.name or #set.entries ~= #t.entries then return false end
    for j, e in ipairs(set.entries) do
      if t.entries[j].song ~= e.song or t.entries[j].on ~= e.on then return false end
    end
  end
  return true
end

local function same_songs(a, b)
  if #a.songs ~= #b.songs then return false end
  for i, r in ipairs(a.songs) do
    if b.songs[i] ~= r then return false end
  end
  return true
end

-- Whether an edit changed nothing an undo would put back.
local function same(a, b)
  if #a.secs ~= #b.secs or not same_songs(a, b) or not same_sets(a.sets, b.sets) then return false end
  if a.cur ~= b.cur or a.set ~= b.set or not same_parts(a.parts, b.parts) then return false end
  for i, x in ipairs(a.secs) do
    local y = b.secs[i]
    if x.id ~= y.id or x.name ~= y.name or x.length ~= y.length or not same_parts(x.parts, y.parts) then
      return false
    end
  end
  for r, n in pairs(a.names) do
    if b.names[r] ~= nil and b.names[r] ~= n then return false end
  end
  return true
end

local function has(list, x)
  for _, y in ipairs(list) do
    if y == x then return true end
  end
  return false
end

-- A part put back: what the edit changed of it (want against left, what it was against what the edit
-- made it), over what it is now (cur), atom by atom where the three are as long, so what changed since
-- stays; else whole. -> the atoms, and whether they differ from cur.
local function merged(want, left, cur)
  if same_part(want, left) then return cur, false end
  local v = want
  if want and left and cur and #want == #left and #left == #cur then
    v = {}
    for i = 1, #cur do
      if want[i] ~= left[i] then v[i] = want[i] else v[i] = cur[i] end
    end
  end
  return v, not same_part(v, cur)
end

-- Every part of one table of parts put back, the keys whose atoms changed added to heard.
local function merge_parts(cur, want, left, heard)
  local keys = {}
  for k in pairs(want) do keys[k] = true end
  for k in pairs(left) do keys[k] = true end
  for k in pairs(keys) do
    local v, changed = merged(want[k], left[k], cur[k])
    if changed then
      cur[k] = v
      heard[#heard + 1] = k
    end
  end
end

-- The parts that changed in the section playing, back out to their owners as a section starting sends
-- them, its patches and sounds first. Not tweaks, which a section starting sends as R.keeps, and
-- which the grid changes without saying (R.set_keeps).
local function resend(parts, keys, out)
  local order = {}
  for _, k in ipairs(R.FIRST_PARTS) do
    if has(keys, k) then order[#order + 1] = k end
  end
  local rest = {}
  for _, k in ipairs(keys) do
    if not has(R.FIRST_PARTS, k) and k ~= "tweaks" and parts[k] then rest[#rest + 1] = k end
  end
  table.sort(rest)
  for _, k in ipairs(rest) do order[#order + 1] = k end
  for _, k in ipairs(order) do
    if parts[k] then
      out[#out + 1] = { "state", "restore", keyed(k, parts[k]) }
    end
  end
end

-- The song a snapshot is of, its sections put back from `left`, what an edit left them as, to `want`.
local function restore_sections(st, left, want, out)
  local rec = want.rec
  if not has(st.songs, rec) then return end
  local now, from = {}, {}
  for _, s in ipairs(rec.song.sections) do now[s.id] = s end
  for _, x in ipairs(left.secs) do from[x.id] = x end
  local secs, heard, loaded = {}, {}, rec == st.cur
  for i, x in ipairs(want.secs) do
    local s, f = now[x.id] or x.s, from[x.id]
    if not f then
      -- A section the edit took away, back as it was.
      s.name, s.length, s.parts = x.name, x.length, copy_parts(x.parts)
    else
      if f.name ~= x.name then s.name = x.name end
      if f.length ~= x.length then s.length = x.length end
      merge_parts(s.parts, x.parts, f.parts, loaded and s == st.playing and heard or {})
    end
    secs[i] = s
  end
  local song_heard = {}
  rec.song.parts = rec.song.parts or {}
  merge_parts(rec.song.parts, want.parts, left.parts, loaded and song_heard or {})
  local was = loaded and R.index(st, st.playing)
  rec.song.sections = secs
  rec.dirty = true
  if not loaded then
    rec.unsaved = R.differs(rec.song, rec.saved)
    return
  end
  if st.queued and not has(secs, st.queued) then st.queued = nil end
  local function by_id(id)
    for _, s in ipairs(secs) do
      if s.id == id then return s end
    end
  end
  st.selected = by_id(want.selected) or (has(secs, st.selected) and st.selected)
    or secs[math.min(R.index(st, st.selected) or 1, #secs)]
  resend(rec.song.parts, song_heard, out)
  if not has(secs, st.playing) then
    -- The section playing was the edit's own: the one now in its place starts, as a delete starts it.
    for _, e in ipairs(begin(st, secs[math.min(was or 1, #secs)])) do out[#out + 1] = e end
    return
  end
  resend(st.playing.parts, heard, out)
  follow(st)
end

-- The songs and the setlists put back from `left` to `want`, and the song loaded with them where the
-- edit loaded another.
local function restore_songs(st, left, want, out)
  if not same_songs(left, want) then
    for _, r in ipairs(st.songs) do
      if not has(want.songs, r) then st.removed[#st.removed + 1] = r.id end
    end
    for _, r in ipairs(want.songs) do
      if not has(st.songs, r) then
        -- Its files went with it: written again, and not taken away if that is still to come.
        if r.saved then r.write_saved = true else r.dirty = true end
        for i = #st.removed, 1, -1 do
          if st.removed[i] == r.id then table.remove(st.removed, i) end
        end
      end
    end
    st.songs = { table.unpack(want.songs) }
    st.index_dirty = true
  end
  for _, r in ipairs(want.songs) do
    local name = want.names[r]
    if name and left.names[r] ~= name and r.song.name ~= name then
      r.song.name = name
      if r.saved then
        r.saved.name = name
        r.write_saved = true
      end
    end
  end
  if not same_sets(left.sets, want.sets) then
    st.sets = {}
    for i, set in ipairs(want.sets) do
      local es = {}
      for j, e in ipairs(set.entries) do es[j] = { song = e.song, on = e.on } end
      st.sets[i] = { name = set.name, entries = es }
    end
    st.index_dirty = true
  end
  if want.set ~= left.set then st.set, st.index_dirty = want.set, true end
  st.set = math.floor(clip(st.set, 1, #st.sets))
  local es = st.sets[st.set].entries
  if want.entry ~= left.entry then st.entry = want.entry end
  st.entry = math.min(st.entry, #es)
  if st.entry == 0 and #es > 0 then st.entry = 1 end
  if st.at_entry and not es[st.at_entry] then st.at_entry = nil end
  if want.sel ~= left.sel and has(st.songs, want.sel) then st.sel_song = want.sel end
  if not has(st.songs, st.sel_song) then st.sel_song = st.cur end
  if st.pending and not has(st.songs, st.pending.rec) then st.pending = nil end
  local load
  if not has(st.songs, st.cur) then
    load = has(st.songs, want.cur) and want.cur or st.songs[1]
  elseif left.cur ~= want.cur and st.cur == left.cur and has(st.songs, want.cur) then
    load = want.cur
  end
  if load then
    if not has(st.songs, st.sel_song) or st.sel_song == st.cur then st.sel_song = load end
    for _, e in ipairs(R.load_now(st, load)) do out[#out + 1] = e end
  end
end

local function restore(st, left, want)
  local out = {}
  restore_sections(st, left, want, out)
  restore_songs(st, left, want, out)
  select_loaded(st)
  return out
end

local function push(st, e)
  st.undo[#st.undo + 1] = e
  if #st.undo > R.HISTORY then table.remove(st.undo, 1) end
  st.redo = {}
end

-- The settings bars' edit ends: kept, if it changed anything (R.mark).
function R.mark_end(st)
  local m = st.mark
  st.mark = nil
  if not m or not has(st.songs, m.rec) then return {} end
  m.after = snap(st, m.rec)
  if not same(m.before, m.after) then push(st, m) end
  return {}
end

-- A settings bar starts to move, from the phone: what its owner puts while it moves is one edit, until
-- mark-end, the next edit, or an undo; or, for a section selected that isn't playing, the sets it sends
-- (R.setting). The section playing's values are held by c_steps and u_tempo, so the store keeps the parts
-- they put as they were, and an undo puts back only the atoms the bar changed.
function R.mark(st)
  R.mark_end(st)
  st.mark = { key = "settings", rec = st.cur, before = snap(st, st.cur) }
  return {}
end

-- An edit from the phone's songs page, kept unless it changed nothing. Cycles is dragged: the same
-- section's cycles again, straight after, is the same edit.
local function edit(key, rule)
  return function(st, a)
    R.mark_end(st)
    local rec = st.cur
    local before = snap(st, rec)
    local out = rule(st, a or {})
    select_loaded(st)
    local after = snap(st, rec)
    if same(before, after) then return out end
    local top = st.undo[#st.undo]
    if key == "length" and top and top.key == key and top.rec == rec and top.after.selected == after.selected
       and #st.redo == 0 then
      top.after = after
    else
      push(st, { key = key, rec = rec, before = before, after = after })
    end
    return out
  end
end

-- undo and redo, the arrows under INST on the songs page.
function R.undo(st)
  R.mark_end(st)
  local e = table.remove(st.undo)
  if not e then return {} end
  st.redo[#st.redo + 1] = e
  return restore(st, e.after, e.before)
end

function R.redo(st)
  R.mark_end(st)
  local e = table.remove(st.redo)
  if not e then return {} end
  st.undo[#st.undo + 1] = e
  return restore(st, e.before, e.after)
end

-- kit-move <kit> <a> <b>, from the phone (Brendan, 2026-11-30: pads rearranged on its drum screen, everything
-- follows the sound): pads a and b of the kit change places in every song that plays it, draft and saved, and
-- in the history undo keeps: each sampler line that plays it, each drum line of an engine that plays it, and each
-- control in play on a pad of one of those engines. kits: the kits there are, as the face lists them, for what
-- an engine plays whose song names no kit (H.fallback_kit). A song changed is written whole, its draft and its
-- saved copy as they were but for the pads; the section playing's controls in play are restored, and the face
-- swaps the kit's files, then tells every c_steps and u_sound on kit-move.
local function pad_of(v)
  if type(v) ~= "number" or v ~= math.floor(v) or v < 1 or v > H.PADS then return nil end
  return math.floor(v)
end

-- A section's controls in play, entries of five, <name> <dest> <arg> <row> <value>: a drum pad's, <name>-<pad> on
-- drums, swapped where its row's patch is on an engine that plays the kit, by the section's patches (name,
-- behavior, instrument, engine and color a row; a line from before the engines, the first engine's). The same
-- table when nothing changed.
local function controls_moved(a, i, j, plays, patches)
  local out
  for k = 1, #a - 4, 5 do
    local name, n = tostring(a[k + 2]):match("^(.-)%-(%d+)$")
    n = tonumber(n)
    if a[k + 1] == "drums" and (n == i or n == j) then
      local r = math.floor(num(a[k + 3]))
      local e = patches and #patches == 5 * R.ROWS and math.floor(num(patches[(r - 1) * 5 + 4])) or 1
      if plays[e] then
        out = out or { table.unpack(a) }
        out[k + 2] = name .. "-" .. (n == i and j or i)
      end
    end
  end
  return out or a
end

function R.kit_move(st, a, kits)
  R.mark_end(st)
  local kit, i, j = H.kit_name(a[1]), pad_of(a[2]), pad_of(a[3])
  if not i or not j then return { R.fail("bad-kit-move") } end
  if i == j then return {} end
  local fallback = H.fallback_kit(kits)
  -- Each line moved once, so the draft and the saved song, and the history, still share what they shared.
  local memo = {}
  local function moved(atoms, how)
    local m = memo[atoms]
    if not m then
      m = how(atoms, i, j)
      memo[atoms] = m
    end
    return m
  end
  -- One song's parts and its sections, as a record or the history holds them. -> whether any changed.
  local function move_song(parts, sections)
    local plays, changed = {}, false
    for e = 1, H.SAMPLERS do
      local key = H.sampler_part(e)
      plays[e] = H.kit_played(parts[key], fallback) == kit
      if plays[e] and parts[key] then
        parts[key], changed = moved(parts[key], H.sampler_line_moved), true
      end
    end
    for _, s in ipairs(sections) do
      for e = 1, H.SAMPLERS do
        local key = H.drums_part(e)
        if plays[e] and s.parts[key] then
          s.parts[key], changed = moved(s.parts[key], H.drums_line_moved), true
        end
      end
      local c = s.parts.perform
      if c then
        local m = controls_moved(c, i, j, plays, s.parts.patches)
        if m ~= c then s.parts.perform, changed = m, true end
      end
    end
    return changed
  end
  local playing = st.playing and st.playing.parts.perform
  for _, rec in ipairs(st.songs) do
    local changed = move_song(rec.song.parts or {}, rec.song.sections)
    if rec.saved and move_song(rec.saved.parts or {}, rec.saved.sections) then changed = true end
    if changed and rec.saved then rec.write_saved = true elseif changed then rec.dirty = true end
  end
  for _, list in ipairs({ st.undo, st.redo }) do
    for _, e in ipairs(list) do
      for _, sn in ipairs({ e.before, e.after }) do
        if sn then move_song(sn.parts, sn.secs) end
      end
    end
  end
  local out = {}
  local now = st.playing and st.playing.parts.perform
  if now ~= playing then out[1] = { "state", "restore", { "perform", table.unpack(now) } } end
  out[#out + 1] = { "files", "swap", { kit, i, j } }
  out[#out + 1] = { "kit", "kit-move", { kit, i, j, fallback } }
  return out
end

-- What arrives on the first inlet: u_map's top row, top <1-8>, and the Organelle's keys, key <1-25>.
R.presses = {
  top = function(st, a) return R.press(st, a[1]) end,
  key = function(st, a) return R.key(st, a[1]) end,
}

-- A set with no bar's mark around it: an edit of its own.
local setting_edit = edit("setting", function(st, a) return R.setting(st, a[1], a[2]) end)

-- What arrives on the second: the phone's sections, through u_net.
R.phone_cmds = {
  select = function(st, a) return R.select(st, a[1]) end,
  cue = function(st, a) return R.cue(st, a[1]) end,
  step = function(st, a) return R.step(st, a[1]) end,
  blank = edit("blank", function(st) return R.blank(st) end),
  copy = edit("copy", function(st) return R.add(st) end),
  saveas = edit("saveas", function(st) return R.save_new(st) end),
  up = edit("up", function(st) return R.up(st) end),
  down = edit("down", function(st) return R.down(st) end),
  move = edit("move", function(st, a) return R.move_section(st, a[1], a[2]) end),
  length = edit("length", function(st, a) return R.length(st, a[1]) end),
  delete = edit("delete", function(st) return R.delete(st) end),
  name = edit("name", function(st, a) return R.rename(st, a) end),
  tweaks = edit("tweaks", function(st, a) return R.set_keeps(st, a[1], a[2], a[3]) end),
  set = function(st, a)
    if st.mark then return R.setting(st, a[1], a[2]) end
    return setting_edit(st, a)
  end,
  mark = function(st) return R.mark(st) end,
  ["mark-end"] = function(st) return R.mark_end(st) end,
  undo = function(st) return R.undo(st) end,
  redo = function(st) return R.redo(st) end,
}

-- What arrives on the second after songs: the phone's songs and setlists, through u_net, and a
-- name typed for each.
R.songs_cmds = {
  select = function(st, a) return R.song_select(st, a[1]) end,
  load = function(st) return R.song_load(st) end,
  new = edit("song-new", function(st) return R.song_new(st) end),
  name = edit("song-name", function(st, a) return R.song_rename(st, a) end),
  add = edit("song-add", function(st, a) return R.song_add(st, a[1]) end),
  -- The song loaded's save and discard, from the phone's sections menu (Brendan, 2026-11-28; the
  -- Launchpad's bottom rows' rightmost buttons before).
  save = function(st) return R.save(st) end,
  revert = edit("revert", function(st) return R.revert(st) end),
  delete = edit("song-delete", function(st) return R.song_delete(st) end),
  entry = function(st, a)
    local out = R.entry_select(st, a[1])
    select_loaded(st)
    return out
  end,
  up = edit("entry-up", function(st) return move_entry(st, -1) end),
  down = edit("entry-down", function(st) return move_entry(st, 1) end),
  move = edit("entry-move", function(st, a) return R.entry_move(st, a[1], a[2]) end),
  ["new-set"] = edit("new-set", function(st) return R.set_new(st) end),
  remove = edit("remove", function(st) return R.entry_remove(st) end),
  on = edit("entry-on", function(st, a) return R.entry_on(st, a[1], a[2]) end),
  ["set-name"] = edit("set-name", function(st, a) return R.set_rename(st, a) end),
  ["kit-move"] = function(st, a, kits) return R.kit_move(st, a, kits) end,
  choose = function(st, a)
    local n = math.floor(num(a[1]))
    if not st.sets[n] then return {} end
    st.set, st.at_entry = n, nil
    st.index_dirty = true
    select_loaded(st)
    return {}
  end,
}

-- What u_song.pd itself sends: a part's put, the end of a bar, PLAY and STOP, and the load (the
-- face reads the files and hands their text to R.load).
R.internal = {
  put = function(st, a) return R.put(st, a) end,
  ["put-song"] = function(st, a) return R.put_song(st, a) end,
  ["seed-song"] = function(st, a) return R.seed_song(st, a) end,
  ["seed-section"] = function(st, a) return R.seed_section(st, a) end,
  recall = function(st, a) return R.recall(st, a[1]) end,
  rows = function(st, a) return R.move_rows(st, a[1], a[2]) end,
  bar = function(st) return R.bar(st) end,
  one = function(st) return R.one(st) end,
  start = function(st) return R.start(st) end,
  stop = function(st) return R.stop(st) end,
  init = function() return {} end,
}

return R
