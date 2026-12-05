-- The rules of a patch's sound, run with no Pd.
package.path = "test/gate/lua/?.lua;" .. package.path
local T = require("lib_test")
local equal = T.equal
local DIR = "Cut It/"
local R = dofile(DIR .. "u_sound.lua")

local function read(n)
  local f = assert(io.open(DIR .. n))
  local t = f:read("a")
  f:close()
  return t
end

local st = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
-- A library seeded from the factory alone, as a first start with no songs seeds it.
local function lib(s)
  R.seed_library(s, {})
  s.lib_dirty = false
  return s
end
lib(st)
local function rows(at, list)
  local a = { at }
  for r = 1, 8 do
    local x = list[r] or { "-", 0, "-" }
    a[#a + 1], a[#a + 2], a[#a + 3] = x[1], x[2], x[3]
  end
  return a
end

print("\n--- a hardware synth taken up keeps its own sound ---")
local out = R.rows(st, rows(2, { [2] = { "strings", 1, "h" } }))
equal("⛔ nothing is said to it, no program and no default", out, {})
equal("... the phone shows the defaults all the same", R.phone(st)[1], "-")

print("\n--- a parameter moved ---")
equal("<row>:<param> <value> says its CC", R.param(st, "2:reverb", 1), { { "strings", "cc", { 94, 127 } } })
equal("... a parameter it doesn't have warns", R.param(st, "2:nope", 1)[1][2], "warn")
equal("... a row with no patch does nothing", R.param(st, "5:reverb", 1), {})

print("\n--- save, patch presets and instrument presets ---")
out = R.save(st, false)
equal("save with no patch yet makes one, for the instrument, and the library's file to write",
      { st.rows[2].patch, st.lib_dirty }, { "strings-patch", true })
R.param(st, "2:reverb", 0)
out = R.recall(st, "strings-patch")
equal("recalled, it has what was saved", st.rows[2].values.reverb, 1)
equal("⛔ ... and says only what was set, and names the row after it", { #out, out[2] },
      { 4, { "patches", "name", { 2, "strings-patch" } } })
out = R.phone_cmds.inst(st, { "wide" })
equal("⛔ an instrument preset chosen: the row's sound is a copy of it, on the patch it plays",
      { st.rows[2].values.ensemble, st.rows[2].inst, st.rows[2].patch }, { 0.8, "wide", "strings-patch" })
st.rows[2].values.ensemble = 0.1
equal("... a copy: the preset is as it was", st.presets.instrument.strings.by.wide.values.ensemble, 0.8)
st.rows[2].values.ensemble = 0.8
R.phone_cmds["inst-saveas"](st, { 1 })
equal("⛔ save as new, under: a sub of the preset, named after it, which the row plays now",
      { st.rows[2].inst, st.presets.instrument.strings.by["wide-2"].parent }, { "wide-2", "wide" })
R.phone_cmds["inst-saveas"](st, { 1 })
equal("⛔ ... under a sub: one level, a sub of its main", st.presets.instrument.strings.by["wide-3"].parent, "wide")
R.phone_cmds["inst-saveas"](st, { 0 })
equal("... on its own: a main", st.presets.instrument.strings.by["wide-4"].parent, nil)
R.save(st, true)
equal("save as new takes a new name", st.rows[2].patch, "strings-patch-2")

print("\n--- a section: each patch's knobs reset or kept ---")
-- Every row's keep the same, as u_song's tweaks line has them.
local function all(v) local t = {} for r = 1, R.ROWS do t[r] = v end return t end
R.recall(st, "strings-patch-2")
R.param(st, "2:reverb", 0.9)
equal("kept leaves a tweak", { R.tweaks(st, all(1)), st.rows[2].values.reverb }, { {}, 0.9 })
equal("⛔ each row by its own: row 2 kept while row 1 resets", { R.tweaks(st, { 0, 1 }), st.rows[2].values.reverb },
      { {}, 0.9 })
out = R.internal.restore(st, { "tweaks", 1, 0, 1, 1, 1, 1, 1, 1 })
equal("⛔ reset takes it back to the patch, said out; the line's second is row 2's",
      { st.rows[2].values.reverb, out[1] }, { 0.5, { "strings", "cc", { 94, 64 } } })

print("\n--- a patch on a Pd instrument ---")
st = lib(R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt")))
R.rows(st, rows(3, { [3] = { "saw", 2, "m" } }))
equal("its parameter goes to its engine and line", R.param(st, "3:bright", 0.5),
      { { "engine", "tone", { 2, "m", "bright", 0.5 } } })

print("\n--- a patch moved ---")
-- u_patches' R.move: the patch on row 3 dragged to row 6, the rows between closing up behind it.
local sm = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(sm, rows(3, { [3] = { "saw", 2, "m" }, [5] = { "sine", 1, "h" } }))
R.param(sm, "3:bright", 0.8)
out = R.internal.move(sm, { 3, 6 })
equal("⛔ move 3 6: its sound goes with it, and the section keeps it on row 6", { sm.rows[6].values.bright,
      sm.rows[4].instrument, sm.rows[3], out[1][1], out[1][3][1], out[1][3][2], out[1][3][4] },
      { 0.8, "sine", nil, "save", "sounds", 4, "sine" })
equal("⛔ ... and the rows that follow, from u_patches, say nothing again: each finds its own instrument",
      R.rows(sm, rows(6, { [6] = { "saw", 2, "m" }, [4] = { "sine", 1, "h" } })), {})
equal("... nor lose what was set", sm.rows[6].values.bright, 0.8)
equal("to the same row, or off the eight, nothing", { R.internal.move(sm, { 6, 6 }), R.internal.move(sm, { 6, 9 }) },
      { {}, {} })

print("\n--- a section's files ---")
local copied = R.phone_cmds.inst(st, { "pad" })
local s2 = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(s2, rows(3, { [3] = { "saw", 2, "m" } }))
local lines = R.save_lines(st)
equal("⛔ the sounds are the section's, and the presets they came from", (function()
  local t = {}
  for _, e in ipairs(copied) do
    if e[1] == "save" then t[#t + 1] = e[2] .. " " .. e[3][1] end
  end
  return t
end)(), { "section sounds", "section presets" })
equal("... the presets line: <row> <instrument preset> <behavior preset>", lines[2], { "presets", 3, "pad", "-" })
R.internal.restore(s2, lines[2])
out = R.restore_sounds(s2, { table.unpack(lines[1], 2) })
equal("a section's sounds restored to a patch fresh on its instrument: the same values, the same preset",
      { s2.rows[3].inst, s2.rows[3].values.bright }, { "pad", 0.15 })
equal("... said out to the instrument", out[1][1], "engine")

print("\n--- a section's sounds ---")
equal("⛔ a section starting on the same patch says nothing yet: what it holds waits for snap back or carry on",
      { R.restore_sounds(s2, { 3, "-", "saw", 2, "bright", 0.8, "level", 0.6 }), s2.rows[3].values.bright },
      { {}, 0.15 })
equal("carry on: the sound and its preset stay as they stand",
      { R.tweaks(s2, all(1)), s2.rows[3].values.bright, s2.rows[3].inst }, { {}, 0.15, "pad" })
out = R.tweaks(s2, all(0))
equal("⛔ snap back: what differs is said, what the section doesn't hold goes back to its default, and the "
      .. "preset is the section's", { out, s2.rows[3].values.attack, s2.rows[3].inst },
      { { { "engine", "tone", { 2, "m", "bright", 0.8 } }, { "engine", "tone", { 2, "m", "attack", 0.08 } },
          { "engine", "tone", { 2, "m", "release", 0.21 } } } })
R.rows(s2, rows(3, { [3] = { "sine", 2, "m" } }))
R.restore_sounds(s2, { 3, "-", "sine", 1, "bright", 0.3 })
equal("⛔ a patch fresh on its instrument takes the section's sound at once, carry on or not",
      { R.tweaks(s2, all(1)), s2.rows[3].values.bright }, { {}, 0.3 })
R.restore_sounds(s2, { 3, "-", "saw", 1, "bright", 0.9 })
R.tweaks(s2, all(0))
equal("a section's sound for another instrument on that row is not this one's: nothing set",
      next(s2.rows[3].values), nil)

print("\n--- the phone ---")
local ph = R.phone(st)
equal("the patch preset, those it takes, other behaviors' on it, the instrument preset, its instrument's, each "
      .. "with its main, the behavior preset, its behavior's, the parameters",
      { table.unpack(ph, 1, 13) }, { "-", 0, 0, "pad", 3, "pluck", "-", "pad", "-", "brass", "-", "-", 0 })
equal("... and nothing on show", R.phone(R.new("", "")), { "-", 0, 0, "-", 0, "-", 0, 0 })

print("\n--- a Pd instrument's default is said ---")
st = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
out = R.rows(st, rows(3, { [3] = { "saw", 2, "m" } }))
equal("⛔ taken up, its parameters go to its engine, so another patch's don't linger", #out, 11)

print("\n--- a keys patch on a Pd instrument ---")
st = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(st, rows(4, { [4] = { "saw", 0, "-" } }))
equal("⛔ its parameter goes to c_keys", R.param(st, "4:reverb", 0.5), { { "keys", "tone", { "reverb", 0.5 } } })

print("\n--- the FM-1's effects: a top, and a switch ---")
st = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(st, rows(3, { [3] = { "fm", 1, "h" } }))
equal("⛔ an effect's amount is scaled to its own top, 100, with its switch on before it",
      R.param(st, "3:reverb", 1), { { "fm", "cc", { 4, 1 } }, { "fm", "cc", { 7, 100 } } })
equal("⛔ ... and at nothing its switch goes off", R.param(st, "3:reverb", 0),
      { { "fm", "cc", { 4, 0 } }, { "fm", "cc", { 7, 0 } } })
equal("a top with no switch is the one CC, 0 to that top", R.param(st, "3:cutoff", 1),
      { { "fm", "cc", { 2, 107 } } })
equal("⛔ a program moved says what's been set again behind it: the voice it brings has its own",
      R.param(st, "3:program", 0.5),
      { { "fm", "program", { 64 } }, { "fm", "cc", { 2, 107 } },
        { "fm", "cc", { 4, 0 } }, { "fm", "cc", { 7, 0 } } })

print("\n--- the fm synth's test voices ---")
for n, v in ipairs(R.TEST_VOICES) do
  local sum = 0
  for i = 7, 161 do sum = sum + v[i] end
  equal("voice " .. n .. ": a format 0 dump, 155 bytes of data, its checksum right, ends F7",
        { #v, v[1], v[2], v[4], v[5], v[6], (sum + v[162]) % 128, v[163] },
        { 163, 0xF0, 0x43, 0, 1, 0x1B, 0, 0xF7 })
  local ok = true
  for i = 2, 162 do ok = ok and v[i] >= 0 and v[i] <= 127 end
  equal("... every data byte below 128", ok, true)
end
out = R.mapped(st, "vox1", 1)
equal("⛔ a test voice goes a byte at a time, into the program kept for DX7 voices: C0 7F ahead of it",
      { #out, out[1], out[2], out[3], out[165] },
      { 165, { "fm", "byte", { 0xC0 } }, { "fm", "byte", { 127 } }, { "fm", "byte", { 0xF0 } },
        { "fm", "byte", { 0xF7 } } })
equal("... on a press, not its release", R.mapped(st, "vox1", 0), {})

print("\n--- the DX7 voice library ---")
equal("the bank list is its files in order, comments left out",
      R.parse_library("# the banks\nrom1a.syx\n\n  vrc101a.syx  \n"), { "rom1a.syx", "vrc101a.syx" })

-- A voice with something in every field a bank packs, and a bank of it, packed here from the format
-- and apart from the rules' own unpacking.
local fancy = {}
for i = 7, 161 do fancy[#fancy + 1] = R.TEST_VOICES[1][i] end
for op = 0, 5 do
  local o = op * 21
  fancy[o + 12], fancy[o + 13], fancy[o + 14], fancy[o + 15] = (op + 1) % 4, (op + 2) % 4, op + 1, op % 4
  fancy[o + 16], fancy[o + 18], fancy[o + 19], fancy[o + 21] = op + 2, op % 2, 17 + op, 9 + op
end
fancy[135], fancy[136], fancy[137], fancy[142], fancy[143], fancy[144] = 21, 5, 0, 1, 4, 6
local function packed(d)
  local q = {}
  for op = 0, 5 do
    local o = op * 21
    for i = 1, 11 do q[#q + 1] = d[o + i] end
    q[#q + 1] = d[o + 12] | (d[o + 13] << 2)
    q[#q + 1] = d[o + 14] | (d[o + 21] << 3)
    q[#q + 1] = d[o + 15] | (d[o + 16] << 2)
    q[#q + 1] = d[o + 17]
    q[#q + 1] = d[o + 18] | (d[o + 19] << 1)
    q[#q + 1] = d[o + 20]
  end
  for i = 127, 135 do q[#q + 1] = d[i] end
  q[#q + 1] = d[136] | (d[137] << 3)
  for i = 138, 141 do q[#q + 1] = d[i] end
  q[#q + 1] = d[142] | (d[143] << 1) | (d[144] << 4)
  for i = 145, 155 do q[#q + 1] = d[i] end
  return string.char(table.unpack(q))
end
local bass = {}
for i = 7, 161 do bass[#bass + 1] = R.TEST_VOICES[2][i] end
local voices = packed(fancy) .. string.rep(packed(bass), 31)
local file = "\xF0\x43\x00\x09\x20\x00" .. voices .. "\x00\xF7"

st = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
equal("a packed voice is 128 bytes, and a bank file 4104", { #packed(fancy), #file }, { 128, 4104 })
equal("⛔ a file that isn't a 32-voice bank is turned away", { R.bank(st, 2, file:sub(1, 4000)),
      R.bank(st, 2, "\xF0\x43\x00\x00" .. file:sub(5)), st.library[2] }, { false, false })
equal("a bank is taken at its place in the list", R.bank(st, 2, file), true)
equal("⛔ a voice comes out of its bank as the 155 bytes it went in as, each field in its own byte",
      R.unpacked(st.library[2], 0), fancy)
equal("... and the last of the 32 as well", R.unpacked(st.library[2], 31), bass)

R.rows(st, rows(3, { [3] = { "fm", 1, "h" } }))
R.param(st, "3:reverb", 1)
local function kinds(o)
  local t = {}
  for _, e in ipairs(o) do
    local k = e[2] == "byte" and "byte" or (e[2] .. " " .. table.concat(e[3], " "))
    if t[#t] ~= k or k ~= "byte" then t[#t + 1] = k end
  end
  return t
end
local function bytes(o)
  local t = {}
  for _, e in ipairs(o) do
    if e[2] == "byte" then t[#t + 1] = e[3][1] end
  end
  return t
end
equal("a bank that isn't there warns and sends nothing", kinds(R.param(st, "3:dx7-voice", 0)),
      { "warn u_sound no-dx7-bank-1" })
out = R.param(st, "3:dx7-bank", 1.5 / 32)
local b = bytes(out)
local sum = 0
for i = 9, 163 do sum = sum + b[i] end
equal("⛔ a DX7 voice goes whole: its program change as bytes, C0 and the program kept for it, then a "
      .. "format 0 dump with its checksum right",
      { #b, b[1], b[2], b[3], b[4], b[6], b[7], b[8], (sum + b[164]) % 128, b[165] },
      { 165, 0xC0, 127, 0xF0, 0x43, 0, 1, 0x1B, 0, 0xF7 })
equal("... carrying that voice", { table.unpack(b, 9, 163) }, fancy)
equal("⛔ ... with no program change of Pd's own, which would arrive behind the voice, and what's been "
      .. "set said again behind it", kinds(out), { "byte", "cc 4 1", "cc 7 100" })
equal("⛔ the same voice again sends nothing: each one is written into the FM-1",
      R.param(st, "3:dx7-voice", 0.01), {})
equal("another voice of the bank goes", #bytes(R.param(st, "3:dx7-voice", 1)), 165)
equal("... kept as the middle of its step", st.rows[3].values["dx7-voice"], 31.5 / 32)

print("\n--- a program or a DX7 voice, whichever was chosen last ---")
out = R.param(st, "3:program", 0.10151)
equal("⛔ a program chosen lets go of the DX7 voice", { st.rows[3].values["dx7-bank"],
      st.rows[3].values["dx7-voice"], kinds(out)[1] }, { nil, nil, "program 12" })
local line = R.save_line(st)
local kept
for i, w in ipairs(line) do
  if w == "program" then kept = line[i + 1] end
end
equal("⛔ ... and is kept as the middle of its step, so a song's three decimals bring the same one back",
      { kept, math.floor(kept * 128) }, { 0.098, 12 })
R.save(st, false)
out = R.param(st, "3:dx7-bank", 1.5 / 32)
equal("⛔ a DX7 voice chosen lets go of the program, and goes again though it was the last one sent",
      { st.rows[3].values.program, #bytes(out) }, { nil, 165 })
equal("a recall says the voice first, then what's set", kinds(R.recall(st, "fm-patch")),
      { "program 12", "cc 4 1", "cc 7 100", "name 3 fm-patch",
        "section sounds 3 fm-patch fm 2 program 0.098 reverb 1.0", "section presets" })
R.param(st, "3:dx7-bank", 1.5 / 32)
out = R.tweaks(st, all(0))
equal("⛔ a section snapping back takes the voice back to what was saved, and lets go of the other",
      { kinds(out), st.rows[3].values["dx7-bank"] }, { { "program 12", "cc 4 1", "cc 7 100" } })
R.param(st, "3:dx7-bank", 1.5 / 32)
R.save(st, false)
R.param(st, "3:program", 0.5)
equal("... a DX7 voice the same, sent whole", kinds(R.tweaks(st, all(0))), { "byte", "cc 4 1", "cc 7 100" })

print("\n--- a section with fm on another row ---")
local moved = { table.unpack(R.save_line(st), 2) }
moved[1] = 4
R.rows(st, rows(4, { [4] = { "fm", 1, "h" } }))
equal("⛔ the FM-1 isn't sent the voice it already holds, only what's set: each one is written into it",
      kinds(R.restore_sounds(st, moved)), { "cc 4 1", "cc 7 100" })

print("\n--- the library on the phone: its families and names (Brendan, 2026-12-04) ---")
equal("a word after a bank's file is the family of all its voices",
      { R.parse_library("rom1a.syx\n# the FM-1's\nfm1-1.syx fm-1  # its bank A\n") },
      { { "rom1a.syx", "fm1-1.syx" }, { [2] = "fm-1" } })
local F = {}
for i, f in ipairs(R.FAMILIES) do F[f] = i end
equal("⛔ the FM-1's own family goes first", F["fm-1"], 1)
equal("a voice's name puts it in a family, the first whose word it holds",
      { R.family("E.PIANO 1"), R.family("PIANO 1"), R.family("HARPSICH 1"), R.family("STRINGS 1"),
        R.family("CUTIT BELL") },
      { F["electric piano"], F.piano, F.keys, F.strings, F["mallets & bells"] })
equal("⛔ ... except where it holds a longer word that says otherwise",
      { R.family("BASS FLUTE"), R.family("CLAVE"), R.family("ENG.HORN") },
      { F.winds, F["drums & percussion"], F.winds })
equal("... a name that says nothing is other", R.family("XYZZY"), F.other)
equal("⛔ its bank's family wins over its name; a family that isn't one doesn't",
      { R.family("BRASS 1", "fm-1"), R.family("BRASS 1", "nope") }, { F["fm-1"], F.brass })
equal("a bank's short name is its file's",
      { R.tag("rom1a.syx"), R.tag("vrc101b.syx"), R.tag("fm1-2.syx") }, { "1A", "101B", "FM1-2" })

-- Two voices named as banks name them: spaces run together, and a cartridge's backslashes at the end.
local function named_voice(d, name)
  local t = { table.unpack(d) }
  for i = 1, 10 do t[145 + i] = name:byte(i) end
  return t
end
local file2 = "\xF0\x43\x00\x09\x20\x00" .. packed(named_voice(bass, "PIANO    1"))
              .. packed(named_voice(fancy, "E.GRAND\\\\\\")) .. string.rep(packed(bass), 30) .. "\x00\xF7"
local ls = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
ls.bank_files = { "rom1a.syx", "fm1-1.syx" }
ls.bank_family = { [2] = "fm-1" }
R.bank(ls, 1, file2)
R.bank(ls, 2, file)
out = R.names(ls, 1)
equal("⛔ names <bank>: the bank, its short name, then each voice's name and family, its spaces as one and its "
      .. "backslashes gone", { out[1][1], out[1][2], #out[1][3], table.unpack(out[1][3], 1, 6) },
      { "phone", "dx7", 66, 1, "1A", "PIANO 1", F.piano, "E.GRAND", F["electric piano"] })
equal("... a bank of the FM-1's own all in its family", { table.unpack(R.names(ls, 2)[1][3], 2, 6) },
      { "FM1-1", "CUTIT BELL", F["fm-1"], "CUTIT BASS", F["fm-1"] })
equal("⛔ ... a bank that isn't there, no voices", R.names(ls, 3), { { "phone", "dx7", { 3, "-" } } })

print("\n--- a DX7 voice's own settings (Brendan, 2026-12-04: \"control the whole voice\") ---")
R.rows(ls, rows(3, { [3] = { "fm", 1, "h" } }))
local NB = ls.instruments.fm.by["dx7-bank"].n
R.param(ls, "3:dx7-bank", 1.5 / NB)
out = R.param(ls, "3:op1-level", 50 / 99)
equal("⛔ one moved goes as the DX7's parameter change: F0 43 10, its number in two bytes, its value, F7",
      { kinds(out), bytes(out) }, { { "byte" }, { 0xF0, 0x43, 0x10, 0, 121, 50, 0xF7 } })
equal("... the row keeps it", ls.rows[3].values["op1-level"], 50 / 99)
equal("⛔ a number past 127 takes the high byte", bytes(R.param(ls, "3:algorithm", 9 / 31)),
      { 0xF0, 0x43, 0x10, 1, 6, 9, 0xF7 })
equal("⛔ the sounds line saves them", { table.concat(R.save_line(ls), " "):match("op1%-level (%S+)"),
      table.concat(R.save_line(ls), " "):match("algorithm (%S+)") }, { "0.505", "0.29" })
local a = R.phone(ls)
equal("⛔ the phone is told the voice: 150 to follow, the banks, its bank and voice from 1, edited, its name, "
      .. "then its 145 settings with the row's in them", { table.unpack(a, #a - 150, #a - 145) },
      { 150, 2, 2, 1, 1, "CUTIT BELL" })
equal("... its level and algorithm as moved", { a[#a - 145 + 122], a[#a - 145 + 135] }, { 50, 9 })
out = R.param(ls, "3:op1-level", 1)
equal("⛔ moved back to the library's, the row lets go of it, and the FM-1 is told", { ls.rows[3].values["op1-level"],
      bytes(out) }, { nil, { 0xF0, 0x43, 0x10, 0, 121, 99, 0xF7 } })
R.save(ls, false)
R.param(ls, "3:op1-level", 50 / 99)
R.param(ls, "3:dx7-voice", 1.5 / 32)
b = bytes(R.recall(ls, "fm-patch"))
equal("⛔ a recall sends the voice whole, its settings in it", { #b, b[9 + 121], b[9 + 134] }, { 165, 99, 9 })
R.param(ls, "3:dx7-voice", 1.5 / 32)
equal("⛔ another voice chosen lets go of the last one's settings", ls.rows[3].values.algorithm, nil)

-- A section's sounds line for the fm on row r: bank 2's first voice, and its first n settings each one more.
local function section(r, n)
  local line = { r, "-", "fm", 2 + n, "dx7-bank", 1.5 / NB, "dx7-voice", 0.5 / 32 }
  for k = 1, n do
    local top = R.VOICE_TOPS[k]
    line[#line + 1], line[#line + 2] = R.VOICE_NAMES[k], (fancy[k] + 1) % (top + 1) / top
  end
  return line
end
local se = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.bank(se, 2, file)
R.rows(se, rows(3, { [3] = { "fm", 1, "h" } }))
R.restore_sounds(se, section(3, 0))
R.rows(se, rows(4, { [4] = { "fm", 1, "h" } }))
equal("⛔ a section on the voice the FM-1 holds sends only what it changed, one by one",
      #bytes(R.restore_sounds(se, section(4, 8))), 8 * 7)
R.rows(se, rows(3, { [3] = { "fm", 1, "h" } }))
equal("... and back", #bytes(R.restore_sounds(se, section(3, 0))), 8 * 7)
R.rows(se, rows(4, { [4] = { "fm", 1, "h" } }))
equal("⛔ more than 8 changed, the voice whole", #bytes(R.restore_sounds(se, section(4, 9))), 165)

print("\n--- a bank past the first 32 (2026-12-04: the FM-1's own, banks 33 to 36) ---")
local far = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.bank(far, 11, file)
R.bank(far, 34, file2)
R.rows(far, rows(3, { [3] = { "fm", 1, "h" } }))
R.restore_sounds(far, { 3, "-", "fm", 2, "dx7-bank", 0.328, "dx7-voice", 0.891 })
a = R.phone(far)
equal("⛔ a song saved before keeps its voice: 0.328 is bank 11 of the 32 it was saved on, and stays so",
      { a[#a - 148], a[#a - 147] }, { 11, 29 })
out = R.phone_cmds.voice(far, { 34, 2 })
a = R.phone(far)
equal("⛔ a bank past the first 32 from the phone's library: kept past 1, sent whole, shown as itself",
      { far.rows[3].values["dx7-bank"], #bytes(out), a[#a - 148], a[#a - 147], a[#a - 145] },
      { 33.5 / 32, 165, 34, 2, "E.GRAND" })
local saved_bank = table.concat(R.save_line(far), " "):match("dx7%-bank (%S+)")
R.rows(far, rows(4, { [4] = { "fm", 1, "h" } }))
R.restore_sounds(far, { 4, "-", "fm", 2, "dx7-bank", tonumber(saved_bank), "dx7-voice", 1.5 / 32 })
a = R.phone(far)
equal("⛔ ... saved with three decimals, it comes back the same bank", { saved_bank, a[#a - 148] }, { "1.047", 34 })
R.param(far, "4:dx7-bank", 1)
equal("... a control, its values stopping at 1, reaches the 32nd at most", far.rows[4].values["dx7-bank"], 31.5 / 32)

print("\n--- a program's voice edited ---")
ls.bank_family = { [2] = "fm-1" }
R.param(ls, "3:program", 12.5 / 128)
out = R.param(ls, "3:op1-level", 50 / 99)
b = bytes(out)
equal("⛔ a setting moved on a program: the row plays that program's voice from the FM-1's banks, sent whole "
      .. "with it changed", { ls.rows[3].values.program, ls.rows[3].values["dx7-bank"], ls.rows[3].values["dx7-voice"],
      #b, b[9 + 121], b[9 + 145] },
      { nil, 1.5 / NB, 12.5 / 32, 165, 50, ("CUTIT BASS"):byte(1) })

print("\n--- a voice chosen on the phone ---")
ls.rows[3].inst = "x"
out = R.phone_cmds.voice(ls, { 1, 2 })
equal("⛔ voice <bank> <voice> plays it as the library has it: sent whole, its settings let go, no preset",
      { #bytes(out), ls.rows[3].values["dx7-bank"], ls.rows[3].values["dx7-voice"], ls.rows[3].values["op1-level"],
        ls.rows[3].inst }, { 165, 0.5 / NB, 1.5 / 32, nil, nil })
equal("... and saved", out[#out - 1][2], "section")
equal("⛔ a bank or voice past the ends does nothing",
      { R.phone_cmds.voice(ls, { NB + 1, 1 }), R.phone_cmds.voice(ls, { 1, 33 }), R.phone_cmds.voice(ls, { 0, 1 }) },
      { {}, {}, {} })

print("\n--- a patch is a behavior's on an instrument (Brendan, 2026-11-29) ---")
local bp = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(bp, rows(2, { [1] = { "sampler", 0, "-" }, [2] = { "strings", 1, "h" }, [3] = { "strings", 1, "m" },
                     [4] = { "sine", 0, "-" } }))
R.restore_patches(bp, { "old", "strings", 1, "reverb", 0.5 })
R.internal.knobs(bp, { 1, "h", "smooth", 20, "style", 2 })
R.internal.knobs(bp, { 2, "m", "lock", 10 })
R.recall(bp, "old")
R.param(bp, "2:reverb", 1)
R.save(bp, true)
equal("⛔ saved, the song patch holds the sound, the behavior and the line's knobs as its c_melody told them",
      { bp.patches["old-2"].behavior, bp.patches["old-2"].values.reverb, bp.patches["old-2"].knobs },
      { "harmony", 1, { smooth = 20, style = 2 } })
local hn = { table.unpack(R.phone(bp), 2, 6) }
bp.at_row = 3
equal("⛔ a patch lists its own pair's song patches, and those saved before they had a behavior: harmony's here, "
      .. "not melody's on the same instrument", { hn, { table.unpack(R.phone(bp), 2, 3) } },
      { { 2, "old", "-", "old-2", "-" }, { 1, "old" } })
equal("... the Launchpad's patch row the same", R.grid(bp)[9], 1)
equal("⛔ nor does it take another's: recalling harmony's on the melody patch does nothing", R.recall(bp, "old-2"), {})
R.save(bp, true)
equal("⛔ the knobs of another engine's line are not this patch's: none saved", bp.patches["strings-patch"].knobs, nil)
bp.at_row = 2
R.internal.knobs(bp, { 1, "h", "smooth", 70, "style", 1 })
out = R.recall(bp, "old-2")
equal("⛔ recalled, its knobs go to the row's engine and line, after its sound", out[#out - 3],
      { "engine", "knobs", { 1, "h", "smooth", 20, "style", 2 } })
equal("an old patch recalled is the sound alone", (function()
  for _, e in ipairs(R.recall(bp, "old")) do if e[2] == "knobs" then return true end end
  return false
end)(), false)
R.phone_cmds["bhvr-save"](bp)
equal("⛔ a behavior preset saved holds the line's knobs as they stand, under the behavior",
      { bp.rows[2].bhvr, bp.presets.behavior.harmony.by.harmony.knobs }, { "harmony", { smooth = 70, style = 1 } })
R.internal.knobs(bp, { 1, "h", "smooth", 5, "style", 3 })
equal("⛔ ... chosen, its knobs go to the row's engine and line", R.phone_cmds.bhvr(bp, { "harmony" })[1],
      { "engine", "knobs", { 1, "h", "smooth", 70, "style", 1 } })
equal("... and none for melody", #(bp.presets.behavior.melody or { order = {} }).order, 0)
bp.at_row = 4
R.save(bp, false)
equal("a keys patch saves the instrument's sound alone", { bp.patches["sine-patch"].behavior,
      bp.patches["sine-patch"].knobs, bp.patches["sine-patch"].sampler }, { "keys", nil, nil })

print("\n--- a sampler patch ---")
bp.at_row = 1
R.internal.sampler(bp, { 1, -3, 0, "808" })
R.internal.seq(bp, { 1, 16, 0, 1 })
out = R.save(bp, false)
equal("⛔ saved, a patch preset from a sequencer patch holds its sampler's sound and its values as its c_steps told them, "
      .. "and the sampler snaps back to it", { bp.patches["sampler-patch"].behavior, bp.patches["sampler-patch"].sampler,
      bp.patches["sampler-patch"].seq, out[1] },
      { "sequencer", { -3, 0, "808" }, { 16, 0, 1 }, { "steps", "steps-save", { "save" } } })
R.internal.sampler(bp, { 1, 9, 9, "drums" })
out = R.recall(bp, "sampler-patch")
equal("⛔ recalled, the sampler's sound goes to c_steps whole, and the values after it",
      { out[1], out[2] }, { { "steps", "steps-save", { "take", -3, 0, "808" } }, { "steps", "steps-save", { "take-seq", 16, 0, 1 } } })
R.internal.sampler(bp, { 1, -3, 0, "808" })
R.phone_cmds["inst-save"](bp)
R.internal.sampler(bp, { 1, 9, 9, "drums" })
equal("⛔ the sampler's instrument preset chosen: its sound to c_steps, the random pitch left to the sequencer's",
      R.phone_cmds.inst(bp, { "sampler" })[1], { "steps", "steps-save", { "take-sound", -3, 0, "808" } })
equal("... and the section keeps which saved patch the sampler's row is on", { table.unpack(R.save_line(bp), 1, 5) },
      { "sounds", 1, "sampler-patch", "sampler", 0 })

print("\n--- the library's file ---")
bp.at_row = 2
R.phone_cmds["bhvr-saveas"](bp, { 1 })
R.save(bp, true, true)
local text = R.library_text(bp)
local back = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.load_library(back, text)
equal("⛔ every preset comes back as it was saved: an old patch, a harmony one, a sampler one, a sub, behavior presets",
      { back.order, back.patches.old.behavior, back.patches["old-2"].knobs, back.patches["sampler-patch"].sampler,
        back.patches["sampler-patch"].seq, back.patches["old-3"].parent, back.patches["old-3"].bhvr,
        back.presets.behavior.harmony.order, back.presets.behavior.harmony.by["harmony-2"].parent },
      { bp.order, nil, { smooth = 20, style = 2 }, { -3, 0, 808 }, { 16, 0, 1 }, "old", "harmony-2",
        { "harmony", "harmony-2" }, "harmony" })
equal("⛔ ... and writes the same file again", R.library_text(back), text)
local old_lib = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.load_library(old_lib, "instrument kit 606 - 0 1 606\npatch beat - kit sequencer - - 0 0 1 606 0\n")
equal("⛔ a library saved before 2026-12-05 says kit for the sampler: read as the sampler's, and written so",
      { old_lib.presets.instrument.sampler and old_lib.presets.instrument.sampler.order, old_lib.patches.beat.instrument,
        old_lib.presets.instrument["kit"], R.library_text(old_lib):match("instrument sampler 606") ~= nil },
      { { "606" }, "sampler", nil, true })
equal("⛔ loaded, a song's own saved patches are no longer read", (function()
  R.internal.restore(back, { "song-patches", "x", "saw", 0 })
  return back.patches.x
end)(), nil)
R.load_library(back, "patch 606 nope saw keys - - 1 bright 0.5 0 0 0\npatch a 606 saw keys - - 0 0 0 0\n"
               .. "patch b a saw keys - - 0 0 0 0\nnot a line\n")
equal("⛔ a name like 606 stays a name; a main that isn't there, or is a sub, makes a main: one level",
      { back.order, back.patches["606"].parent, back.patches["606"].values.bright, back.patches.a.parent,
        back.patches.b.parent }, { { "606", "a", "b" }, nil, 0.5, "606", nil })

print("\n--- the library seeded once, from the factory and every song (Brendan, 2026-11-29) ---")
local sd = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.seed_library(sd, {
  "song one\nsong-patches 606 kit sequencer 0 0 2 -3 808\nsection 1 4 a\nsong-patches nope saw 0\n",
  "song two\nsong-patches 606 kit sequencer 0 0 2 -3 808 lead saw melody 1 bright 0.5 0 0\n",
  "song three\npatches 606 kit sequencer 0 0 2 9 909\n",
  nil,
})
equal("⛔ the factory's are instrument presets; every song's saved patches are patch presets, one the same as one "
      .. "in under its name left out, one whose name is taken under the next free one",
      { sd.presets.instrument.saw.order, sd.order, sd.patches["606-2"].sampler, sd.lib_loaded, sd.lib_dirty },
      { { "pluck", "pad", "brass" }, { "606", "lead", "606-2" }, { 9, 909 }, true, true })

print("\n--- an instrument left and gone back to (Brendan, 2026-11-29) ---")
st = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(st, rows(3, { [3] = { "saw", 2, "m" } }))
R.param(st, "3:bright", 0.15)
R.save(st, false)
st.dirty_sounds = false
R.rows(st, rows(3, { [3] = { "sine", 2, "m" } }))
equal("another instrument starts from its defaults", { next(st.rows[3].values), st.rows[3].patch, st.dirty_sounds },
      { nil, nil, false })
R.param(st, "3:bright", 0.6)
st.dirty_sounds = false
out = R.rows(st, rows(3, { [3] = { "saw", 2, "m" } }))
local said
for _, e in ipairs(out) do if e[3][3] == "bright" then said = e[3][4] end end
equal("⛔ back on saw: its sound and patch as they were left, said whole, and the section's to save",
      { st.rows[3].values.bright, st.rows[3].patch, #out, said, st.dirty_sounds }, { 0.15, "saw-patch", 11, 0.15, true })
R.rows(st, rows(3, { [3] = { "sine", 2, "m" } }))
equal("⛔ ... and sine's as it was left too", st.rows[3].values.bright, 0.6)
R.rows(st, rows(3, { [3] = { "saw", 2, "m" } }))
R.restore_sounds(st, { 3, "-", "saw", 1, "bright", 0.9 })
equal("⛔ still fresh: a section starting gives it the section's own", st.rows[3].values.bright, 0.9)
R.rows(st, rows(3, {}))
R.rows(st, rows(3, { [3] = { "sine", 2, "m" } }))
equal("⛔ the patch gone, what it kept goes with it", next(st.rows[3].values), nil)

print("\n--- one name for a row's patch and the saved patch it plays (Brendan, 2026-11-29) ---")
local function names(t)
  local a = {}
  for r = 1, R.ROWS do a[r] = t[r] or "-" end
  return a
end
local function named(o)
  local t = {}
  for _, e in ipairs(o) do if e[1] == "patches" then t[#t + 1] = e[3] end end
  return t
end
st = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(st, rows(1, { [1] = { "sampler", 1, "-" } }))
R.save(st, false)
R.internal.names(st, names({ [1] = "606" }))
out = R.save(st, false)
equal("⛔ a row named 606 that saved as sampler-patch: saved again, the saved patch takes the row's name",
      { st.rows[1].patch, st.patches["sampler-patch"], st.order, named(out) }, { "606", nil, { "606" }, {} })
out = R.internal.rename(st, { 1, "808" })
equal("⛔ the row renamed: the saved patch it plays with it, and the library's to write",
      { st.rows[1].patch, st.order, st.patches["606"], out[1][2], out[1][3][1], st.lib_dirty },
      { "808", { "808" }, nil, "section", "sounds", true })
R.internal.names(st, names({ [1] = "808", [2] = "two" }))
R.rows(st, rows(2, { [1] = { "sampler", 1, "-" }, [2] = { "sampler", 2, "-" } }))
equal("a saved patch recalled names the row after it", named(R.recall(st, "808")), { { 2, "808" } })
R.internal.names(st, names({ [1] = "808", [2] = "808" }))
out = R.internal.rename(st, { 1, "909" })
equal("⛔ ... and another row playing it is renamed with it",
      { st.rows[2].patch, named(out) }, { "909", { { 2, "909" } } })
R.internal.names(st, names({ [1] = "909", [2] = "snare" }))
out = R.save(st, true)
equal("save as new is the row's name", { st.rows[2].patch, st.order, named(out) }, { "snare", { "909", "snare" }, {} })
out = R.internal.rename(st, { 1, "snare" })
equal("⛔ a name another saved patch has: the row takes another", { st.rows[1].patch, named(out) },
      { "snare-2", { { 1, "snare-2" } } })
R.internal.names(st, names({ [1] = "snare-2", [2] = "abcdefghijklmnop" }))
R.save(st, true)
R.internal.rename(st, { 1, "abcdefghijklmnop" })
equal("⛔ ... cut to fit a patch's name, so it comes back from u_patches as it went", st.rows[1].patch,
      "abcdefghijklmn-2")
equal("a row with no saved patch renamed is only its name", R.internal.rename(st, { 4, "x" }), {})
R.internal.names(st, names({ [3] = "lead" }))
R.rows(st, rows(3, { [3] = { "saw", 2, "m" } }))
R.save(st, false)
R.rows(st, rows(3, { [3] = { "sine", 2, "m" } }))
R.rows(st, rows(3, { [3] = { "saw", 2, "m" } }))
equal("⛔ back on an instrument whose saved patch has the row's name: playing it again", st.rows[3].patch, "lead")
R.rows(st, rows(3, { [3] = { "sine", 2, "m" } }))
R.internal.names(st, names({ [3] = "saw" }))
R.rows(st, rows(3, { [3] = { "saw", 2, "m" } }))
equal("⛔ ... and not once the row has another name", st.rows[3].patch, nil)
R.restore_sounds(st, { 3, 606, "saw", 0 })
equal("⛔ a saved patch named like a number comes back from the song's file by its name", st.rows[3].patch, "606")


print("\n--- the phone lists the instrument's patches, other behaviors' for their sound (Brendan, 2026-11-29) ---")
local ob = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(ob, rows(1, { [1] = { "saw", 1, "h" }, [2] = { "saw", 2, "m" }, [3] = { "sine", 0, "-" } }))
R.internal.knobs(ob, { 1, "h", "smooth", 20 })
R.internal.knobs(ob, { 2, "m", "lock", 10 })
R.param(ob, "1:bright", 0.9)
R.save(ob, false)
local pad = ob.rows[1].patch
ob.at_row = 2
local mel = R.phone(ob)
equal("⛔ a melody patch lists the harmony one on its instrument after its own, with its behavior",
      { table.unpack(mel, 2, 5) }, { 0, 1, pad, "harmony" })
ob.at_row = 3
equal("... and a patch on another instrument lists neither", { table.unpack(R.phone(ob), 2, 3) }, { 0, 0 })
equal("the Launchpad's patch row keeps to what loads whole", (function() ob.at_row = 2; return R.grid(ob)[9] end)(), 0)
out = R.choose(ob, pad)
equal("⛔ chosen, its sound alone comes in, as an instrument preset's: nothing saved, the patch's own as it was",
      { #ob.order, ob.rows[2].values.bright, ob.rows[2].patch, out[1][1] }, { 1, 0.9, nil, "engine" })
equal("⛔ the harmony one is left as it was", { ob.patches[pad].behavior, ob.patches[pad].knobs },
      { "harmony", { smooth = 20 } })

print("\n--- presets renamed and deleted ---")
local dl = lib(R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt")))
R.rows(dl, rows(1, { [1] = { "saw", 1, "h" }, [2] = { "saw", 2, "m" } }))
R.internal.names(dl, names({ [1] = "lead" }))
R.phone_cmds.inst(dl, { "pad" })
R.phone_cmds["inst-saveas"](dl, { 1 })
R.phone_cmds["inst-saveas"](dl, { 1 })
R.save(dl, false)
equal("⛔ the phone lists each main, then its subs", { table.unpack(R.phone(dl), 7, 17) },
      { 5, "pluck", "-", "pad", "-", "pad-2", "pad", "pad-3", "pad", "brass", "-" })
R.phone_cmds["inst-name"](dl, { "Fat Pad" })
equal("⛔ renamed, as the phone sends a name typed with a space, made as a patch's is, still a sub; the patch "
      .. "preset that came from it, with it",
      { dl.rows[1].inst, dl.presets.instrument.saw.by.fat_pad.parent, dl.patches.lead.inst,
        dl.presets.instrument.saw.by["pad-3"] }, { "fat_pad", "pad", "fat_pad", nil })
dl.at_row = 2
R.phone_cmds.inst(dl, { "pad" })
R.phone_cmds["inst-delete"](dl)
equal("⛔ a main deleted: its subs become mains named after it, and what played it plays none",
      { dl.presets.instrument.saw.order, dl.presets.instrument.saw.by["pad-pad-2"].parent, dl.rows[2].inst,
        dl.rows[1].inst, dl.patches.lead.inst },
      { { "pluck", "brass", "pad-pad-2", "pad-fat_pad" }, nil, nil, "pad-fat_pad", "pad-fat_pad" })
R.phone_cmds["inst-name"](dl, { "warm" })
equal("⛔ named with none on show, its sound is saved as a new main of that name",
      { dl.rows[2].inst, dl.presets.instrument.saw.order[5], dl.presets.instrument.saw.by.warm.parent },
      { "warm", "warm", nil })
dl.at_row = 1
R.save(dl, true, true)
R.internal.names(dl, names({ [1] = "lead-2" }))
R.recall(dl, "lead")
out = R.phone_cmds["patch-delete"](dl)
equal("⛔ a patch preset deleted: its sub a main named after it, the patch on show plays none",
      { dl.order, dl.rows[1].patch, named(out), dl.lib_dirty }, { { "lead-lead-2" }, nil, {}, true })
R.internal.names(dl, names({ [1] = "lead-lead-2" }))
equal("... and is recalled under that name", named(R.recall(dl, "lead-lead-2")), {})
equal("nothing to delete, nothing done", (function() dl.at_row = 2; return R.phone_cmds["bhvr-delete"](dl) end)(), {})

print("\n--- kit-move: two pads of a kit swapped in every preset that plays it ---")
do
  local H = dofile(DIR .. "lua-rules.lua")
  local function samplerline(kit, base)
    local a = {}
    for k = 1, H.SAMPLER_NAMED_ATOMS - 1 do a[k] = base + k end
    a[H.SAMPLER_NAMED_ATOMS] = kit
    return a
  end
  local function seqline(base)
    local a = {}
    for k = 1, 80 do a[k] = base + k end
    return a
  end
  local km = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
  km.presets.instrument[H.SAMPLER] = { order = { "a", "b", "c" }, by = {
    a = { sampler = samplerline("606", 0) }, b = { sampler = samplerline("808", 1000) }, c = { sampler = samplerline("drums", 2000) } } }
  km.order = { "p", "q", "r" }
  km.patches = { p = { instrument = "sampler", sampler = samplerline("606", 3000), seq = seqline(0) },
                 q = { instrument = "sampler", sampler = samplerline("808", 4000), seq = seqline(100) },
                 r = { instrument = "saw", sampler = samplerline("606", 5000), seq = seqline(200) } }
  km.lib_dirty = false
  local out = R.internal["kit-move"](km, { 606, 2, 9, "606" })
  local ik, pp = km.presets.instrument[H.SAMPLER].by, km.patches
  equal("⛔ kit presets of the kit, and of none while it is the fallback, swap pads 2 and 9; another kit's stay",
        { ik.a.sampler, ik.c.sampler, ik.b.sampler },
        { H.sampler_line_moved(samplerline("606", 0), 2, 9), H.sampler_line_moved(samplerline("drums", 2000), 2, 9), samplerline("808", 1000) })
  equal("⛔ a sequencer patch's saved sampler sound and its values swap; another kit's, and a patch on no kit, stay",
        { pp.p.sampler, pp.p.seq, pp.q.sampler, pp.q.seq, pp.r.sampler },
        { H.sampler_line_moved(samplerline("606", 3000), 2, 9), H.seq_line_moved(seqline(0), 2, 9), samplerline("808", 4000),
          seqline(100), samplerline("606", 5000) })
  equal("... the library to write, and nothing sent", { km.lib_dirty, out }, { true, {} })
  km.lib_dirty = false
  equal("a kit nothing plays, or the same pad twice: nothing to write",
        { R.internal["kit-move"](km, { "909", 1, 2, "606" }), R.internal["kit-move"](km, { "606", 4, 4, "606" }),
          km.lib_dirty }, { {}, {}, false })
end

os.exit(T.report() == 0)
