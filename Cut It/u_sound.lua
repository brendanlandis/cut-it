-- u_sound.lua -- a patch's sound: each instrument's parameters, and the library of presets (Brendan,
-- 2026-11-06; the library 2026-11-29). A patch is one behavior on one instrument, and three kinds of
-- preset start one: an instrument preset is an instrument's sound (the sampler's, its sampler line from c_steps); a
-- behavior preset a behavior's playing knobs, a harmony or melody line's in its c_melody (R.KNOBS) or the
-- sequencer's values in its c_steps, and keys has none; a patch preset (a saved patch) both, its own copy
-- (Brendan, 2026-11-29: "Own copy"). Each preset is a main or a sub under one (one level), and depends on
-- nothing after it is saved: "Changing the main preset will not change the presets underneath it, nor the
-- other way around." The library is every song's, one file beside the songs (R.LIBRARY), seeded once from
-- the factory's and every song's saved patches. Each patch's sound as it stands is its section's, as its
-- patches are (Brendan, 2026-11-25), with the presets it came from.
-- Plain Lua with no Pd in it, so test/gate/lua/u_sound_test.lua runs it on the Mac with lua.org's
-- interpreter. u_sound-lua.pd_lua is its Pd face, and u_sound.pd keeps the cords. ref/component/patches.md.
--
-- The state is a plain table and every rule a function of it. Every rule returns what leaves, in
-- order, as {outlet, selector, atoms}:
--   {"fm" | "strings", "cc" | "program", {...}}   that synth's device layer
--   {"engine", "tone", {engine, line, param, value}}   c_melody: a Pd instrument's parameter
--   {"engine", "knobs", {engine, line, name, value, ...}}   c_melody: a preset's knobs, recalled
--   {"save", "section", {"sounds" | "presets", atoms}}   the state bus: put section sounds, or presets
--   {"heard", "list", {"instrument", param, value}}   u_perform: a parameter moved on the Launchpad
--   {"steps", "steps-save", {"save"}}                 c_steps: the sampler's sound as it stands is what it snaps back to
--   {"steps", "steps-save", {"take", atoms}}          c_steps: the sampler's sound recalled whole, R.sampler_line's atoms
--   {"steps", "steps-save", {"take-sound", atoms}}    c_steps: the same, its random pitch left as it is
--   {"steps", "steps-save", {"take-seq", atoms}}      c_steps: the sequencer's values, R.seq_line's atoms
--   {"keys", "tone" | "list", {...}}              c_keys: a keys patch on a Pd instrument
--   {"fm", "byte", {b}}                           m_fm1: a whole DX7 voice a byte at a time, from the library
--   {"patches", "name", {row, name}}              u_patches: the row takes the name of the saved patch it plays
--   {"err", "warn" | "fail", {"u_sound", text}}   err (C-12)
-- The phone's state (R.phone) is worked out by the face, and sent when it changes; the library's file
-- (R.library_text) is written by the face when st.lib_dirty says it changed.

local R = {}
-- The rules' shared helpers, from beside this file (lua-rules.lua).
local H = dofile((debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "") .. "lua-rules.lua")

R.ROWS = 8
R.HARDWARE = H.HARDWARE

local num = H.num

local function report(level, text) return H.report("u_sound", level, text) end
function R.fail(text) return report("fail", text) end

-- A DX7 voice's own settings (Brendan, 2026-12-04: the whole voice, controlled from the phone), each a parameter of
-- an instrument that plays DX7 voices: { name, its number as the DX7 numbers it, its top }, in that order, 0 to 144.
-- An operator's are op<n>-<name>, n as the DX7 numbers them, OP6's first; the rest are the voice's. A row keeps
-- only those it has moved off the library's voice (R.param), and the FM-1 hears each as a parameter change.
local OP_PARAMS = {
  { "rate1", 99 }, { "rate2", 99 }, { "rate3", 99 }, { "rate4", 99 },
  { "level1", 99 }, { "level2", 99 }, { "level3", 99 }, { "level4", 99 },
  { "break", 99 }, { "left-depth", 99 }, { "right-depth", 99 }, { "left-curve", 3 }, { "right-curve", 3 },
  { "rate-scale", 7 }, { "amp-mod", 3 }, { "velocity", 7 }, { "level", 99 }, { "fixed", 1 },
  { "coarse", 31 }, { "fine", 99 }, { "detune", 14 },
}
local GLOBAL_PARAMS = {
  { "pitch-rate1", 99 }, { "pitch-rate2", 99 }, { "pitch-rate3", 99 }, { "pitch-rate4", 99 },
  { "pitch-level1", 99 }, { "pitch-level2", 99 }, { "pitch-level3", 99 }, { "pitch-level4", 99 },
  { "algorithm", 31 }, { "feedback", 7 }, { "osc-sync", 1 },
  { "lfo-speed", 99 }, { "lfo-delay", 99 }, { "lfo-pitch", 99 }, { "lfo-amp", 99 }, { "lfo-sync", 1 },
  { "lfo-wave", 5 }, { "pitch-sens", 7 }, { "transpose", 48 },
}
R.VOICE_PARAMS = {}
for op = 6, 1, -1 do
  for _, p in ipairs(OP_PARAMS) do
    R.VOICE_PARAMS[#R.VOICE_PARAMS + 1] = { "op" .. op .. "-" .. p[1], #R.VOICE_PARAMS, p[2] }
  end
end
for _, p in ipairs(GLOBAL_PARAMS) do R.VOICE_PARAMS[#R.VOICE_PARAMS + 1] = { p[1], #R.VOICE_PARAMS, p[2] } end
-- The LFO's waves and the keyboard scaling's curves, by their values, as the DX7 names them.
R.LFO_WAVES = { "triangle", "saw down", "saw up", "square", "sine", "s&h" }
R.CURVES = { "-lin", "-exp", "+exp", "+lin" }
-- The same as the phone takes them (phone/lists.py): the names, and each one's top.
R.VOICE_NAMES, R.VOICE_TOPS = {}, {}
for i, v in ipairs(R.VOICE_PARAMS) do R.VOICE_NAMES[i], R.VOICE_TOPS[i] = v[1], v[3] end

-- cut-it-instruments.txt: { instrument = { list = {params in order}, by = {param = {how, n, default, top, switch}},
-- bank = its bank parameter, voice = its voice parameter, edits = the DX7 voice's settings, R.VOICE_PARAMS' names,
-- for one with both } }.
function R.parse_instruments(text)
  local t = {}
  for line in (text or ""):gmatch("[^\r\n]+") do
    if not line:match("^%s*#") then
      local m, p, how, n, d, top, switch =
        line:match("^(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s*(%S*)%s*(%S*)")
      if m then
        t[m] = t[m] or { list = {}, by = {} }
        t[m].list[#t[m].list + 1] = p
        t[m].by[p] = { how = how, n = tonumber(n) or 0, default = tonumber(d) or 0,
                       top = tonumber(top), switch = tonumber(switch) }
        if how == "bank" or how == "voice" then t[m][how] = p end
      end
    end
  end
  -- An instrument that plays DX7 voices has the voice's own settings too, each an edit to the voice it's on.
  for _, m in pairs(t) do
    if m.bank and m.voice then
      m.edits = {}
      for _, v in ipairs(R.VOICE_PARAMS) do
        m.edits[#m.edits + 1] = v[1]
        m.by[v[1]] = { how = "dx7", n = v[2], default = 0, top = v[3] }
      end
    end
  end
  return t
end

-- cut-it-factory.txt: { instrument = { list = {names}, by = {name = {param = value}} } }.
function R.parse_factory(text)
  local t = {}
  for line in (text or ""):gmatch("[^\r\n]+") do
    if not line:match("^%s*#") then
      local w = {}
      for x in line:gmatch("%S+") do w[#w + 1] = x end
      if #w >= 2 then
        local m, name = w[1], w[2]
        t[m] = t[m] or { list = {}, by = {} }
        t[m].list[#t[m].list + 1] = name
        local v = {}
        for i = 3, #w - 1, 2 do v[w[i]] = tonumber(w[i + 1]) or 0 end
        t[m].by[name] = v
      end
    end
  end
  return t
end

function R.new(instruments_text, factory_text)
  local st = { instruments = R.parse_instruments(instruments_text), factory = R.parse_factory(factory_text),
               rows = {}, patches = {}, order = {}, at_row = 0, last_sent = {}, library = {}, voiced = {},
               knobs = {}, names = {}, presets = { instrument = {}, behavior = {} }, bank_files = {},
               bank_family = {} }
  return st
end

-- The DX7 voice library (Brendan, 2026-11-24): bank files as a DX7 saves them, 32 voices each, in Cut
-- It's dx7 folder and outside git. cut-it-dx7.txt lists them, and a bank's place there is its number; a word
-- after a file is the family all its voices are in (R.FAMILIES). -> the files, and each one's family or nil.
function R.parse_library(text)
  local t, families = {}, {}
  for line in (text or ""):gmatch("[^\r\n]+") do
    local f, family = line:match("^%s*([^#%s]+)%s*([^#%s]*)")
    if f then
      t[#t + 1] = f
      families[#t] = family ~= "" and family or nil
    end
  end
  return t, families
end

-- The families the phone lists the library's voices in (Brendan, 2026-12-04), in its order: the FM-1's own
-- voices first ("make it at the beginning"), a family of their banks (cut-it-dx7.txt), then the rest, which a
-- voice is put in by its name (R.WORDS), and other for a name that says nothing.
R.FAMILIES = { "fm-1", "piano", "electric piano", "organ", "keys", "mallets & bells", "guitar & plucked", "bass",
               "strings", "brass", "winds", "voices", "synth", "drums & percussion", "effects", "other" }

-- What in a voice's name puts it in a family: each family's patterns, as Lua patterns on the name in capitals,
-- the first family with one that matches taking it, so a family that shares a word with another goes before it.
-- A pattern in R.UNLESS doesn't count where the name holds one of its own.
R.WORDS = {
  { "electric piano", "E%.?%s?PIANO", "EPNO", "%f[%w]E%.P[%-%s%.B]", "^EP", "%f[%w]EP[%s%.D]", "RHODES", "WURLI",
    "TINES", "ELPNO", "E%.GRAND", "ELECGRAND", "DX%-PIANO", "DX%-CP", "PIANO%-CP", "CLAV%-E%.PNO", "METAL PNO" },
  { "piano", "PIANO", "PNO", "HONKY", "HONKEY", "PLEPIARD", "P%.F$" },
  { "organ", "ORG", "PIPE", "CALIOPE", "ACCORDION", "HARMONIUM", "BARREL" },
  { "keys", "HARPSI", "CEMBAL", "CLAV", "CELEST", "TOY", "KLAV", "CLATRON", "GLAVINET", "MUZACBOX", "MUSIC BOX" },
  { "mallets & bells", "VIB", "MARIM", "XYLO", "GLOCK", "GLOKEN", "GLOC", "BELL", "CHIME", "KARIMBA", "BAMBOO MAR",
    "ZIMBALONE", "GLASS", "STEEL", "KALIMBA", "GONG", "METARIMBA", "MALLET", "TING", "BALI", "HEXAGON" },
  { "guitar & plucked", "GUIT", "GTR", "GT%.", "PIKA", "PIKKA", "PICK", "PLUK", "PLUCK", "BANJO", "SITAR", "KOTO",
    "%f[%w]LUTE", "MUTELUTE", "HARP", "MANDOLIN", "ZITAR", "SHIYAMISEN", "BIWA", "CHALANGO", "DIGITAR", "NYLON",
    "KUTO", "STRUM" },
  { "bass", "BASS", "FRETLESS" },
  { "strings", "STR", "VIOLIN", "VIOLA", "CELLO", "BOW", "ROSIN", "PIZZ", "ORCH", "ENSEMBLE", "STG" },
  { "brass", "BRASS", "BRS", "BRA%.", "HORN", "TRUMP", "TPT", "TROMB", "TRB", "TBONE", "TUBA", "FLUGEL", "TROMPE" },
  { "winds", "FLUT", "FLOOT", "PICCOLO", "OBOE", "CLARINET", "BASS CLA", "BAMBOO CLA", "BASSOON", "SAX", "REED",
    "RECORDER", "OCARINA", "QUENA", "BAGPIPE", "HARMONICA", "HRMNCA", "WHISTLE", "WHISL", "%f[%w]WIND", "%f[%w]FL%.",
    "ENG%.?HORN", "ENGLISHORN", "SYNTHPHONE" },
  { "voices", "VOICE", "VOX", "CHOR", "CHOIR", "VOC", "SPEAK", "SANCTUS" },
  { "drums & percussion", "DRUM", "DRM", "DR%.", "SNARE", "TOM", "CYMB", "HI%-HAT", "TIMBAL", "CONGA", "TIMPA",
    "CLAP", "SLAP", "BLOCK", "CASTANET", "CLAVE", "GUIRO", "MARACA", "KABASA", "TAMB", "TRIANGLE", "AGOGO",
    "COW ?BELL", "PERC", "SIMMON", "SMASH", "CANS", "HANDRUM", "DIGI LOG", "QUIEKER", "SAMBA", "FLEXATONE" },
  { "synth", "SYN", "ANALOG", "FM", "PAD", "LEAD", "SWEEP", "SQR", "SAW", "SWP", "DIGI", "HIT" },
  { "effects", "RAIN", "THUNDER", "STORM", "WATER", "BUBBL", "WAVE", "EARTH", "EXPLOS", "GUN", "MOBILE", "KLAXON",
    "MOT[EO]RCYCLE", "AMBULANCE", "PATROL", "SIREN", "PLAIN", "HELICOPTER", "LOCOMOTIVE", "TRAIN", "SHIP",
    "TEL CALL", "ALARM", "DOG", "CAT", "INSECT", "BIRD", "HEART", "TYPEWRITER", "CLOSING", "FACTORY", "ROBOT",
    "BIG BEN", "TAKE OFF", "LASER", "DESCENT", "GRAND PRIX", "ST%.HELENS", "WASP", "OCTAVE WAR", "GOTCHA",
    "WILD BOAR", "TEAPOT", "REWIND", "REWND", "FALL", "STARTREK", "SPACE", "UP UP", "DUCK", "CHAIN SAW", "ERUPT",
    "SHIMMER", "EVOLUTION", "MULTI NOTE", "FUNKY RISE", "PI%.PO", "IMAGE" },
}
R.UNLESS = {
  CLAV = { "CLAVE" },
  HARP = { "HARPSI", "HARPON", "HARPICA", "HARPMO" },
  BASS = { "BASS ?FLUTE", "BASS ?CLA", "BASSOON", "BASS DR" },
  HORN = { "ENG%.HORN", "ENGLISHORN" },
}

local FAMILY = {}
for i, f in ipairs(R.FAMILIES) do FAMILY[f] = i end

-- A voice's family, its place in R.FAMILIES: its bank's, where the bank has one, or else its name's.
function R.family(name, bank_family)
  if bank_family and FAMILY[bank_family] then return FAMILY[bank_family] end
  local u = name:upper()
  for _, f in ipairs(R.WORDS) do
    for i = 2, #f do
      if u:find(f[i]) then
        local unless = false
        for _, x in ipairs(R.UNLESS[f[i]] or {}) do unless = unless or u:find(x) ~= nil end
        if not unless then return FAMILY[f[1]] end
      end
    end
  end
  return FAMILY.other
end

-- A bank file as read: a format 9 dump, F0 43 0n 09 20 00, 32 voices of 128 packed bytes, a checksum,
-- F7. Kept as its 4096 bytes of voices; anything else is turned away.
function R.bank(st, i, data)
  if type(data) ~= "string" or #data ~= 4104 or data:byte(1) ~= 0xF0 or data:byte(2) ~= 0x43
     or data:byte(4) ~= 0x09 or data:byte(4104) ~= 0xF7 then
    return false
  end
  st.library[i] = data:sub(7, 4102)
  return true
end

-- One of a bank's voices, v from 0, as the 155 bytes of a one-voice dump: a bank packs several
-- parameters to a byte, and a one-voice dump has each in its own. Six operators, OP6 first, 17 bytes
-- packed and 21 not; then the pitch EG, the algorithm and the rest, and the name.
function R.unpacked(bank, v)
  local at = v * 128
  local function b(i) return bank:byte(at + i + 1) end
  local d = {}
  for op = 0, 5 do
    local o = op * 17
    for i = 0, 10 do d[#d + 1] = b(o + i) & 127 end   -- EG rates and levels, keyboard scaling's breakpoint and depths
    d[#d + 1] = b(o + 11) & 3                         -- left curve
    d[#d + 1] = (b(o + 11) >> 2) & 3                  -- right curve
    d[#d + 1] = b(o + 12) & 7                         -- rate scaling
    d[#d + 1] = b(o + 13) & 3                         -- amp mod sensitivity
    d[#d + 1] = (b(o + 13) >> 2) & 7                  -- velocity sensitivity
    d[#d + 1] = b(o + 14) & 127                       -- output level
    d[#d + 1] = b(o + 15) & 1                         -- ratio or fixed
    d[#d + 1] = (b(o + 15) >> 1) & 31                 -- coarse
    d[#d + 1] = b(o + 16) & 127                       -- fine
    d[#d + 1] = (b(o + 12) >> 3) & 15                 -- detune
  end
  for i = 102, 109 do d[#d + 1] = b(i) & 127 end      -- pitch EG
  d[#d + 1] = b(110) & 31                             -- algorithm
  d[#d + 1] = b(111) & 7                              -- feedback
  d[#d + 1] = (b(111) >> 3) & 1                       -- oscillator sync
  for i = 112, 115 do d[#d + 1] = b(i) & 127 end      -- LFO speed and delay, pitch and amp mod depth
  d[#d + 1] = b(116) & 1                              -- LFO sync
  d[#d + 1] = (b(116) >> 1) & 7                       -- LFO wave
  d[#d + 1] = (b(116) >> 4) & 7                       -- pitch mod sensitivity
  d[#d + 1] = b(117) & 127                            -- transpose
  for i = 118, 127 do d[#d + 1] = b(i) & 127 end      -- name
  return d
end

-- A voice's 155 bytes as a one-voice dump, format 0 on MIDI channel 1: F0 43 00 00 01 1B <155>
-- <checksum> F7.
local function dump(d)
  local sum = 0
  for _, b in ipairs(d) do sum = sum + b end
  local out = { 0xF0, 0x43, 0x00, 0x00, 0x01, 0x1B }
  for _, b in ipairs(d) do out[#out + 1] = b end
  out[#out + 1] = (128 - (sum % 128)) % 128
  out[#out + 1] = 0xF7
  return out
end

-- A parameter as it stands: what's been set, or else its default, which is only what the page shows.
-- A hardware synth is told only what's been set, so taking one up leaves its own sound alone.
local function value_of(st, row, p)
  local v = row.values[p]
  if v ~= nil then return v end
  local m = st.instruments[row.instrument]
  return m and m.by[p] and m.by[p].default or 0
end

local function copy(t)
  local o = {}
  for k, x in pairs(t) do o[k] = x end
  return o
end

local function sorted_keys(t)
  local keys = {}
  for k in pairs(t or {}) do keys[#keys + 1] = k end
  table.sort(keys)
  return keys
end

-- A parameter that counts in steps: which of its n a value is, from 0.
local function index(value, n)
  return math.max(0, math.min(n - 1, math.floor(value * n)))
end

-- The hows that choose the synth's voice itself: a program or a DX7 voice, whichever a row chose last.
-- Each counts in steps.
local CHOOSES = { pc = true, bank = true, voice = true }
-- Those, and a DX7 voice's own settings: what the voice itself is.
local VOICED = { pc = true, bank = true, voice = true, dx7 = true }

-- A whole voice into the program the instrument keeps for DX7 voices, the voice parameter's top. The FM-1
-- takes a voice in place of the one it is on and keeps it for good (Reference, m-vave-fm-1), so its
-- program change goes first, and as bytes like the voice: Pd sends a byte at once and queues a program
-- change, so a [pgmout]'s would arrive behind the voice, which would land wherever the FM-1 was
-- (ref/device/fm1.md). On MIDI channel 1, as the dump is.
local function into_slot(instrument, m, bytes, out)
  out[#out + 1] = { instrument, "byte", { 0xC0 } }
  out[#out + 1] = { instrument, "byte", { m.by[m.voice].top or 127 } }
  for _, b in ipairs(bytes) do out[#out + 1] = { instrument, "byte", { b } } end
  return out
end

-- A voice's name off its 155 bytes, or off a bank's packed voice v from 0: its spaces trimmed, and a run of them
-- one ("PIANO    1" is the ROM's PIANO 1), and the backslashes some cartridges pad a name with at its end,
-- which a DX7 shows as yen signs, left off.
local function name_of(d)
  local c = {}
  for i = 146, 155 do
    local b = d[i] & 127
    c[#c + 1] = (b < 32 or b == 127) and " " or string.char(b)
  end
  local name = table.concat(c):gsub("[%s\\]+$", ""):match("^%s*(.-)$"):gsub("%s+", " ")
  return name ~= "" and name or "-"
end

local function bank_name(bank, v)
  local d = {}
  for i = 118, 127 do d[i + 28] = bank:byte(v * 128 + i + 1) end
  return name_of(d)
end

-- The first of the FM-1's own banks in the library (cut-it-dx7.txt's fm-1), from 1, or nil.
local function fm1_bank(st)
  for i = 1, #st.library do
    if st.bank_family[i] == "fm-1" then return i end
  end
end

-- A bank is kept as the middle of its step of the bank parameter's count, 32, and one past the first 32 past 1:
-- a song holds the bank as that number, so a bank added at the end of cut-it-dx7.txt moves none it holds. A
-- control, whose values stop at 1, reaches the first 32; the phone's library, the rest.

-- The library voice a row plays, bank and voice from 0: its DX7 voice; or a program's, which is the FM-1's
-- own voice of that number, in its banks (Reference, m-vave-fm-1); or else the DX7 voice it would start
-- from, the defaults, as the page shows a parameter it hasn't set. nil for an instrument with no DX7 voices.
local function base_of(st, row)
  local m = st.instruments[row.instrument]
  if not (m and m.bank and m.voice) then return nil end
  if row.values[m.bank] == nil and row.values[m.voice] == nil then
    local f = fm1_bank(st)
    for _, p in ipairs(m.list) do
      if m.by[p].how == "pc" and row.values[p] ~= nil and f then
        local n = index(row.values[p], m.by[p].n)
        return f - 1 + n // 32, n % 32
      end
    end
  end
  return math.max(0, math.floor(value_of(st, row, m.bank) * m.by[m.bank].n)),
         index(value_of(st, row, m.voice), m.by[m.voice].n)
end

-- The voice a row plays as its 155 bytes, the library's with the row's edits: -> the bytes, bank, voice, or
-- nil and the bank that isn't there.
local function voice_of(st, row)
  local bank, voice = base_of(st, row)
  if not bank then return nil end
  local data = st.library[bank + 1]
  if not data then return nil, bank end
  local d = R.unpacked(data, voice)
  local m = st.instruments[row.instrument]
  for _, e in ipairs(m.edits) do
    local v = row.values[e]
    if v ~= nil then d[m.by[e].n + 1] = math.floor(v * m.by[e].top + 0.5) end
  end
  return d, bank, voice
end

-- One of the voice's settings changed in the voice the FM-1 is on, as the DX7's parameter change: F0 43 10,
-- the parameter's number in two bytes, its value, F7. Not kept by the FM-1, as a whole voice is: the voice in
-- the program kept for them is the library's, and the row's edits are said again on top of it each time.
local function param_change(instrument, n, v, out)
  for _, b in ipairs({ 0xF0, 0x43, 0x10, n >> 7, n & 127, v, 0xF7 }) do
    out[#out + 1] = { instrument, "byte", { b } }
  end
  return out
end

-- At most this many settings changed go one by one; more, and the voice goes whole.
local CHANGES = 8

-- A row's DX7 voice to its instrument. What an instrument was last sent is the instrument's, not a row's, so
-- a section starting on patches that have it on another row sends nothing it already holds; the same voice
-- with settings of its own changed sends only those (R.param), and another voice goes whole, since each is
-- written into the FM-1. again: send it whole whatever was last sent, as a recall does. -> "whole" or "edit"
-- for what went, or false.
local function say_voice(st, row, out, again)
  local m = st.instruments[row.instrument]
  if not (m and m.bank and m.voice) then return false end
  local d, bank, voice = voice_of(st, row)
  if not d then
    out[#out + 1] = report("warn", "no-dx7-bank-" .. ((bank or 0) + 1))
    return false
  end
  local key = bank * m.by[m.voice].n + voice
  local held = st.voiced[row.instrument]
  st.voiced[row.instrument] = { key = key, d = d }
  if held and held.key == key and not again then
    local changed = {}
    for i = 1, 145 do
      if held.d[i] ~= d[i] then changed[#changed + 1] = i end
    end
    if #changed == 0 then return false end
    if #changed <= CHANGES then
      for _, i in ipairs(changed) do param_change(row.instrument, i - 1, d[i], out) end
      return "edit"
    end
  end
  into_slot(row.instrument, m, dump(d), out)
  return "whole"
end

-- What a parameter's value says to its instrument.
local function say(st, r, row, param, value, out)
  local m = st.instruments[row.instrument]
  local p = m and m.by[param]
  if not p then return out end
  if p.how == "cc" then
    -- A controller's own top (the FM-1's effects stop at 100, 107, 10 or 2), and its effect's on-off
    -- first: on above nothing, so one control both brings an effect in and takes it away.
    local v = math.floor(value * (p.top or 127) + 0.5)
    if p.switch then out[#out + 1] = { row.instrument, "cc", { p.switch, v > 0 and 1 or 0 } } end
    out[#out + 1] = { row.instrument, "cc", { p.n, v } }
  elseif p.how == "pc" then
    -- A program takes the instrument off the DX7 voice it was sent.
    st.voiced[row.instrument] = nil
    out[#out + 1] = { row.instrument, "program", { index(value, p.n) } }
  elseif p.how == "bank" or p.how == "voice" or p.how == "dx7" then
    say_voice(st, row, out)
  elseif p.how == "pd" and row.engine and row.engine > 0 then
    out[#out + 1] = { "engine", "tone", { row.engine, row.line, param, value } }
  elseif p.how == "pd" then
    out[#out + 1] = { "keys", "tone", { param, value } }
  end
  return out
end

-- A row's whole sound said again: an instrument taken up, a song patch recalled, a section's patches starting.
-- held: a DX7 voice its instrument already holds isn't sent again.
local function say_all(st, r, out, held)
  local row = st.rows[r]
  local m = row and st.instruments[row.instrument]
  if not m then return out end
  -- The voice itself first, a program or a DX7 voice, since it brings settings of its own; then the rest.
  for _, p in ipairs(m.list) do
    if m.by[p].how == "pc" and row.values[p] ~= nil then say(st, r, row, p, row.values[p], out) end
  end
  if m.bank and m.voice and (row.values[m.bank] ~= nil or row.values[m.voice] ~= nil) then
    say_voice(st, row, out, not held)
  end
  for _, p in ipairs(m.list) do
    local how = m.by[p].how
    if how == "pd" then
      say(st, r, row, p, value_of(st, row, p), out)
    elseif not CHOOSES[how] and row.values[p] ~= nil then
      say(st, r, row, p, row.values[p], out)
    end
  end
  return out
end

local function sounds_line(st)
  local a = {}
  for r = 1, R.ROWS do
    local row = st.rows[r]
    -- The sampler has no parameters here, only the patch it's on.
    if row and (st.instruments[row.instrument] or (row.instrument == H.SAMPLER and row.patch)) then
      a[#a + 1] = r
      a[#a + 1] = row.patch or "-"
      a[#a + 1] = row.instrument
      local list = {}
      local m = st.instruments[row.instrument]
      for _, l in ipairs({ m and m.list or {}, m and m.edits or {} }) do
        for _, p in ipairs(l) do
          if row.values[p] ~= nil then list[#list + 1] = p end
        end
      end
      a[#a + 1] = #list
      for _, p in ipairs(list) do
        a[#a + 1] = p
        a[#a + 1] = tonumber(string.format("%.3f", row.values[p]))
      end
    end
  end
  return a
end

-- Name and value pairs behind their count, by name.
local function pairs_into(a, t)
  local keys = sorted_keys(t)
  a[#a + 1] = #keys
  for _, k in ipairs(keys) do
    a[#a + 1] = k
    a[#a + 1] = tonumber(string.format("%.3f", t[k]))
  end
  return a
end

-- A list behind its count.
local function list_into(a, l)
  a[#a + 1] = l and #l or 0
  for _, x in ipairs(l or {}) do a[#a + 1] = x end
  return a
end

-- A line as the state bus takes it, behind its key.
local function keyed(key, line)
  local a = { key }
  for _, x in ipairs(line) do a[#a + 1] = x end
  return a
end

-- The presets each row's sound came from, its instrument's and its behavior's, - for none: <row> <instrument
-- preset> <behavior preset> for each row with either.
local function presets_line(st)
  local a = {}
  for r = 1, R.ROWS do
    local row = st.rows[r]
    if row and (row.inst or row.bhvr) then
      a[#a + 1] = r
      a[#a + 1] = row.inst or "-"
      a[#a + 1] = row.bhvr or "-"
    end
  end
  return a
end

-- The sounds, and the presets they came from, are the section's.
function R.save_line(st) return keyed("sounds", sounds_line(st)) end
function R.save_lines(st) return { R.save_line(st), keyed("presets", presets_line(st)) } end

local function saved(st, out)
  for _, line in ipairs(R.save_lines(st)) do out[#out + 1] = { "save", "section", line } end
  return out
end

-- The library changed: the face writes its file. And the section its sounds.
local function saved_lib(st, out)
  st.lib_dirty = true
  return saved(st, out)
end

-- u_patches: the row on show, and each row's instrument, engine and line (- 0 - for none). An instrument a row
-- has just taken up starts from its defaults, and is fresh until it is touched; the rest is as it was. A
-- patch keeps the sound of each instrument it leaves, and one it goes back to sounds as it left it (Brendan,
-- 2026-11-29: "if I switch from fm to sine, then back to fm again, my previous fm settings should remain
-- intact"), still fresh, so a section starting gives it the section's own, and the instrument preset it came from
-- with it. The patch gone, they go too. A behavior preset stays with its behavior, and goes when that changes.
function R.rows(st, a)
  st.at_row = math.floor(num(a[1]))
  local out = {}
  for r = 1, R.ROWS do
    local b = 2 + (r - 1) * 3
    local instrument, engine, line = a[b], math.floor(num(a[b + 1])), a[b + 2]
    if instrument == "-" or instrument == nil then
      st.rows[r] = nil
    else
      local row = st.rows[r]
      local was = row and R.behavior_of(row)
      if not row or row.instrument ~= instrument then
        local kept = row and row.kept or {}
        if row then
          kept[row.instrument] = { patch = row.patch, values = row.values, base = row.base, base_patch = row.base_patch,
                                   inst = row.inst, base_inst = row.base_inst }
        end
        local k = kept[instrument]
        kept[instrument] = nil
        -- The saved patch it played there, while the row's name is still that one's: one name for both.
        local name = st.names[r]
        local patch = k and (name == nil or k.patch == name) and k.patch or nil
        st.rows[r] = { instrument = instrument, engine = engine, line = line, patch = patch,
                       values = k and k.values or {}, base = k and k.base or {}, base_patch = k and k.base_patch,
                       inst = k and k.inst, base_inst = k and k.base_inst,
                       bhvr = row and row.bhvr, base_bhvr = row and row.base_bhvr, fresh = true, kept = kept }
        -- What it went back to is the section's sound now, as a tweak is.
        if k then st.dirty_sounds = true end
        say_all(st, r, out)
      else
        local moved = row.engine ~= engine or row.line ~= line
        row.engine, row.line = engine, line
        if moved then say_all(st, r, out) end
      end
      local now = st.rows[r]
      if R.behavior_of(now) ~= was then now.bhvr, now.base_bhvr = nil, nil end
    end
  end
  return out
end

-- A voice brings its own settings with it (the FM-1's effects: Reference, m-vave-fm-1), so what's been set
-- here is said again behind one that went whole, as a recall says it.
local function say_effects(st, r, row, out)
  local m = st.instruments[row.instrument]
  for _, q in ipairs(m.list) do
    if m.by[q].how == "cc" and row.values[q] ~= nil then say(st, r, row, q, row.values[q], out) end
  end
  return out
end

-- One of a DX7 voice's settings moved: kept as the row's while it differs from the library's voice, and said
-- to the FM-1 on its own. A row on a program takes that program's voice from the library first, its own then.
local function edit(st, r, row, p, value, out)
  local m = st.instruments[row.instrument]
  local bank, voice = base_of(st, row)
  local data = st.library[bank + 1]
  if not data then
    out[#out + 1] = report("warn", "no-dx7-bank-" .. (bank + 1))
    return out
  end
  if row.values[m.bank] == nil and row.values[m.voice] == nil then
    for _, q in ipairs(m.list) do
      if m.by[q].how == "pc" then row.values[q] = nil end
    end
    row.values[m.bank] = (bank + 0.5) / m.by[m.bank].n
    row.values[m.voice] = (voice + 0.5) / m.by[m.voice].n
  end
  local e = m.by[p]
  local v = math.floor(value * e.top + 0.5)
  row.values[p] = v ~= R.unpacked(data, voice)[e.n + 1] and v / e.top or nil
  st.dirty_sounds = true
  if say_voice(st, row, out) == "whole" then say_effects(st, r, row, out) end
  return out
end

-- A parameter moved: <row>:<param> <value>, from the map's route, the phone's or a physical control's.
function R.param(st, row_param, value)
  local r, p = tostring(row_param):match("^(%d+):(.+)$")
  r = tonumber(r)
  local row = r and st.rows[r]
  if not row then return {} end
  local m = st.instruments[row.instrument]
  if not (m and m.by[p]) then return { report("warn", "no-param-" .. tostring(p)) } end
  value = math.max(0, math.min(1, num(value)))
  local how = m.by[p].how
  local out = {}
  row.fresh = nil
  if how == "dx7" then return edit(st, r, row, p, value, out) end
  if not CHOOSES[how] then
    row.values[p] = value
    st.dirty_sounds = true
    return say(st, r, row, p, value, out)
  end
  -- Kept as the middle of its step: a song writes three decimals, and a value near a step's edge would
  -- come back as the step beside it.
  value = (index(value, m.by[p].n) + 0.5) / m.by[p].n
  row.values[p] = value
  st.dirty_sounds = true
  -- A program or a DX7 voice, whichever was chosen last: choosing one lets go of the other, and of the
  -- settings of the voice it was on.
  for _, q in ipairs(m.list) do
    local hq = m.by[q].how
    if CHOOSES[hq] and (hq == "pc") ~= (how == "pc") then row.values[q] = nil end
  end
  for _, q in ipairs(m.edits or {}) do row.values[q] = nil end
  local went = "whole"
  if how == "pc" then
    say(st, r, row, p, value, out)
  else
    went = say_voice(st, row, out)
  end
  if went == "whole" then say_effects(st, r, row, out) end
  return out
end

-- The presets of one kind: the patch presets, all in one; an instrument's, one for each instrument; a
-- behavior's, one for each behavior. { order = {names}, by = {name = preset} }, a preset's parent the main
-- it is a sub of, or nil for a main.
local function group(st, kind, key)
  if kind == "patch" then return { order = st.order, by = st.patches } end
  local t = st.presets[kind]
  if not t[key] then t[key] = { order = {}, by = {} } end
  return t[key]
end

-- The behaviors with no presets of their own: keys holds nothing a preset would keep, and the notes line's piano
-- roll is its section's (2026-12-04). The phone shows them no presets (phone/lists.py).
R.NO_PRESETS = { "keys", "notes" }
local NO_PRESETS = {}
for _, b in ipairs(R.NO_PRESETS) do NO_PRESETS[b] = true end

-- Which presets of a kind a row takes: its instrument's, its behavior's, or nil.
local function key_of(row, kind)
  if kind == "instrument" then return row.instrument end
  if kind == "patch" then return true end
  local b = R.behavior_of(row)
  return not NO_PRESETS[b] and b or nil
end

-- The row's field that names its preset of each kind; base_<it>, the section's.
local FIELD = { patch = "patch", instrument = "inst", behavior = "bhvr" }

-- A name no other preset of the group has, but self: name, else name-2, name-3 ..., cut to fit a patch's
-- name, so the row taking it gets it as it is.
local function unique_in(g, name, self)
  name = name:sub(1, H.MAX_NAME)
  local function free(n) return n == self or not g.by[n] end
  if free(name) then return name end
  local k = 2
  while true do
    local tail = "-" .. k
    local n = name:sub(1, H.MAX_NAME - #tail) .. tail
    if free(n) then return n end
    k = k + 1
  end
end

local function unique(st, name, self) return unique_in(group(st, "patch"), name, self) end

-- A group's names as the phone lists them: each main, then its subs; those keep says yes to, or all.
local function nested(g, keep)
  local out = {}
  local function add(n)
    if not keep or keep(g.by[n]) then out[#out + 1] = n end
  end
  for _, n in ipairs(g.order) do
    if not g.by[n].parent then
      add(n)
      for _, s in ipairs(g.order) do
        if g.by[s].parent == n then add(s) end
      end
    end
  end
  return out
end

-- One level (Brendan, 2026-11-29): a sub's main is a main of its group, or it is a main itself.
local function one_level(g)
  for _, n in ipairs(g.order) do
    local p = g.by[n]
    if p.parent and not g.by[p.parent] then p.parent = nil end
  end
  for _, n in ipairs(g.order) do
    local p = g.by[n]
    if p.parent and g.by[p.parent].parent then p.parent = nil end
  end
end

-- A name as it came off a list: one like 606 comes back from a song's file as a number.
local function nameof(x)
  if type(x) == "number" then return string.format("%g", x) end
  return type(x) == "string" and x or nil
end

local function row_on_show(st)
  return st.at_row > 0 and st.rows[st.at_row] or nil
end

-- The saved patch from renamed to, its subs' main with it, and every row that plays it, or went back to it,
-- with it. A row whose name isn't that yet takes it.
local function rename_saved(st, from, to, out)
  if from == to then return out end
  st.patches[to], st.patches[from] = st.patches[from], nil
  for i, n in ipairs(st.order) do
    if n == from then st.order[i] = to end
  end
  for _, p in pairs(st.patches) do
    if p.parent == from then p.parent = to end
  end
  for r = 1, R.ROWS do
    local row = st.rows[r]
    if row then
      if row.base_patch == from then row.base_patch = to end
      for _, k in pairs(row.kept or {}) do
        if k.patch == from then k.patch = to end
        if k.base_patch == from then k.base_patch = to end
      end
      if row.patch == from then
        row.patch = to
        if st.names[r] ~= to then out[#out + 1] = { "patches", "name", { r, to } } end
      end
    end
  end
  st.dirty_sounds = true
  st.lib_dirty = true
  return out
end

-- Every name that points at an instrument or behavior preset, from rewritten to: a row's and the section's
-- (and what a row kept of an instrument it left), and the patch presets' that came from it. to nil: it's gone.
local function repoint(st, kind, key, from, to)
  local f = FIELD[kind]
  for r = 1, R.ROWS do
    local row = st.rows[r]
    if row then
      if key_of(row, kind) == key then
        if row[f] == from then row[f] = to end
        if row["base_" .. f] == from then row["base_" .. f] = to end
      end
      local k = kind == "instrument" and row.kept and row.kept[key]
      if k then
        if k.inst == from then k.inst = to end
        if k.base_inst == from then k.base_inst = to end
      end
    end
  end
  for _, p in pairs(st.patches) do
    if (kind == "instrument" and p.instrument == key) or (kind == "behavior" and p.behavior == key) then
      if p[f] == from then p[f] = to end
    end
  end
  st.dirty_sounds = true
end

-- An instrument or behavior preset renamed, its subs' main with it.
local function rename_preset(st, kind, key, from, to)
  local g = group(st, kind, key)
  if from == to or not g.by[from] then return end
  g.by[to], g.by[from] = g.by[from], nil
  for i, n in ipairs(g.order) do
    if n == from then g.order[i] = to end
  end
  for _, p in pairs(g.by) do
    if p.parent == from then p.parent = to end
  end
  repoint(st, kind, key, from, to)
  st.lib_dirty = true
end

-- A preset deleted from the library, and what played it plays none. Its subs become mains, each named after
-- it (Brendan, 2026-11-29: "They become mains, prepended with the old main's name"), <main>-<sub>.
local function delete(st, kind, key, name, out)
  local g = group(st, kind, key)
  if not g.by[name] then return out end
  g.by[name] = nil
  for i, n in ipairs(g.order) do
    if n == name then
      table.remove(g.order, i)
      break
    end
  end
  local subs = {}
  for _, n in ipairs(g.order) do
    if g.by[n].parent == name then subs[#subs + 1] = n end
  end
  for _, s in ipairs(subs) do
    g.by[s].parent = nil
    local to = unique_in(g, name .. "-" .. s, s)
    if kind == "patch" then rename_saved(st, s, to, out) else rename_preset(st, kind, key, s, to) end
  end
  if kind == "patch" then
    for r = 1, R.ROWS do
      local row = st.rows[r]
      if row then
        if row.patch == name then row.patch = nil end
        if row.base_patch == name then row.base_patch = nil end
        for _, k in pairs(row.kept or {}) do
          if k.patch == name then k.patch = nil end
          if k.base_patch == name then k.base_patch = nil end
        end
      end
    end
    st.dirty_sounds = true
  else
    repoint(st, kind, key, name, nil)
  end
  st.lib_dirty = true
  return out
end

-- What a row's patch does, from what u_patches tells: its line, harmony's h, melody's m or the notes line's n;
-- the sampler, which only the sequencer plays; else keys.
function R.behavior_of(row)
  if row.line == "h" then return "harmony" end
  if row.line == "m" then return "melody" end
  if row.line == "n" then return "notes" end
  if row.instrument == H.SAMPLER then return "sequencer" end
  return "keys"
end

-- The patch presets a row can take: its instrument's, saved from a patch of its behavior, and those saved
-- before a song patch had a behavior, which are an instrument's sound alone and go with any.
local function takes(row, p)
  return p.instrument == row.instrument and (p.behavior == nil or p.behavior == R.behavior_of(row))
end

local function listed(st, row)
  return nested(group(st, "patch"), function(p) return takes(row, p) end)
end

-- The patch presets of a row's instrument saved from another behavior: the phone lists them too (Brendan,
-- 2026-11-29: the instrument's, not just the behavior's), for their sound alone (R.choose).
local function others(st, row)
  return nested(group(st, "patch"), function(p) return p.instrument == row.instrument and not takes(row, p) end)
end

-- The knobs of the line a row's patch plays, as its c_melody last told them (R.internal.knobs), or nil.
local function knobs_of(st, row)
  local k = (row.line == "h" or row.line == "m") and st.knobs[row.line]
  return k and k.engine == row.engine and copy(k.values) or nil
end

-- A preset's knobs to the row's engine and line, by name.
local function say_knobs(row, knobs, out)
  if not (knobs and (row.line == "h" or row.line == "m") and row.engine and row.engine > 0) then return out end
  local a = { row.engine, row.line }
  for _, k in ipairs(sorted_keys(knobs)) do
    a[#a + 1] = k
    a[#a + 1] = knobs[k]
  end
  out[#out + 1] = { "engine", "knobs", a }
  return out
end

-- The row's sound becomes that patch preset, recalled, and its behavior's knobs, or its sampler's sound and the
-- sequencer's values, with it, each set as the phone sets it; and the presets it came from are the row's.
function R.recall(st, name)
  local row = row_on_show(st)
  local p = st.patches[name]
  if not row or not p or not takes(row, p) then return {} end
  row.patch, row.base_patch, row.fresh = name, name, nil
  row.values, row.base = copy(p.values), copy(p.values)
  row.inst, row.base_inst, row.bhvr, row.base_bhvr = p.inst, p.inst, p.bhvr, p.bhvr
  local out = {}
  say_all(st, st.at_row, out)
  say_knobs(row, p.knobs, out)
  if row.instrument == H.SAMPLER then
    if p.sampler then out[#out + 1] = { "steps", "steps-save", { "take", table.unpack(p.sampler) } } end
    if p.seq then out[#out + 1] = { "steps", "steps-save", { "take-seq", table.unpack(p.seq) } } end
  end
  -- The row is named after it (Brendan, 2026-11-29: one name for both).
  if st.names[st.at_row] ~= name then out[#out + 1] = { "patches", "name", { st.at_row, name } } end
  return saved(st, out)
end

-- A patch preset chosen on the phone: one the patch on show takes, recalled; one of its instrument saved from
-- another behavior, its sound alone, as an instrument preset's, since its knobs are another behavior's.
function R.choose(st, name)
  local row = row_on_show(st)
  local p = row and st.patches[name]
  if p and p.instrument == row.instrument and not takes(row, p) then
    row.values, row.base, row.fresh = copy(p.values), copy(p.values), nil
    row.inst, row.base_inst = p.inst, p.inst
    return saved(st, say_all(st, st.at_row, {}))
  end
  return R.recall(st, name)
end

-- An instrument preset chosen: the row's sound becomes its copy, said as a recall says it; the sampler's line to
-- c_steps, its random pitch left as it is, which is the sequencer's.
local function choose_inst(st, name)
  local row = row_on_show(st)
  local p = row and group(st, "instrument", row.instrument).by[name]
  if not p then return {} end
  row.inst, row.base_inst, row.fresh = name, name, nil
  row.values, row.base = copy(p.values), copy(p.values)
  local out = say_all(st, st.at_row, {})
  if p.sampler and row.instrument == H.SAMPLER then
    out[#out + 1] = { "steps", "steps-save", { "take-sound", table.unpack(p.sampler) } }
  end
  return saved(st, out)
end

-- A behavior preset chosen: its knobs to the row's line, or its values to the sequencer.
local function choose_bhvr(st, name)
  local row = row_on_show(st)
  local b = row and key_of(row, "behavior")
  local p = b and group(st, "behavior", b).by[name]
  if not p then return {} end
  row.bhvr, row.base_bhvr = name, name
  local out = say_knobs(row, p.knobs, {})
  if p.seq and row.instrument == H.SAMPLER then
    out[#out + 1] = { "steps", "steps-save", { "take-seq", table.unpack(p.seq) } }
  end
  return saved(st, out)
end

-- Save, or save as new, a new one under the preset's main or on its own (Brendan, 2026-11-29: "Ask each
-- time"): where the new one goes, and its main. -> name, main.
local function new_in(g, cur, own, under)
  local name = unique_in(g, own)
  g.order[#g.order + 1] = name
  return name, under and cur and (g.by[cur].parent or cur) or nil
end

-- save to patch: what its saved patch holds becomes the row's sound, its behavior's knobs or its sampler's sound and the
-- sequencer's values as they stand, and the presets they came from; with no saved patch yet, a new one. One
-- its c_melody or c_steps hasn't told keeps what it held. A sampler's sound as it stands is also what it snaps back
-- to as a section starts (c_steps' steps-save). The saved patch is the row's name (Brendan, 2026-11-29: "The
-- patch was already named "606", shouldn't it save as that?"): one saved under another name takes the row's,
-- and a new one is the row's name unless a saved patch has it, then the row takes the new one's.
function R.save(st, as_new, under)
  local r = st.at_row
  local row = row_on_show(st)
  if not row then return {} end
  local own = st.names[r] or row.patch or (row.instrument .. "-patch")
  local out = {}
  local cur = row.patch and st.patches[row.patch] and row.patch
  local name, parent = cur, cur and st.patches[cur].parent
  if as_new or not cur then
    name, parent = new_in(group(st, "patch"), cur, own, as_new and under)
  elseif name ~= own then
    local to = unique(st, own, name)
    rename_saved(st, name, to, out)
    name = to
  end
  local was = st.patches[name] or {}
  local p = { parent = parent, instrument = row.instrument, behavior = R.behavior_of(row), values = copy(row.values),
              inst = row.inst, bhvr = row.bhvr }
  if row.line == "h" or row.line == "m" then p.knobs = knobs_of(st, row) or was.knobs end
  if row.instrument == H.SAMPLER then
    p.sampler = st.sampler and copy(st.sampler) or was.sampler
    p.seq = st.seq and copy(st.seq) or was.seq
    out[#out + 1] = { "steps", "steps-save", { "save" } }
  end
  st.patches[name] = p
  row.patch, row.base_patch, row.base, row.fresh = name, name, copy(row.values), nil
  if name ~= (st.names[r] or own) then out[#out + 1] = { "patches", "name", { r, name } } end
  return saved_lib(st, out)
end

-- The same for an instrument preset, the row's sound (the sampler's, its line as c_steps told it, which it snaps
-- back to), or a behavior preset, its knobs or the sequencer's values. A new one is named own, or else after the
-- preset's main, or else the row, the next free name.
local function save_preset(st, kind, as_new, under, own)
  local r, row = st.at_row, row_on_show(st)
  local key = row and key_of(row, kind)
  if not key then return {} end
  local g, f = group(st, kind, key), FIELD[kind]
  local cur = row[f] and g.by[row[f]] and row[f]
  local name, parent = cur, cur and g.by[cur].parent
  if as_new or not cur then
    name, parent = new_in(g, cur, own or cur and (g.by[cur].parent or cur) or st.names[r] or key, as_new and under)
  end
  local was = g.by[name] or {}
  local p, out = { parent = parent }, {}
  if kind == "instrument" then
    p.values = copy(row.values)
    row.base, row.fresh = copy(row.values), nil
    if row.instrument == H.SAMPLER then
      p.sampler = st.sampler and copy(st.sampler) or was.sampler
      out[#out + 1] = { "steps", "steps-save", { "save" } }
    end
  else
    p.knobs = knobs_of(st, row) or was.knobs
    if row.instrument == H.SAMPLER then p.seq = st.seq and copy(st.seq) or was.seq end
  end
  g.by[name] = p
  row[f], row["base_" .. f] = name, name
  return saved_lib(st, out)
end

-- The row on show's instrument or behavior preset renamed from the phone, to a name its group doesn't have; with
-- none, its sound or knobs saved as a new one of that name.
local function name_preset(st, kind, words)
  local row = row_on_show(st)
  local key = row and key_of(row, kind)
  local name, from = H.name(words), row and row[FIELD[kind]]
  if not (key and name) then return {} end
  if not (from and group(st, kind, key).by[from]) then return save_preset(st, kind, true, false, name) end
  rename_preset(st, kind, key, from, unique_in(group(st, kind, key), name, from))
  return saved_lib(st, {})
end

-- The row on show's preset of a kind deleted from the library.
local function delete_on_show(st, kind)
  local row = row_on_show(st)
  local key = row and key_of(row, kind)
  local name = row and row[FIELD[kind]]
  if not (key and name) then return {} end
  return saved_lib(st, delete(st, kind, key, name, {}))
end

-- rename <row> <name>, from u_patches: the row renamed, and the saved patch it plays with it, unless another
-- saved patch has that name, when the row takes the one it's given instead.
local function rename(st, a)
  local r, name = math.floor(num(a[1])), H.name(a[2])
  if r < 1 or r > R.ROWS then return {} end
  st.names[r] = name
  local row = st.rows[r]
  if not (row and name and row.patch and st.patches[row.patch]) or row.patch == name then return {} end
  local out = rename_saved(st, row.patch, unique(st, name, row.patch), {})
  return saved_lib(st, out)
end

-- A section starts, each row's 0 or 1 in keeps (u_song's R.keeps). A row's 0 resets its knobs: its sound goes
-- back to what the section holds for it, saying only what differs. Its 1 keeps them as they stand (Brendan,
-- 2026-11-06: it depends on the song and section; 2026-11-28: and on the patch).
function R.tweaks(st, keeps)
  local out = {}
  for r = 1, R.ROWS do
    local row = st.rows[r]
    local m = row and st.instruments[row.instrument]
    if row and row.base and m and num(keeps[r]) ~= 1 then
      local moved, chosen = {}, false
      for k, v in pairs(row.base) do
        if row.values[k] ~= v then
          row.values[k] = v
          moved[#moved + 1] = k
          chosen = chosen or VOICED[m.by[k] and m.by[k].how] or false
        end
      end
      -- What it has set that the section doesn't hold is let go. A Pd instrument's goes back to its default;
      -- a hardware synth's stays as it sounds, since nothing says what it was before.
      local gone = {}
      for k in pairs(row.values) do
        if row.base[k] == nil then gone[#gone + 1] = k end
      end
      table.sort(gone)
      for _, k in ipairs(gone) do
        row.values[k] = nil
        chosen = chosen or (m.by[k] and m.by[k].how == "dx7") or false
      end
      row.patch, row.inst, row.bhvr = row.base_patch, row.base_inst, row.base_bhvr
      if chosen then
        -- Its synth's voice went back, or a setting of its DX7 voice: what the section holds chooses it alone,
        -- what changed of the same voice going as changes, and the rest is said behind it.
        say_all(st, r, out, true)
      else
        for _, k in ipairs(moved) do say(st, r, row, k, row.values[k], out) end
        for _, k in ipairs(gone) do
          if m.by[k] and m.by[k].how == "pd" then say(st, r, row, k, value_of(st, row, k), out) end
        end
      end
    end
  end
  return out
end

-- A song's saved patches as its song-patches line held them, before the library (2026-11-29): each one's
-- name, instrument and behavior, its sound's parameters and its knobs, each behind its count, and its sampler's
-- atoms behind theirs. One saved before they had a behavior is its name, instrument and sound alone, a count
-- where the behavior is now. -> order, by.
local function parse_patches(a)
  local order, by = {}, {}
  local i = 1
  local function take_pairs()
    local n = math.floor(num(a[i]))
    i = i + 1
    local v = {}
    for _ = 1, n do
      if a[i] ~= nil then v[a[i]] = num(a[i + 1]) end
      i = i + 2
    end
    return v
  end
  while i <= #a do
    local name, instrument, behavior = nameof(a[i]), H.instrument(a[i + 1]), a[i + 2]
    local p = { instrument = instrument }
    if type(behavior) == "string" then
      i = i + 3
      p.behavior = behavior ~= "-" and behavior or nil
      p.values = take_pairs()
      local knobs = take_pairs()
      p.knobs = next(knobs) and knobs or nil
      local n = math.floor(num(a[i]))
      i = i + 1
      if n > 0 then p.sampler = { table.unpack(a, i, i + n - 1) } end
      i = i + n
    else
      i = i + 2
      p.values = take_pairs()
    end
    if name and type(instrument) == "string" then
      if not by[name] then order[#order + 1] = name end
      by[name] = p
    end
  end
  return order, by
end

-- restore song-patches, as a song loads: a song's saved patches from before the library, which seeded it
-- once (R.seed_library) and are read no more once it has loaded. With none loaded, the song's are its patches.
function R.restore_patches(st, a)
  if st.lib_loaded then return {} end
  st.order, st.patches = parse_patches(a)
  return {}
end

-- The library's file, beside the songs.
R.LIBRARY = "cut-it-library.txt"

-- A number as the file writes it: a whole one with no point, the rest to six figures.
local function word(x)
  if type(x) ~= "number" then return tostring(x) end
  if x == math.floor(x) and math.abs(x) < 1e15 then return string.format("%d", x) end
  return string.format("%.6g", x)
end

-- A patch preset as the library holds it, but for its name and main.
local function patch_words(p)
  local a = { p.instrument, p.behavior or "-", p.inst or "-", p.bhvr or "-" }
  pairs_into(a, p.values)
  pairs_into(a, p.knobs)
  list_into(a, p.sampler)
  return list_into(a, p.seq)
end

-- The library as its file holds it, a preset a line, each field by its place, so a name like 606 stays a name:
--   instrument <instrument> <name> <main or -> <n> <param value>... <k> <sampler atoms>...
--   behavior <behavior> <name> <main or -> <n> <knob value>... <k> <sequencer atoms>...
--   patch <name> <main or -> <instrument> <behavior> <instrument preset> <behavior preset> <n> <param value>...
--     <n> <knob value>... <k> <sampler atoms>... <k> <sequencer atoms>...
-- Instruments, then behaviors, by name, then the patch presets, each group in its order.
function R.library_text(st)
  local lines = {}
  local function line(a)
    local w = {}
    for i, x in ipairs(a) do w[i] = word(x) end
    lines[#lines + 1] = table.concat(w, " ")
  end
  for _, kind in ipairs({ "instrument", "behavior" }) do
    for _, key in ipairs(sorted_keys(st.presets[kind])) do
      local g = st.presets[kind][key]
      for _, n in ipairs(g.order) do
        local p = g.by[n]
        local a = { kind, key, n, p.parent or "-" }
        if kind == "instrument" then
          pairs_into(a, p.values)
          list_into(a, p.sampler)
        else
          pairs_into(a, p.knobs)
          list_into(a, p.seq)
        end
        line(a)
      end
    end
  end
  for _, n in ipairs(st.order) do
    local a = { "patch", n, st.patches[n].parent or "-" }
    for _, x in ipairs(patch_words(st.patches[n])) do a[#a + 1] = x end
    line(a)
  end
  return table.concat(lines, "\n") .. "\n"
end

-- A word off the file: a number where it reads as one, else itself.
local function atom(w) return tonumber(w) or w end

local function empty_library(st)
  st.patches, st.order = {}, {}
  st.presets = { instrument = {}, behavior = {} }
end

-- The library's file read, as R.library_text writes it. A line it can't read is left out.
function R.load_library(st, text)
  empty_library(st)
  for l in (text or ""):gmatch("[^\r\n]+") do
    local w = {}
    for x in l:gmatch("%S+") do w[#w + 1] = x end
    local i = 1
    local function take_pairs()
      local n = math.floor(tonumber(w[i]) or 0)
      i = i + 1
      local v = {}
      for _ = 1, n do
        if w[i] and w[i + 1] then v[w[i]] = tonumber(w[i + 1]) or 0 end
        i = i + 2
      end
      return next(v) and v or nil
    end
    local function take_list()
      local n = math.floor(tonumber(w[i]) or 0)
      i = i + 1
      local t = {}
      for k = 1, n do t[k] = atom(w[i + k - 1]) end
      i = i + n
      return n > 0 and t or nil
    end
    local function main(x) return x ~= "-" and x or nil end
    local kind = w[1]
    if (kind == "instrument" or kind == "behavior") and #w >= 6 then
      i = 5
      local p = { parent = main(w[4]) }
      if kind == "instrument" then
        p.values = take_pairs() or {}
        p.sampler = take_list()
      else
        p.knobs = take_pairs()
        p.seq = take_list()
      end
      local g = group(st, kind, kind == "instrument" and H.instrument(w[2]) or w[2])
      if not g.by[w[3]] then g.order[#g.order + 1] = w[3] end
      g.by[w[3]] = p
    elseif kind == "patch" and #w >= 11 then
      i = 8
      local p = { parent = main(w[3]), instrument = H.instrument(w[4]), behavior = main(w[5]), inst = main(w[6]), bhvr = main(w[7]) }
      p.values = take_pairs() or {}
      p.knobs = take_pairs()
      p.sampler = take_list()
      p.seq = take_list()
      if not st.patches[w[2]] then st.order[#st.order + 1] = w[2] end
      st.patches[w[2]] = p
    end
  end
  one_level(group(st, "patch"))
  for _, kind in ipairs({ "instrument", "behavior" }) do
    for _, g in pairs(st.presets[kind]) do one_level(g) end
  end
  st.lib_loaded = true
  return {}
end

-- The library's first (Brendan, 2026-11-29: "Library, all songs"): the factory's, as instrument presets, and
-- every song's saved patches, its song-patches line (patches until 2026-11-29). One already in under its name
-- as it is, is in; one whose name is taken comes in under the next free one. texts: each song's file.
function R.seed_library(st, texts)
  empty_library(st)
  for _, m in ipairs(sorted_keys(st.factory)) do
    local g = group(st, "instrument", m)
    for _, n in ipairs(st.factory[m].list) do
      g.order[#g.order + 1] = n
      g.by[n] = { values = copy(st.factory[m].by[n]) }
    end
  end
  for _, text in ipairs(texts) do
    for l in (text or ""):gmatch("[^\r\n]+") do
      if l:match("^section%s") then break end
      local rest = l:match("^song%-patches%s+(.*)$") or l:match("^patches%s+(.*)$")
      if rest then
        local a = {}
        for x in rest:gmatch("%S+") do a[#a + 1] = atom(x) end
        local order, by = parse_patches(a)
        for _, n in ipairs(order) do
          local had = st.patches[n]
          if not (had and table.concat(patch_words(had), " ") == table.concat(patch_words(by[n]), " ")) then
            local name = unique(st, n)
            st.order[#st.order + 1] = name
            st.patches[name] = by[n]
          end
        end
      end
    end
  end
  st.lib_loaded, st.lib_dirty = true, true
  return {}
end

-- restore presets, as a section starts, just before its sounds: the presets each row's sound came from, which
-- R.restore_sounds keeps with the sound.
function R.restore_presets(st, a)
  st.got_presets = {}
  for i = 1, #a - 2, 3 do
    local r = math.floor(num(a[i]))
    st.got_presets[r] = { inst = a[i + 1] ~= "-" and nameof(a[i + 1]) or nil,
                          bhvr = a[i + 2] ~= "-" and nameof(a[i + 2]) or nil }
  end
  return {}
end

-- restore sounds: what the section starting holds for each row, kept as what its sound snaps back to
-- (R.tweaks, which follows it). A row with nothing there for its instrument has nothing set. A row fresh on
-- its instrument takes it at once, said whole, whatever the section says of carrying on: it has no sound
-- to carry.
function R.restore_sounds(st, a)
  local i = 1
  local out, got = {}, {}
  local presets = st.got_presets or {}
  st.got_presets = nil
  st.loaded = true
  while i <= #a do
    local r, patch, instrument, n = math.floor(num(a[i])), a[i + 1], a[i + 2], math.floor(num(a[i + 3]))
    i = i + 4
    local v = {}
    for _ = 1, n do
      v[a[i]] = num(a[i + 1])
      i = i + 2
    end
    got[r] = { instrument = instrument, values = v,
               patch = patch ~= "-" and nameof(patch) or nil }
  end
  for r = 1, R.ROWS do
    local row = st.rows[r]
    if row then
      local g, p = got[r], presets[r] or {}
      if g and g.instrument == row.instrument then
        row.base, row.base_patch, row.base_inst = g.values, g.patch, p.inst
      else
        row.base, row.base_patch, row.base_inst = {}, nil, nil
      end
      row.base_bhvr = p.bhvr
      if row.fresh then
        row.fresh = nil
        row.values, row.patch, row.inst, row.bhvr = copy(row.base), row.base_patch, row.base_inst, row.base_bhvr
        say_all(st, r, out, true)
      end
    end
  end
  return out
end

-- /cutit/sound: the patch preset the patch on show came from, those it can take, each with its main (- for a
-- main), those of its instrument saved from another behavior, each with that behavior; the instrument preset
-- it came from, its instrument's, each with its main; the behavior preset, its behavior's, the same; then its
-- parameters, name and value; then its DX7 voice behind the count of what follows, 0 for an instrument with none:
-- how many banks the library has, its bank and voice from 1, 1 if it has settings of its own, its name, and its
-- 145 settings, as R.VOICE_PARAMS orders them. Each group's subs follow their main.
function R.phone(st)
  local row = row_on_show(st)
  if not row then return { "-", 0, 0, "-", 0, "-", 0, 0 } end
  local function with_mains(a, g, names)
    a[#a + 1] = #names
    for _, n in ipairs(names) do
      a[#a + 1] = n
      a[#a + 1] = g.by[n].parent or "-"
    end
  end
  local a = { row.patch or "-" }
  with_mains(a, group(st, "patch"), listed(st, row))
  local more = others(st, row)
  a[#a + 1] = #more
  for _, n in ipairs(more) do
    a[#a + 1] = n
    a[#a + 1] = st.patches[n].behavior
  end
  a[#a + 1] = row.inst or "-"
  local ig = group(st, "instrument", row.instrument)
  with_mains(a, ig, nested(ig))
  a[#a + 1] = row.bhvr or "-"
  local b = key_of(row, "behavior")
  local bg = b and group(st, "behavior", b)
  with_mains(a, bg or {}, bg and nested(bg) or {})
  local m = st.instruments[row.instrument]
  a[#a + 1] = m and #m.list or 0
  for _, p in ipairs(m and m.list or {}) do
    a[#a + 1] = p
    a[#a + 1] = value_of(st, row, p)
  end
  local d, bank, voice = voice_of(st, row)
  if not d then
    a[#a + 1] = 0
    return a
  end
  local edited = 0
  for _, e in ipairs(m.edits) do
    if row.values[e] ~= nil then edited = 1 end
  end
  a[#a + 1] = 5 + 145
  a[#a + 1] = #st.library
  a[#a + 1] = bank + 1
  a[#a + 1] = voice + 1
  a[#a + 1] = edited
  a[#a + 1] = name_of(d)
  for i = 1, 145 do a[#a + 1] = d[i] end
  return a
end

-- The Launchpad's sound page (Brendan, 2026-11-06): the instrument's first eight parameters as columns on rows
-- 3 to 8, tapped to set; row 2 the song patches it can take, tapped to recall; row 1 eight notes to hear it
-- with. A pad's p<row><column> <1 or 0>.
R.NOTES = { 60, 62, 64, 65, 67, 69, 71, 72 }
R.LEVELS = 6
function R.pad(st, nn, value)
  local row = row_on_show(st)
  if not row then return {} end
  local r, c = nn // 10, nn % 10
  if c < 1 or c > 8 or r < 1 or r > 8 then return {} end
  local down = num(value) > 0
  if r == 1 then
    local n = R.NOTES[c]
    st.held_note = down and c or 0
    if R.HARDWARE[row.instrument] then
      return { { row.instrument, "note", { n, down and 90 or 0 } } }
    elseif row.engine and row.engine > 0 then
      return { { "engine", "hear", { row.engine, row.line, n, down and 1 or 0 } } }
    end
    return { { "keys", "list", { 4, n, down and 90 or 0 } } }
  end
  if not down then return {} end
  if r == 2 then
    local names = listed(st, row)
    return names[c] and R.recall(st, names[c]) or {}
  end
  local m = st.instruments[row.instrument]
  local p = m and m.list[c]
  if not p then return {} end
  local v = (r - 2) / R.LEVELS
  local out = R.param(st, st.at_row .. ":" .. p, v)
  out[#out + 1] = { "heard", "list", { "instrument", p, v } }
  return out
end

-- g_grid: 8 levels, 0 for a column with no parameter or at the bottom; how many song patches the patch on
-- show can take; which is in use; the note held.
function R.grid(st)
  local a = {}
  local row = row_on_show(st)
  local m = row and st.instruments[row.instrument]
  for c = 1, 8 do
    local p = m and m.list[c]
    local v = p and value_of(st, row, p) or 0
    a[c] = p and math.max(v > 0 and 1 or 0, math.min(R.LEVELS, math.floor(v * R.LEVELS + 0.5))) or 0
  end
  local count, at = 0, 0
  if row then
    for i, n in ipairs(listed(st, row)) do
      count = i
      if n == row.patch then at = i end
    end
  end
  a[9], a[10], a[11] = count, at, st.held_note or 0
  return a
end

-- What arrives from the map: an instrument's parameter, <row>:<param>, or a pad on the sound page, p<nn>.
function R.mapped(st, sel, value)
  local nn = tostring(sel):match("^p(%d%d)$")
  if nn then return R.pad(st, tonumber(nn), value) end
  local vox = tostring(sel):match("^vox(%d)$")
  if vox then return num(value) > 0 and R.test_voice(st, tonumber(vox)) or {} end
  return R.param(st, sel, value)
end

-- A DX7 voice made here for the fm synth (Brendan, 2026-11-06), the diagnostics page's test that a whole
-- voice reaches it: sent as the library's are, into the program kept for them. Six operators, OP6 first,
-- 21 bytes each; then the pitch EG, the algorithm and the rest, and the name: 155 bytes.
local function operator(level, coarse, fine, decay, sustain)
  return { 99, decay, 40, 50,           -- EG rates
           99, sustain, sustain // 2, 0,  -- EG levels
           39, 0, 0, 0, 0,              -- keyboard scaling, its breakpoint, depths and curves
           2, 0, 2,                     -- rate scaling, amp mod sensitivity, velocity sensitivity
           level, 0, coarse, fine, 7 }  -- output level, ratio mode, coarse, fine, detune centered
end

local function voice_bytes(name, algorithm, feedback, ops)
  local d = {}
  for _, op in ipairs(ops) do
    for _, b in ipairs(op) do d[#d + 1] = b end
  end
  for _, b in ipairs({ 99, 99, 99, 99, 50, 50, 50, 50 }) do d[#d + 1] = b end   -- pitch EG, flat
  for _, b in ipairs({ algorithm - 1, feedback, 1, 35, 0, 0, 0, 0, 0, 3, 24 }) do d[#d + 1] = b end
  for i = 1, 10 do d[#d + 1] = string.byte(name, i) or 32 end
  return dump(d)
end

-- Two voices nothing like each other or like its presets: a glassy bell, and a growling bass.
R.TEST_VOICES = {
  voice_bytes("CUTIT BELL", 5, 3, {
    operator(0, 1, 0, 30, 0), operator(99, 1, 0, 40, 0), operator(70, 3, 50, 45, 0),
    operator(92, 1, 0, 35, 0), operator(82, 7, 0, 50, 0), operator(99, 1, 0, 28, 0) }),
  voice_bytes("CUTIT BASS", 1, 7, {
    operator(50, 1, 0, 50, 40), operator(70, 1, 0, 60, 60), operator(80, 2, 0, 60, 50),
    operator(85, 1, 0, 40, 50), operator(90, 1, 0, 45, 70), operator(99, 1, 0, 40, 90) }),
}

function R.test_voice(st, n)
  local v = R.TEST_VOICES[math.floor(num(n))]
  local m = st.instruments.fm
  if not (v and m and m.voice) then return {} end
  local out = into_slot("fm", m, v, {})
  -- Whatever DX7 voice it was sent is no longer there.
  st.voiced.fm = nil
  return out
end

-- voice <bank> <voice>, from the phone's library, each from 1: the row on show plays that DX7 voice, as the library
-- has it, and comes from no instrument preset now (Brendan, 2026-12-04: the field shows the voice).
local function choose_voice(st, a)
  local row = row_on_show(st)
  local m = row and st.instruments[row.instrument]
  local bank, voice = math.floor(num(a[1])), math.floor(num(a[2]))
  if not (m and m.bank and m.voice) then return {} end
  local last = m.by[m.bank].n
  for b in pairs(st.library) do last = math.max(last, b) end
  if bank < 1 or bank > last or voice < 1 or voice > m.by[m.voice].n then return {} end
  row.values[m.bank] = (bank - 0.5) / m.by[m.bank].n
  row.inst = nil
  return saved(st, R.param(st, st.at_row .. ":" .. m.voice, (voice - 0.5) / m.by[m.voice].n))
end

-- A bank's short name, off its file's: the ROM's 1A, a cartridge's 101A, the FM-1's FM1-1.
function R.tag(file)
  return (file or "-"):gsub("%.[^.]*$", ""):gsub("^rom", ""):gsub("^vrc", ""):upper()
end

-- names <bank>, from 1: the phone's library asks for a bank's voices: dx7 <bank> <its short name>, then each
-- voice's name and family, R.FAMILIES' place; for a bank that isn't there, none.
function R.names(st, b)
  b = math.floor(num(b))
  local a = { b, R.tag(st.bank_files[b]) }
  local data = st.library[b]
  for v = 0, data and 31 or -1 do
    local name = bank_name(data, v)
    a[#a + 1] = name
    a[#a + 1] = R.family(name, st.bank_family[b])
  end
  return { { "phone", "dx7", a } }
end

-- The phone's: each kind's choose, save, save as new (under 1: under the preset's main, 0: on its own),
-- rename (a patch preset's is its row's, u_patches' rename) and delete.
R.phone_cmds = {
  vox = function(st, a) return R.test_voice(st, a[1]) end,
  voice = function(st, a) return choose_voice(st, a) end,
  names = function(st, a) return R.names(st, a[1]) end,
  patch = function(st, a) return R.choose(st, nameof(a[1])) end,
  save = function(st) return R.save(st, false) end,
  saveas = function(st, a) return R.save(st, true, num(a[1]) == 1) end,
  ["patch-delete"] = function(st) return delete_on_show(st, "patch") end,
  inst = function(st, a) return choose_inst(st, nameof(a[1])) end,
  ["inst-save"] = function(st) return save_preset(st, "instrument", false) end,
  ["inst-saveas"] = function(st, a) return save_preset(st, "instrument", true, num(a[1]) == 1) end,
  ["inst-name"] = function(st, a) return name_preset(st, "instrument", a) end,
  ["inst-delete"] = function(st) return delete_on_show(st, "instrument") end,
  bhvr = function(st, a) return choose_bhvr(st, nameof(a[1])) end,
  ["bhvr-save"] = function(st) return save_preset(st, "behavior", false) end,
  ["bhvr-saveas"] = function(st, a) return save_preset(st, "behavior", true, num(a[1]) == 1) end,
  ["bhvr-name"] = function(st, a) return name_preset(st, "behavior", a) end,
  ["bhvr-delete"] = function(st) return delete_on_show(st, "behavior") end,
}

-- move <from> <to>, from u_patches: a patch moved to another row (its R.move), and its sound with it, which the
-- section keeps where it now is. The rows that follow find each sound on its own instrument, so nothing is
-- said again.
function R.move(st, a)
  local from, to = math.floor(num(a[1])), math.floor(num(a[2]))
  if from == to or from < 1 or from > R.ROWS or to < 1 or to > R.ROWS then return {} end
  st.rows = H.moved(st.rows, from, to, R.ROWS)
  st.at_row = H.row_moved(st.at_row, from, to)
  return saved(st, {})
end

-- kit-move <kit> <a> <b> <fallback>, from u_song (Brendan, 2026-11-30: pads rearranged on the phone, everything
-- follows the sound): in every sampler preset that plays that kit, and every sequencer patch preset, pads a and b
-- change places, their sound and their sequencer's values. fallback is the kit a line that names none plays
-- (H.kit_played). A behavior preset names no kit, so it stays as it is.
function R.kit_move(st, a)
  local kit, fallback = H.kit_name(a[1]), H.kit_name(a[4])
  local i, j = math.floor(num(a[2])), math.floor(num(a[3]))
  if i == j or i < 1 or j < 1 or i > H.PADS or j > H.PADS then return {} end
  local function plays(line) return line and H.kit_played(line, fallback) == kit end
  local moved = false
  local presets = st.presets.instrument[H.SAMPLER]
  for _, n in ipairs(presets and presets.order or {}) do
    local p = presets.by[n]
    if plays(p.sampler) then
      p.sampler, moved = H.sampler_line_moved(p.sampler, i, j), true
    end
  end
  for _, n in ipairs(st.order) do
    local p = st.patches[n]
    if p.instrument == H.SAMPLER and plays(p.sampler) then
      p.sampler, moved = H.sampler_line_moved(p.sampler, i, j), true
      if p.seq then p.seq = H.seq_line_moved(p.seq, i, j) end
    end
  end
  if moved then st.lib_dirty = true end
  return {}
end

R.internal = {
  init = function() return {} end,
  ["kit-move"] = function(st, a) return R.kit_move(st, a) end,
  -- knobs <engine> <h or m> <name> <value> ...: the knobs of a line of the c_melody on show, as they stand,
  -- told when they change; sampler <engine> <atoms>, the c_steps on show's sampler, and seq <engine> <atoms>, its
  -- sequencer's values. What a preset saved takes.
  knobs = function(st, a)
    local v = {}
    for i = 3, #a - 1, 2 do v[a[i]] = num(a[i + 1]) end
    st.knobs[a[2]] = { engine = math.floor(num(a[1])), values = v }
    return {}
  end,
  sampler = function(st, a)
    st.sampler = { table.unpack(a, 2) }
    return {}
  end,
  seq = function(st, a)
    st.seq = { table.unpack(a, 2) }
    return {}
  end,
  -- names <8 names>, from u_patches just before rows: each row's, - for none. A saved patch takes the name of
  -- the row it's saved from, and one a row goes back to is its own while the row's name is still its.
  names = function(st, a)
    for r = 1, R.ROWS do st.names[r] = a[r] ~= "-" and nameof(a[r]) or nil end
    return {}
  end,
  rename = function(st, a) return rename(st, a) end,
  rows = function(st, a) return R.rows(st, a) end,
  move = function(st, a) return R.move(st, a) end,
  restore = function(st, a)
    local key = a[1]
    local rest = { table.unpack(a, 2) }
    if key == "song-patches" then return R.restore_patches(st, rest) end
    if key == "presets" then return R.restore_presets(st, rest) end
    if key == "sounds" then return R.restore_sounds(st, rest) end
    if key == "tweaks" then return R.tweaks(st, rest) end
    return {}
  end,
}

return R
