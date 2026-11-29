-- A song's voices and the page on show, without Pd: "Cut It/u_voices.lua", and the Pd face that
-- carries it, "Cut It/u_voices-lua.pd_lua", loaded through lib_test's stand-in for pdlua. The voices
-- gate runs this before its Pd half (test/gate/scratch-gates.py); by hand, from the repo root:
--
--   lua test/gate/lua/u_voices_test.lua [-v]
--
-- What the map, the grid and the engines do with these answers is voices-assert.py's and
-- display-assert.py's, on a running copy of the instrument. ref/module/voices.md.

local T = dofile("test/gate/lua/lib_test.lua")
local DIR = "Cut It/"
local R = dofile(DIR .. "u_voices.lua")
local check, equal = T.check, T.equal

-- What an answer says, by its first field.
local function of(out, what)
  local r = {}
  for _, e in ipairs(out) do if e[1] == what then r[#r + 1] = e end end
  return r
end
-- The page an answer puts on the mode bus, or nil.
local function page(out)
  local m = of(out, "mode")
  return m[#m] and m[#m][2]
end
local function seeded()
  local st = R.new()
  R.restore(st, {})
  return st
end

print("\n--- the rules' tables, which the phone copies (phone/lists.py) ---")
local known, plays, room, bad = {}, 0, 0, {}
for _, b in ipairs(R.BEHAVIORS) do known[b] = true end
for _, m in ipairs(R.INSTRUMENTS) do known[m] = true end
for b, list in pairs(R.PLAYS) do
  for _, m in ipairs(list) do
    plays = plays + 1
    if not (known[b] and known[m]) then bad[#bad + 1] = b .. " " .. m end
  end
end
check(string.format("⛔ R.PLAYS names only behaviors and instruments there are (%d)", plays),
      plays > 0 and #bad == 0, table.concat(bad, ", "))
bad = {}
for b in pairs(R.ROOM) do
  room = room + 1
  if not known[b] then bad[#bad + 1] = b end
end
check(string.format("⛔ R.ROOM names only behaviors there are (%d)", room), room > 0 and #bad == 0,
      table.concat(bad, ", "))

print("\n--- a section's voices, the first to come ---")
local st = R.new()
equal("before anything: the performance page, no voice", { st.kind, st.row, R.page_name(st), R.grid(st)[3] },
      { "perform", 0, "perform", "-" })
local out = R.restore(st, {})
equal("⛔ a song with none is seeded: its old drum page and the generator's two lines",
      { st.voices[1], st.voices[2], st.voices[3], st.voices[4] },
      { { name = "drums", behavior = "sequencer", instrument = "kit", engine = 1, color = 1 },
        { name = "chords", behavior = "harmony", instrument = "strings", engine = 1, color = 2 },
        { name = "melody", behavior = "melody", instrument = "fm", engine = 1, color = 3 } })
equal("⛔ ... and saved so, first, as a seed, five atoms a row with its engine and color: no change to the song",
      out[1], { "seed", "seed", { "drums", "sequencer", "kit", 1, 1, "chords", "harmony", "strings", 1, 2,
        "melody", "melody", "fm", 1, 3, "-", "-", "-", 0, 0, "-", "-", "-", 0, 0, "-", "-", "-", 0, 0,
        "-", "-", "-", 0, 0, "-", "-", "-", 0, 0 } })
equal("... and says the page, which is the performance page's", page(out), "perform")
local line = R.line(st)
local other = R.new()
out = R.restore(other, line)
equal("⛔ restoring what it holds: the same voices, and no seed and no save", { other.voices, #of(out, "seed"),
      #of(out, "save") }, { st.voices, 0, 0 })
equal("a row with a behavior or instrument it doesn't know is no voice", (function()
  local s = R.new()
  R.restore(s, { "a", "organ", "fm", "b", "keys", "fm" })
  return { s.voices[1], s.voices[2].name }
end)(), { nil, "b" })
local function engines(s)
  local t = {}
  for r = 1, R.ROWS do t[r] = s.voices[r] and s.voices[r].engine or 0 end
  return t
end
equal("⛔ a section saved before a voice kept its engine, three atoms a row: each line's voices take them by row "
      .. "order, as they had them", (function()
  local s = R.new()
  R.restore(s, { "a", "harmony", "sine", "b", "melody", "fm", "c", "harmony", "saw", "d", "keys", "fm",
                 "-", "-", "-", "-", "-", "-", "-", "-", "-", "-", "-", "-" })
  return engines(s)
end)(), { 1, 1, 2, 0, 0, 0, 0, 0 })
local kept = { "a", "harmony", "sine", 3, "b", "harmony", "saw", 1, "c", "melody", "fm", 5, "d", "sequencer", "kit", 4 }
for _ = 5, 8 do for _, x in ipairs({ "-", "-", "-", 0 }) do kept[#kept + 1] = x end end
equal("⛔ one saved since keeps them, a sequencer voice its kit's", (function()
  local s = R.new()
  R.restore(s, kept)
  return engines(s)
end)(), { 3, 1, 5, 4, 0, 0, 0, 0 })
equal("⛔ two voices of a line on one engine: the later row takes the first free", (function()
  local s = R.new()
  local dup = { table.unpack(kept) }
  dup[8] = 3
  R.restore(s, dup)
  return engines(s)
end)(), { 3, 1, 5, 4, 0, 0, 0, 0 })

print("\n--- the left button ---")
st = seeded()
out = R.left(st, 1)
equal("⛔ a voice's left button: its page, its behavior's name on the mode bus", { page(out), st.kind, st.row },
      { "drums", "voice", 1 })
equal("... and the last power-off's page is saved as this one", of(out, "page")[1], { "page", "page", { "voice", 1 } })
equal("another's, harmony", page(R.left(st, 2)), "harmony")
equal("⛔ the lit one again: back to the performance page", { page(R.left(st, 2)), st.kind, st.row },
      { "perform", "perform", 0 })
equal("⛔ a row with no voice does nothing", { R.left(st, 5), st.kind }, { {}, "perform" })

print("\n--- the right button ---")
st = seeded()
equal("⛔ a voice's right button: its setup page, sound", { page(R.right(st, 2)), st.kind, st.row },
      { "sound", "setup", 2 })
equal("⛔ the lit one again: back to the performance page", { page(R.right(st, 2)), st.kind },
      { "perform", "perform" })
R.left(st, 2)
equal("from its left page, its right button goes across", { page(R.right(st, 2)), st.kind }, { "sound", "setup" })
out = R.right(st, 5)
equal("⛔ an unused row's: its setup page and no voice yet, so nothing for the section to hold",
      { st.voices[5], page(out), st.kind, st.row, #of(out, "save") }, { nil, "sound", "setup", 5, 0 })
equal("⛔ ... a section starting again on the same voices leaves it up", { R.restore(st, R.line(st)), st.kind, st.row },
      { {}, "setup", 5 })
equal("⛔ ... and the button again leaves it, no voice made", { page(R.right(st, 5)), st.voices[5] }, { "perform" })

print("\n--- a voice added ---")
st = seeded()
R.right(st, 5)
out = R.add(st, { 5, "melody", "saw" })
equal("⛔ add: the voice as the phone chose it, named for what it plays on; the section holds it, and its setup "
      .. "page shows", { st.voices[5], #of(out, "save"), page(out), st.kind, st.row },
      { { name = "saw", behavior = "melody", instrument = "saw", engine = 2, color = 5 }, 1, "sound", "setup", 5 })
equal("a row that has a voice takes none", R.add(st, { 5, "keys", "sine" }), {})
R.add(st, { 7, "keys", "saw" })
equal("⛔ ... a second on the same instrument takes the first number free", st.voices[7].name, "saw_2")
R.set_instrument(st, { 7, "square" })
equal("⛔ a name it was given goes with a new instrument, so the right column names what it's on",
      st.voices[7].name, "square")
R.set_behavior(st, { 5, "harmony" })
R.set_instrument(st, { 5, "sine" })
equal("... and one the behavior moved it off of, with the first number free", st.voices[5].name, "sine")
R.rename(st, { 7, "bass" })
R.set_instrument(st, { 7, "fm" })
equal("⛔ a name typed stays", st.voices[7].name, "bass")
R.remove(st, { 7 })
R.set_behavior(st, { 5, "melody" })
equal("⛔ a sequencer voice takes the first kit free, of four", (function()
  local s = seeded()
  for r = 4, 6 do R.add(s, { r, "sequencer", "kit" }) end
  return { engines(s), s.voices[4].name, s.voices[6].name }
end)(), { { 1, 1, 1, 2, 3, 4, 0, 0 }, "kit", "kit_3" })
equal("⛔ a behavior with no room warns, and adds nothing: a fifth sequencer voice", (function()
  local s = seeded()
  for r = 4, 6 do R.add(s, { r, "sequencer", "kit" }) end
  return { R.add(s, { 7, "sequencer", "kit" }), s.voices[7] == nil }
end)(), { { { "err", "warn", { "u_voices", "too-many-sequencer" } } }, true })
equal("an instrument the behavior can't play on fails", R.add(st, { 6, "keys", "kit" }),
      { { "err", "fail", { "u_voices", "bad-instrument" } } })
equal("a behavior it doesn't know fails", R.add(st, { 6, "dance", "fm" }),
      { { "err", "fail", { "u_voices", "bad-behavior" } } })
equal("a row off the eight does nothing", R.right(st, 9), {})

print("\n--- aux, and Setup ---")
st = seeded()
R.left(st, 2)
equal("⛔ aux: the songs page, from anywhere", { page(R.aux(st)), st.row }, { "songs", 0 })
equal("⛔ aux again: back where it was", { page(R.aux(st)), st.kind, st.row }, { "harmony", "voice", 2 })
equal("⛔ Setup: the diagnostics page, the same way", page(R.setup(st)), "diag")
equal("⛔ Setup again: back where it was", { page(R.setup(st)), st.row }, { "harmony", 2 })
R.aux(st)
R.setup(st)
equal("⛔ opened over each other, each closes back to what it opened over: diag to songs, songs to the voice",
      { page(R.setup(st)), page(R.aux(st)), st.row }, { "songs", "harmony", 2 })
R.aux(st)
R.remove(st, { 2 })
equal("⛔ a voice that went while they were open comes back as the performance page", page(R.aux(st)), "perform")

print("\n--- PLAY ---")
st = seeded()
R.left(st, 1)
equal("⛔ PLAY: the performance page, from a voice's page", { page(R.start(st)), st.kind }, { "perform", "perform" })
R.right(st, 1)
equal("⛔ ... and its setup page", page(R.start(st)), "perform")
R.aux(st)
equal("⛔ not from the songs page", { R.start(st), st.kind }, { {}, "songs" })
R.aux(st)
R.setup(st)
equal("⛔ nor the diagnostics", { R.start(st), st.kind }, { {}, "diag" })
R.setup(st)

print("\n--- the engines ---")
st = seeded()
out = R.add(st, { 5, "melody", "sine" })
equal("⛔ each line of each engine is told its voice's instrument: row 3 the first melody's, row 5 the second's",
      { table.unpack(of(out, "engine"), 1, 4) },
      { { "engine", "assign", { 1, "h", "strings" } }, { "engine", "assign", { 1, "m", "fm" } },
        { "engine", "assign", { 2, "h", "off" } }, { "engine", "assign", { 2, "m", "sine" } } })
equal("⛔ a voice's page says which engine it is in", of(R.left(st, 5), "engine")[1],
      { "engine", "active", { 2 } })
equal("... a keys voice in none", (function()
  local s = seeded()
  R.add(s, { 4, "keys", "sine" })
  return of(R.left(s, 4), "engine")[1]
end)(), { "engine", "active", { 0 } })
equal("⛔ u_perform is told the row on show and each row's engine, a sequencer voice's kit's too",
      of(R.left(st, 3), "perform")[1], { "perform", "rows", { 3, 1, 1, 1, 0, 2, 0, 0, 0 } })
equal("⛔ the nanoKEY plays a hardware voice's instrument, unsaved: instrument, to c_synth", of(R.left(st, 2), "synth")[1],
      { "synth", "instrument", { "strings" } })
R.set_instrument(st, { 5, "saw" })
equal("... and is left on the last for one that's no hardware", of(R.left(st, 5), "synth"), {})

print("\n--- too many, and the phone's voice page ---")
st = seeded()
R.add(st, { 4, "keys", "sine" })
R.add(st, { 5, "keys", "saw" })
R.add(st, { 6, "keys", "square" })
equal("a second harmony voice is fine, on an engine of its own", { #of(R.set_behavior(st, { 4, "harmony" }), "save"),
      st.voices[4].engine }, { 1, 2 })
equal("⛔ so is a third, and any number of them: there are as many engines as rows (Brendan, 2026-11-28)",
      { #of(R.set_behavior(st, { 5, "harmony" }), "save"), st.voices[5].engine }, { 1, 3 })
equal("⛔ ... each line of them told its instrument", of(R.set_instrument(st, { 5, "square" }), "engine")[5],
      { "engine", "assign", { 3, "h", "square" } })
R.remove(st, { 4 })
equal("⛔ an engine let go is the next one taken", (function()
  R.add(st, { 7, "harmony", "sine" })
  return st.voices[7].engine
end)(), 2)
equal("⛔ a voice made keys plays no line", (function()
  R.set_behavior(st, { 7, "keys" })
  return { st.voices[7].engine, of(R.left(st, 7), "engine")[1] }
end)(), { nil, { "engine", "active", { 0 } } })
equal("⛔ a fifth sequencer voice warns, and changes nothing", (function()
  local s = seeded()
  for r = 4, 6 do R.add(s, { r, "sequencer", "kit" }) end
  R.add(s, { 7, "keys", "sine" })
  return { R.set_behavior(s, { 7, "sequencer" }), s.voices[7].behavior }
end)(), { { { "err", "warn", { "u_voices", "too-many-sequencer" } } }, "keys" })
st = seeded()
R.add(st, { 4, "keys", "sine" })
equal("as many keys voices as there are rows", #of(R.set_behavior(st, { 4, "keys" }), "save"), 0)
out = R.set_behavior(st, { 3, "keys" })
equal("⛔ a behavior that can play on its instrument keeps it", { st.voices[3].instrument, #of(out, "save") }, { "fm", 1 })
equal("⛔ a behavior that can't takes the first one free", (function()
  local s = seeded()
  R.set_behavior(s, { 1, "keys" })
  return s.voices[1].instrument
end)(), "sine")
equal("a behavior it doesn't know fails", R.set_behavior(st, { 3, "dance" }),
      { { "err", "fail", { "u_voices", "bad-behavior" } } })
equal("⛔ the page follows, if it's on this voice", (function()
  local s = seeded()
  R.left(s, 3)
  return page(R.set_behavior(s, { 3, "keys" }))
end)(), "keys")
equal("⛔ an instrument: the song holds it", { #of(R.set_instrument(st, { 2, "saw" }), "save"), st.voices[2].instrument },
      { 1, "saw" })
equal("one the behavior can't play on fails", R.set_instrument(st, { 1, "fm" }),
      { { "err", "fail", { "u_voices", "bad-instrument" } } })
equal("⛔ a name: lowercase, one symbol, as long as a song's", (function()
  R.rename(st, { 3, "My", "Lead", "Line", "With", "Far", "Too", "Many" })
  return st.voices[3].name
end)(), "my_lead_line_wit")
equal("the same name again changes nothing", R.rename(st, { 3, "my_lead_line_wit" }), {})
out = R.remove(st, { 4 })
equal("a voice removed: the song holds that", { st.voices[4], #of(out, "save") }, { nil, 1 })
R.left(st, 3)
equal("⛔ ... on show, back to the performance page", page(R.remove(st, { 3 })), "perform")

print("\n--- the page across a power cycle ---")
st = R.new()
equal("⛔ a voice's page before the song is read waits: the auto file comes first", R.restore_page(st, { "voice", 2 }), {})
equal("⛔ ... and comes up when its voices do", { page(R.restore(st, {})), st.kind, st.row }, { "harmony", "voice", 2 })
st = R.new()
R.restore_page(st, { "setup", 7 })
equal("... unless the song holds no such voice", { page(R.restore(st, {})), st.kind }, { "perform", "perform" })
st = seeded()
equal("a page of its own comes straight back", page(R.restore_page(st, { "songs", 0 })), "songs")
equal("one it doesn't know is nothing", R.restore_page(st, { "compose", 0 }), {})
st = seeded()
R.left(st, 3)
equal("⛔ a song with no such row: off that page, to the performance page", page(R.restore(st, { "a", "keys", "fm" })),
      "perform")

print("\n--- a section's voices ---")
st = seeded()
R.left(st, 3)
local same = R.line(st)
equal("⛔ a section starting on the same voices says nothing: they come at every section's start",
      R.restore(st, same), {})
local differ = { table.unpack(same) }
differ[8] = "sine"
out = R.restore(st, differ)
equal("⛔ voices that differ are assigned and the rows told, and the page stays as it is: nothing it hangs on "
      .. "changed", { #of(out, "engine"), #of(out, "sound"), #of(out, "perform"), page(out), #of(out, "save") },
      { 2 * R.ENGINES, 1, 1, nil, 0 })
differ[12] = "keys"
equal("⛔ ... and the page follows when its own voice's behavior does", page(R.restore(st, differ)), "keys")
st = seeded()
out = R.restore(st, {})
equal("⛔ a section with none is seeded and saved so, though its voices are the ones already playing",
      { #out, out[1][1] }, { 1, "seed" })

print("\n--- a section with no voices ---")
st = seeded()
R.left(st, 2)
local none = {}
for i = 1, 24 do none[i] = "-" end
out = R.restore(st, none)
equal("⛔ a line that names no voice leaves none, and is no seed: a new song's blank section",
      { next(st.voices), #of(out, "seed"), page(out) }, { nil, 0, "perform" })
equal("... the same again says nothing", R.restore(st, none), {})
st = seeded()
for r = 1, 3 do R.remove(st, { r }) end
local line = R.line(st)
equal("⛔ the last voice removed stays removed when the section starts again",
      { table.concat(line, " "), next((function() R.restore(st, line) return st.voices end)()) },
      { string.rep("- - - 0 0", 8, " "), nil })

print("\n--- a voice moved ---")
-- Held on the phone's rails and dragged to another row (Brendan, 2026-11-28: "just as with songs and
-- sections"): the rows between close up behind it, and all that is kept a row goes with it.
st = seeded()
R.left(st, 2)
out = R.move(st, { 2, 5 })
local function names(s)
  local t = {}
  for r = 1, R.ROWS do t[r] = s.voices[r] and s.voices[r].name or "-" end
  return table.concat(t, " ")
end
equal("⛔ move 2 5: the chords to row 5, the rows between closing up behind it", names(st),
      "drums melody - - chords - - -")
equal("⛔ ... u_sound and u_perform told first, then u_song, then the section's voices saved",
      { out[1], out[2], out[3], out[4][1], out[4][2] },
      { { "sound", "move", { 2, 5 } }, { "perform", "move", { 2, 5 } }, { "save", "rows", { 2, 5 } }, "save", "voices" })
equal("⛔ ... each keeps its engine, so nothing is assigned: they play on as they were",
      { #of(out, "engine"), st.voices[5].engine, st.voices[2].engine }, { 0, 1, 1 })
equal("⛔ ... the page on show was the chords', and follows them", { st.kind, st.row, of(out, "page")[1] },
      { "voice", 5, { "page", "page", { "voice", 5 } } })
equal("⛔ ... and the rows told last, where u_sound and u_perform have them now", of(out, "perform")[2],
      { "perform", "rows", { 5, 1, 1, 0, 0, 1, 0, 0, 0 } })
equal("⛔ up the list the same way: move 5 1", (function()
  R.move(st, { 5, 1 })
  return { names(st), st.row }
end)(), { "chords drums melody - - - - -", 1 })
equal("⛔ a page of its own stays up, and its way back follows the voice", (function()
  R.aux(st)
  local o = R.move(st, { 1, 3 })
  return { st.kind, #of(o, "page"), page(R.aux(st)), st.row }
end)(), { "songs", 0, "harmony", 3 })
equal("from a row with no voice, nothing", R.move(st, { 6, 2 }), {})
equal("to the same row, nothing", R.move(st, { 3, 3 }), {})
equal("off the eight, nothing", { R.move(st, { 3, 9 }), R.move(st, { 0, 3 }) }, { {}, {} })
equal("⛔ a section starting again on the moved voices says nothing: they are what it holds",
      R.restore(st, R.line(st)), {})

print("\n--- the sequencer voices, for c_steps ---")
-- A kit with no sequencer voice plays nothing, and a sequencer voice gone or made throws its kit's
-- pattern away (Brendan, 2026-11-26): each c_steps hears voiced, its voice's row, when that changes,
-- and clear when its voice goes or comes.
local function drums(out) return of(out, "drums") end
st = R.new()
equal("⛔ the first section: each c_steps told its voice's row, the first's row 1, the others' none",
      drums(R.restore(st, {})), { { "drums", "voiced", { 1, 1 } }, { "drums", "voiced", { 2, 0 } },
                                  { "drums", "voiced", { 3, 0 } }, { "drums", "voiced", { 4, 0 } } })
equal("⛔ one with none: the first told it has none, and nothing cleared, since starting a section loses nothing",
      drums(R.restore(st, none)), { { "drums", "voiced", { 1, 0 } } })
equal("... and the same again says nothing", drums(R.restore(st, none)), {})
st = seeded()
equal("⛔ the sequencer voice removed: its c_steps told there is none, and to clear its pattern",
      drums(R.remove(st, { 1 })), { { "drums", "voiced", { 1, 0 } }, { "drums", "clear", { 1 } } })
equal("⛔ ... and added back: told its row, and cleared, so it starts from nothing whatever the kit held; "
      .. "its setup page on show, the page is its kit's",
      drums(R.add(st, { 5, "sequencer", "kit" })),
      { { "drums", "voiced", { 1, 5 } }, { "drums", "clear", { 1 } }, { "drums", "active", { 1 } } })
equal("another voice removed: nothing for c_steps", drums(R.remove(st, { 2 })), {})
equal("nor a sequencer voice renamed", drums(R.rename(st, { 5, "kick", "snare" })), {})
equal("⛔ the sequencer voice made another behavior: told there is none, and to clear",
      drums(R.set_behavior(st, { 5, "keys" })), { { "drums", "voiced", { 1, 0 } }, { "drums", "clear", { 1 } } })
equal("⛔ ... and a voice made a sequencer: told its row, and cleared", drums(R.set_behavior(st, { 3, "sequencer" })),
      { { "drums", "voiced", { 1, 3 } }, { "drums", "clear", { 1 } } })
equal("⛔ a second sequencer voice: the second c_steps told its row, and cleared",
      drums(R.add(st, { 6, "sequencer", "kit" })),
      { { "drums", "voiced", { 2, 6 } }, { "drums", "clear", { 2 } }, { "drums", "active", { 2 } } })
equal("⛔ a sequencer voice's page on show: its kit's; another voice's leaves it",
      { drums(R.left(st, 3)), drums(R.left(st, 6)), drums(R.left(st, 4)) },
      { { { "drums", "active", { 1 } } }, { { "drums", "active", { 2 } } }, {} })
equal("⛔ a sequencer voice moved: its c_steps told its new row, so it keeps that row's knobs, and the "
      .. "first's, whose row closed up behind it",
      drums(R.move(st, { 6, 2 })), { { "drums", "voiced", { 1, 4 } }, { "drums", "voiced", { 2, 2 } } })
equal("⛔ ... and removed: told there is none, and its pattern cleared, the first's left alone",
      drums(R.remove(st, { 2 })), { { "drums", "voiced", { 2, 0 } }, { "drums", "clear", { 2 } } })
equal("⛔ a section starting with another kit on show: the page follows it", (function()
  local s = seeded()
  R.add(s, { 4, "sequencer", "kit" })
  R.left(s, 4)
  local swapped = R.line(s)
  swapped[4], swapped[16] = 2, 1
  return drums(R.restore(s, swapped))
end)(), { { "drums", "voiced", { 1, 4 } }, { "drums", "voiced", { 2, 1 } }, { "drums", "active", { 1 } } })
equal("a behavior it doesn't know, on the sequencer voice: refused, and nothing cleared", drums(R.set_behavior(st, { 3, "dance" })), {})

-- The sequencer's behavior was drums until Brendan renamed it (2026-11-29): a section saved before,
-- and a phone not yet reinstalled, still say drums.
local old = { "beat", "drums", "kit", 0 }
for _ = 2, 8 do for _, x in ipairs({ "-", "-", "-", 0 }) do old[#old + 1] = x end end
st = R.new()
R.restore(st, old)
R.left(st, 1)
equal("⛔ a section saved with a sequencer voice: a sequencer, saved so, its page still the map's drums page, "
      .. "on the first kit", { st.voices[1] and st.voices[1].behavior, R.line(st)[2], R.page_name(st), st.voices[1].engine },
      { "sequencer", "sequencer", "drums", 1 })
st = seeded()
R.remove(st, { 1 })
R.add(st, { 5, "drums", "kit" })
R.set_behavior(st, { 3, "drums" })
equal("⛔ an old phone's add and behavior with drums: sequencers, each on a kit of its own",
      { st.voices[5] and st.voices[5].behavior, st.voices[3].behavior, st.voices[5].engine, st.voices[3].engine },
      { "sequencer", "sequencer", 1, 2 })

print("\n--- what the surfaces show ---")
st = seeded()
R.right(st, 2)
equal("g_grid: the row on show, the kind, each row's behavior, then each row's color",
      { table.unpack(R.grid(st), 1, 18) },
      { 2, "setup", "sequencer", "harmony", "melody", "-", "-", "-", "-", "-", 1, 2, 3, 4, 5, 6, 7, 8 })
local ph = R.phone(st)
equal("the phone: the page's name, kind and row, then the voices, three atoms each, then each row's color: 35",
      { #ph, ph[1], ph[2], ph[3], ph[4], ph[8], ph[28], ph[35] }, { 35, "sound", "setup", 2, "drums", "harmony", 1, 8 })
equal("⛔ every field of it writes as many atoms as it says, so each is where the app is told",
      { T.fields(R.PHONE_FIELDS, st), R.PHONE, R.PHONE_AT.voice, R.PHONE_AT.color }, { {}, 35, 4, 28 })

print("\n--- a voice's color ---")
-- Its own, wherever it moves (Brendan, 2026-11-29: "they should keep their assigned colors").
local function colors(st)
  local a = {}
  for r = 1, R.ROWS do a[r] = st.voices[r] and st.voices[r].color or 0 end
  return a
end
st = seeded()
R.move(st, { 1, 4 })
equal("⛔ a voice moved keeps its color, and so do the rows that close up behind it", colors(st),
      { 2, 3, 0, 1, 0, 0, 0, 0 })
equal("⛔ ... saved with them, five atoms a row", { table.unpack(R.line(st), 1, 20) },
      { "chords", "harmony", "strings", 1, 2, "melody", "melody", "fm", 1, 3, "-", "-", "-", 0, 0,
        "drums", "sequencer", "kit", 1, 1 })
equal("⛔ a row with none shows the color a voice made there would take: its own, or the first no voice has",
      { R.colors(st)[3], R.colors(st)[5], R.grid(st)[13], R.phone(st)[R.PHONE_AT.color + 2] }, { 4, 5, 4, 4 })
R.add(st, { 3, "keys", "sine" })
equal("⛔ ... and a voice added there takes it", st.voices[3].color, 4)
R.set_behavior(st, { 3, "melody" })
R.set_instrument(st, { 3, "saw" })
equal("⛔ a voice keeps its color through a new behavior and instrument", st.voices[3].color, 4)
local kept = R.line(st)
local again = R.new()
R.restore(again, kept)
equal("⛔ a section starting restores each voice's color", colors(again), colors(st))
local old = { "drums", "sequencer", "kit", 1, "chords", "harmony", "strings", 1, "melody", "melody", "fm", 1 }
for _ = 4, R.ROWS do old[#old + 1] = "-"; old[#old + 1] = "-"; old[#old + 1] = "-"; old[#old + 1] = 0 end
again = R.new()
R.restore(again, old)
equal("⛔ a section saved before voices kept their colors, four atoms a row: each takes its row's",
      colors(again), { 1, 2, 3, 0, 0, 0, 0, 0 })
local twice = R.line(seeded())
twice[5] = 2
again = R.new()
R.restore(again, twice)
equal("⛔ two voices saved with one color: the later takes another, its row's taken, the first free",
      colors(again), { 2, 1, 3, 0, 0, 0, 0, 0 })

print("\n--- the Pd face ---")
local class = T.load_class(DIR .. "u_voices-lua.pd_lua", DIR)
local o = T.new(class, {})
check("an object has three inlets and eleven outlets", o.inlets == 3 and o.outlets == 11)
local at_init = T.send(o, 3, "init", {})
equal("init: the bang on outlet 8 that says it loaded", at_init[#at_init], { 8, "bang", {} })
local sent = T.send(o, 3, "restore", { "voices" })
local function sel(s, n)
  local r = {}
  for _, m in ipairs(s) do if m[1] == n then r[#r + 1] = m[2] end end
  return r
end
equal("⛔ a song's voices: outlet 1 the page, 2 the grid, 3 the seed, 4 the engines, 6 the phone, 9 u_perform",
      { sel(sent, 1), sel(sent, 2)[1], sel(sent, 3), sel(sent, 4)[1], sel(sent, 6)[1], sel(sent, 9) },
      { { "perform" }, "voices", { "seed", "page" }, "assign", "voices", { "rows" } })
local moved = T.send(o, 2, "move", { 2, 5 })
local function at(sent, n) local t = {} for _, e in ipairs(sent) do if e[1] == n then t[#t + 1] = e end end return t end
equal("⛔ move on inlet 2: outlet 10 hears move before rows, outlet 9 the same, outlet 3 put rows",
      { at(moved, 10)[1], at(moved, 10)[2][2], at(moved, 9)[1], at(moved, 3)[1] },
      { { 10, "move", { 2, 5 } }, "rows", { 9, "move", { 2, 5 } }, { 3, "rows", { 2, 5 } } })
T.send(o, 2, "move", { 5, 2 })
sent = T.send(o, 1, "left-1", { 1 })
equal("u_map's left-1: its page on outlet 1, and the grid and the phone hear it", { sel(sent, 1), sel(sent, 2), sel(sent, 6) },
      { { "drums" }, { "voices" }, { "voices" } })
equal("⛔ a release does nothing", T.send(o, 1, "left-1", { 0 }), {})
equal("... and one it doesn't know is bad-selector, on outlet 7", T.send(o, 1, "left-9", { 1 }),
      { { 7, "fail", { "u_voices", "bad-selector" } } })
sent = T.send(o, 2, "left", { 1 })
equal("the phone's left 1, the lit one: back to the performance page", sel(sent, 1), { "perform" })
sent = T.send(o, 2, "remove", { 1 })
equal("⛔ the sequencer voice removed: voiced 1 0 and clear 1 on outlet 11, for c_steps", (function()
  local r = {}
  for _, m in ipairs(sent) do if m[1] == 11 then r[#r + 1] = { m[2], m[3] } end end
  return r
end)(), { { "voiced", { 1, 0 } }, { "clear", { 1 } } })
sent = T.send(o, 3, "restore", { "page", "voice", 2 })
equal("restore page on inlet 3", sel(sent, 1), { "harmony" })
equal("a key not its own is nothing", T.send(o, 3, "restore", { "tempo", 120 }), {})

print("\n--- the phone's tabs, and a behavior left and gone back to (Brendan, 2026-11-29) ---")
st = seeded()
R.add(st, { 4, "harmony", "sine" })
equal("⛔ show <row> voice: its behavior's page", { page(R.phone_cmds.show(st, { 4, "voice" })), st.kind, st.row },
      { "harmony", "voice", 4 })
equal("⛔ ... again, nothing: a tab never closes the screen", R.phone_cmds.show(st, { 4, "voice" }), {})
equal("show <row> setup: its setup", { page(R.phone_cmds.show(st, { 4, "setup" })), st.kind }, { "sound", "setup" })
equal("a row with no voice, or another kind: nothing",
      { R.phone_cmds.show(st, { 6, "voice" }), R.phone_cmds.show(st, { 4, "perform" }), st.kind }, { {}, {}, "setup" })
equal("the seed's harmony voice on engine 1, this one on 2", { st.voices[2].engine, st.voices[4].engine }, { 1, 2 })
R.set_behavior(st, { 4, "melody" })
R.add(st, { 5, "harmony", "saw" })
equal("⛔ a new harmony voice passes over the engine row 4 left", st.voices[5].engine, 3)
out = R.set_behavior(st, { 4, "harmony" })
local told
for _, e in ipairs(of(out, "engine")) do if e[3][1] == 2 and e[3][2] == "h" then told = e[3][3] end end
equal("⛔ back on harmony, row 4 takes the engine it left, as it left it, its line told the instrument again",
      { st.voices[4].engine, told }, { 2, "sine" })
R.set_behavior(st, { 5, "melody" })
R.remove(st, { 4 })
R.set_behavior(st, { 5, "harmony" })
equal("⛔ its own engine even with a lower one free", st.voices[5].engine, 3)
R.set_behavior(st, { 5, "melody" })
R.restore(st, R.line(st))
R.set_behavior(st, { 5, "harmony" })
equal("⛔ ... and after a section starts with it, the same voice", st.voices[5].engine, 3)
R.set_behavior(st, { 5, "melody" })
local line = R.line(st)
line[5 * 4 + 1] = "another"
R.restore(st, line)
R.set_behavior(st, { 5, "harmony" })
equal("⛔ another voice on the row: the first free", st.voices[5].engine, 2)

os.exit(T.report() == 0)
