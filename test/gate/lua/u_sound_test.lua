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

print("\n--- save, patches and the factory ---")
out = R.save(st, false)
equal("save with no patch yet makes one, for the instrument", st.rows[2].patch, "strings-patch")
R.param(st, "2:reverb", 0)
out = R.recall(st, "strings-patch")
equal("recalled, it has what was saved", st.rows[2].values.reverb, 1)
equal("⛔ ... and says only what was set, and names the row after it", { #out, out[2] },
      { 3, { "patches", "name", { 2, "strings-patch" } } })
out = R.copy_factory(st, "wide")
equal("a factory patch copied in, and in use", st.rows[2].patch, "wide")
equal("... its own copy in the song", st.patches.wide.values.ensemble, 0.8)
R.copy_factory(st, "wide")
equal("copied again it's a second song patch", st.rows[2].patch, "wide-2")
R.save(st, true)
equal("save as new takes a new name", st.rows[2].patch, "wide-2-2")

print("\n--- a section: each patch's knobs reset or kept ---")
-- Every row's keep the same, as u_song's tweaks line has them.
local function all(v) local t = {} for r = 1, R.ROWS do t[r] = v end return t end
R.recall(st, "wide")
R.param(st, "2:reverb", 0.9)
equal("kept leaves a tweak", { R.tweaks(st, all(1)), st.rows[2].values.reverb }, { {}, 0.9 })
equal("⛔ each row by its own: row 2 kept while row 1 resets", { R.tweaks(st, { 0, 1 }), st.rows[2].values.reverb },
      { {}, 0.9 })
out = R.internal.restore(st, { "tweaks", 1, 0, 1, 1, 1, 1, 1, 1 })
equal("⛔ reset takes it back to the patch, said out; the line's second is row 2's",
      { st.rows[2].values.reverb, out[1] }, { 0.5, { "strings", "cc", { 94, 64 } } })

print("\n--- a patch on a Pd instrument ---")
st = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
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

print("\n--- a song's files ---")
local copied = R.copy_factory(st, "pad")
local s2 = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(s2, rows(3, { [3] = { "saw", 2, "m" } }))
R.restore_patches(s2, R.save_patches and {} or {})
local line = R.save_line(st)
equal("⛔ the sounds are the section's, and the patches the song's", (function()
  local t = {}
  for _, e in ipairs(copied) do
    if e[1] == "save" then t[#t + 1] = e[2] .. " " .. e[3][1] end
  end
  return t
end)(), { "section sounds", "song song-patches", "section sounds" })
out = R.restore_sounds(s2, { table.unpack(line, 2) })
equal("a section's sounds restored to a patch fresh on its instrument: the same values, the same saved patch",
      { s2.rows[3].patch, s2.rows[3].values.bright }, { "pad", 0.15 })
equal("... said out to the instrument", out[1][1], "engine")

print("\n--- a section's sounds ---")
equal("⛔ a section starting on the same patch says nothing yet: what it holds waits for snap back or carry on",
      { R.restore_sounds(s2, { 3, "-", "saw", 2, "bright", 0.8, "level", 0.6 }), s2.rows[3].values.bright },
      { {}, 0.15 })
equal("carry on: the sound and its patch stay as they stand",
      { R.tweaks(s2, all(1)), s2.rows[3].values.bright, s2.rows[3].patch }, { {}, 0.15, "pad" })
out = R.tweaks(s2, all(0))
equal("⛔ snap back: what differs is said, what the section doesn't hold goes back to its default, and the "
      .. "patch is the section's", { out, s2.rows[3].values.attack, s2.rows[3].patch },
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
equal("the patch, the song's patches for this instrument, other behaviors' on it, the factory's, the parameters",
      { ph[1], ph[2], ph[3], ph[4], ph[5] }, { "pad", 1, "pad", 0, 3 })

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
        "section sounds 3 fm-patch fm 2 program 0.098 reverb 1.0" })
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

print("\n--- a patch is a behavior's on an instrument (Brendan, 2026-11-29) ---")
local bp = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.rows(bp, rows(2, { [1] = { "kit", 0, "-" }, [2] = { "strings", 1, "h" }, [3] = { "strings", 1, "m" },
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
local hn = { table.unpack(R.phone(bp), 2, 4) }
bp.at_row = 3
equal("⛔ a patch lists its own pair's song patches, and those saved before they had a behavior: harmony's here, "
      .. "not melody's on the same instrument", { hn, { table.unpack(R.phone(bp), 2, 3) } },
      { { 2, "old", "old-2" }, { 1, "old" } })
equal("... the Launchpad's patch row the same", R.grid(bp)[9], 1)
equal("⛔ nor does it take another's: recalling harmony's on the melody patch does nothing", R.recall(bp, "old-2"), {})
R.save(bp, true)
equal("⛔ the knobs of another engine's line are not this patch's: none saved", bp.patches["strings-patch"].knobs, nil)
bp.at_row = 2
R.internal.knobs(bp, { 1, "h", "smooth", 70, "style", 1 })
out = R.recall(bp, "old-2")
equal("⛔ recalled, its knobs go to the row's engine and line, after its sound", out[#out - 2],
      { "engine", "knobs", { 1, "h", "smooth", 20, "style", 2 } })
equal("an old patch recalled is the sound alone", (function()
  for _, e in ipairs(R.recall(bp, "old")) do if e[2] == "knobs" then return true end end
  return false
end)(), false)
R.copy_factory(bp, "wide")
equal("⛔ a factory patch copied in is this row's behavior's, with its knobs as they stand",
      { bp.patches.wide.behavior, bp.patches.wide.knobs }, { "harmony", { smooth = 70, style = 1 } })
bp.at_row = 4
R.save(bp, false)
equal("a keys patch saves the instrument's sound alone", { bp.patches["sine-patch"].behavior,
      bp.patches["sine-patch"].knobs, bp.patches["sine-patch"].kit }, { "keys", nil, nil })

print("\n--- a kit patch ---")
bp.at_row = 1
R.internal.kit(bp, { 1, -3, 0, "808" })
out = R.save(bp, false)
equal("⛔ saved, a song patch from a sequencer patch holds its kit as its c_steps told it, which snaps back to it",
      { bp.patches["kit-patch"].behavior, bp.patches["kit-patch"].kit, out[1] },
      { "sequencer", { -3, 0, "808" }, { "kit", "kit-save", { "save" } } })
R.internal.kit(bp, { 1, 9, 9, "drums" })
equal("⛔ recalled, the kit goes to c_steps", R.recall(bp, "kit-patch")[1], { "kit", "kit-save", { "take", -3, 0, "808" } })
equal("... and the section keeps which saved patch the kit's row is on", { table.unpack(R.save_line(bp), 1, 5) },
      { "sounds", 1, "kit-patch", "kit", 0 })

print("\n--- the song's patches line ---")
local back = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
local pl
for _, e in ipairs(R.save(bp, true)) do if e[2] == "song" then pl = e[3] end end
R.restore_patches(back, { table.unpack(pl, 2) })
equal("⛔ every patch comes back as it was saved: an old one, a harmony one, a kit one",
      { back.order, back.patches.old.behavior, back.patches["old-2"].knobs, back.patches["kit-patch"].kit },
      { bp.order, nil, { smooth = 20, style = 2 }, { -3, 0, "808" } })
local again = R.new(read("cut-it-instruments.txt"), read("cut-it-factory.txt"))
R.internal.restore(again, pl)
equal("⛔ saved and restored as song-patches, the song's part since 2026-11-29", { pl[1], again.order }, { "song-patches", bp.order })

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
R.rows(st, rows(1, { [1] = { "kit", 1, "-" } }))
R.save(st, false)
R.internal.names(st, names({ [1] = "606" }))
out = R.save(st, false)
equal("⛔ a row named 606 that saved as kit-patch: saved again, the saved patch takes the row's name",
      { st.rows[1].patch, st.patches["kit-patch"], st.order, named(out) }, { "606", nil, { "606" }, {} })
out = R.internal.rename(st, { 1, "808" })
equal("⛔ the row renamed: the saved patch it plays with it, and the song's to save",
      { st.rows[1].patch, st.order, st.patches["606"], out[1][2], out[1][3][1] },
      { "808", { "808" }, nil, "song", "song-patches" })
R.internal.names(st, names({ [1] = "808", [2] = "two" }))
R.rows(st, rows(2, { [1] = { "kit", 1, "-" }, [2] = { "kit", 2, "-" } }))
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
local copied = ob.order[#ob.order]
equal("⛔ chosen, it comes in as a copy: its sound, this behavior's, this line's knobs, under a name of its own",
      { copied, ob.patches[copied].behavior, ob.patches[copied].values.bright, ob.patches[copied].knobs },
      { pad .. "-2", "melody", 0.9, { lock = 10 } })
local said = {}
for _, e in ipairs(out) do said[e[1] .. " " .. e[2]] = e[3] end
equal("... which the patch plays and is named after, and the song keeps",
      { ob.rows[2].patch, said["patches name"], said["save song"] and said["save song"][1] },
      { copied, { 2, copied }, "song-patches" })
equal("⛔ the harmony one is left as it was", { ob.patches[pad].behavior, ob.patches[pad].knobs },
      { "harmony", { smooth = 20 } })
equal("a song patch the patch takes is recalled, not copied", (function()
  local n = #ob.order
  R.choose(ob, copied)
  return #ob.order - n
end)(), 0)

os.exit(T.report() == 0)
