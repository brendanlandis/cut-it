-- A song's patches and the page on show, without Pd: "Cut It/u_patches.lua", and the Pd face that
-- carries it, "Cut It/u_patches-lua.pd_lua", loaded through lib_test's stand-in for pdlua. The patches
-- gate runs this before its Pd half (test/gate/scratch-gates.py); by hand, from the repo root:
--
--   lua test/gate/lua/u_patches_test.lua [-v]
--
-- What the map, the grid and the engines do with these answers is patches-assert.py's and
-- display-assert.py's, on a running copy of the instrument. ref/component/patches.md.

local T = dofile("test/gate/lua/lib_test.lua")
local DIR = "Cut It/"
local R = dofile(DIR .. "u_patches.lua")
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
-- The assignments an answer makes, each <engine> <line> <instrument or off>.
local function assigns(out)
  local r = {}
  for _, e in ipairs(of(out, "engine")) do if e[2] == "assign" then r[#r + 1] = e[3] end end
  return r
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

print("\n--- a section's patches, the first to come ---")
local st = R.new()
equal("before anything: the performance page, no patch", { st.kind, st.row, R.page_name(st), R.grid(st)[3] },
      { "perform", 0, "perform", "-" })
local out = R.restore(st, {})
equal("⛔ a song with none is seeded: its old drum page and the generator's two lines",
      { st.patches[1], st.patches[2], st.patches[3], st.patches[4] },
      { { name = "drums", behavior = "sequencer", instrument = "sampler", engine = 1, color = 1 },
        { name = "chords", behavior = "harmony", instrument = "strings", engine = 1, color = 2 },
        { name = "melody", behavior = "melody", instrument = "fm", engine = 1, color = 3 } })
equal("⛔ ... and saved so, first, as a seed, five atoms a row with its engine and color: no change to the song",
      out[1], { "seed", "seed", { "drums", "sequencer", "sampler", 1, 1, "chords", "harmony", "strings", 1, 2,
        "melody", "melody", "fm", 1, 3, "-", "-", "-", 0, 0, "-", "-", "-", 0, 0, "-", "-", "-", 0, 0,
        "-", "-", "-", 0, 0, "-", "-", "-", 0, 0 } })
equal("... and says the page, which is the performance page's", page(out), "perform")
local line = R.line(st)
local other = R.new()
out = R.restore(other, line)
equal("⛔ restoring what it holds: the same patches, and no seed and no save", { other.patches, #of(out, "seed"),
      #of(out, "save") }, { st.patches, 0, 0 })
equal("a row with a behavior or instrument it doesn't know is no patch", (function()
  local s = R.new()
  R.restore(s, { "a", "organ", "fm", "b", "keys", "fm" })
  return { s.patches[1], s.patches[2].name }
end)(), { nil, "b" })
local function engines(s)
  local t = {}
  for r = 1, R.ROWS do t[r] = s.patches[r] and s.patches[r].engine or 0 end
  return t
end
equal("⛔ a section saved before a patch kept its engine, three atoms a row: each line's patches take them by row "
      .. "order, as they had them", (function()
  local s = R.new()
  R.restore(s, { "a", "harmony", "sine", "b", "melody", "fm", "c", "harmony", "saw", "d", "keys", "fm",
                 "-", "-", "-", "-", "-", "-", "-", "-", "-", "-", "-", "-" })
  return engines(s)
end)(), { 1, 1, 2, 0, 0, 0, 0, 0 })
local kept = { "a", "harmony", "sine", 3, "b", "harmony", "saw", 1, "c", "melody", "fm", 5, "d", "sequencer", "kit", 4 }
for _ = 5, 8 do for _, x in ipairs({ "-", "-", "-", 0 }) do kept[#kept + 1] = x end end
equal("⛔ one saved since keeps them, a sequencer patch its engine's", (function()
  local s = R.new()
  R.restore(s, kept)
  return engines(s)
end)(), { 3, 1, 5, 4, 0, 0, 0, 0 })
equal("⛔ two patches of a line on one engine: the later row takes the first free", (function()
  local s = R.new()
  local dup = { table.unpack(kept) }
  dup[8] = 3
  R.restore(s, dup)
  return engines(s)
end)(), { 3, 1, 5, 4, 0, 0, 0, 0 })

print("\n--- the left button ---")
st = seeded()
out = R.left(st, 1)
equal("⛔ a patch's left button: its page, its behavior's name on the mode bus", { page(out), st.kind, st.row },
      { "drums", "behavior", 1 })
equal("... and the last power-off's page is saved as this one", of(out, "page")[1], { "page", "page", { "behavior", 1 } })
equal("another's, harmony", page(R.left(st, 2)), "harmony")
equal("⛔ the lit one again: back to the performance page", { page(R.left(st, 2)), st.kind, st.row },
      { "perform", "perform", 0 })
equal("⛔ a row with no patch does nothing", { R.left(st, 5), st.kind }, { {}, "perform" })

print("\n--- the right button ---")
st = seeded()
equal("⛔ a patch's right button: its setup page, sound", { page(R.right(st, 2)), st.kind, st.row },
      { "sound", "setup", 2 })
equal("⛔ the lit one again: back to the performance page", { page(R.right(st, 2)), st.kind },
      { "perform", "perform" })
R.left(st, 2)
equal("from its left page, its right button goes across", { page(R.right(st, 2)), st.kind }, { "sound", "setup" })
out = R.right(st, 5)
equal("⛔ an unused row's: its setup page and no patch yet, so nothing for the section to hold",
      { st.patches[5], page(out), st.kind, st.row, #of(out, "save") }, { nil, "sound", "setup", 5, 0 })
equal("⛔ ... a section starting again on the same patches leaves it up", { R.restore(st, R.line(st)), st.kind, st.row },
      { {}, "setup", 5 })
equal("⛔ ... and the button again leaves it, no patch made", { page(R.right(st, 5)), st.patches[5] }, { "perform" })

print("\n--- sequencer (notes): a c_melody engine of its own ---")
-- What the engines are told, as "e line instrument".
local function told(out)
  local t = {}
  for _, a in ipairs(assigns(out)) do t[#t + 1] = table.concat(a, " ") end
  return t
end
st = seeded()
out = R.add(st, { 5, "notes", "fm" })
equal("⛔ a notes patch beside the seed's harmony and melody on engine 1 takes engine 2, its notes line alone on it",
      { st.patches[5].engine, told(out) }, { 2, { "2 n fm" } })
local rows = of(out, "sound")[2][3]
equal("u_sound is told its row plays the notes line", { rows[1 + 4 * 3 + 1], rows[1 + 4 * 3 + 2], rows[1 + 4 * 3 + 3] },
      { "fm", 2, "n" })
R.add(st, { 6, "harmony", "saw" })
equal("⛔ a harmony patch after it doesn't share its engine", st.patches[6].engine, 3)
R.set_behavior(st, { 3, "notes" })
equal("⛔ the seed's melody made notes leaves the harmony's engine, and the other notes patch's",
      st.patches[3].engine, 4)
equal("⛔ a section whose notes patch shares an engine with a line takes the first free one", (function()
  local s = R.new()
  local line = { "a", "harmony", "sine", 1, 1, "b", "notes", "fm", 1, 2 }
  for _ = 3, R.ROWS do for _, x in ipairs({ "-", "-", "-", 0, 0 }) do line[#line + 1] = x end end
  R.restore(s, line)
  return { s.patches[1].engine, s.patches[2].engine }
end)(), { 1, 2 })

print("\n--- a patch added ---")
st = seeded()
R.right(st, 5)
out = R.add(st, { 5, "melody", "saw" })
equal("⛔ add: the patch as the phone chose it, named for what it plays on; the section holds it, and its setup "
      .. "page shows", { st.patches[5], #of(out, "save"), page(out), st.kind, st.row },
      { { name = "saw", behavior = "melody", instrument = "saw", engine = 2, color = 5 }, 1, "sound", "setup", 5 })
equal("a row that has a patch takes none", R.add(st, { 5, "keys", "sine" }), {})
R.add(st, { 7, "keys", "saw" })
equal("⛔ ... a second on the same instrument takes the first number free", st.patches[7].name, "saw_2")
R.set_instrument(st, { 7, "square" })
equal("⛔ a name it was given goes with a new instrument, so the right column names what it's on",
      st.patches[7].name, "square")
R.set_behavior(st, { 5, "harmony" })
R.set_instrument(st, { 5, "sine" })
equal("... and one the behavior moved it off of, with the first number free", st.patches[5].name, "sine")
R.rename(st, { 7, "bass" })
R.set_instrument(st, { 7, "fm" })
equal("⛔ a name typed stays", st.patches[7].name, "bass")
R.remove(st, { 7 })
R.set_behavior(st, { 5, "melody" })
equal("⛔ a sequencer patch takes the first engine free, of four", (function()
  local s = seeded()
  for r = 4, 6 do R.add(s, { r, "sequencer", "sampler" }) end
  return { engines(s), s.patches[4].name, s.patches[6].name }
end)(), { { 1, 1, 1, 2, 3, 4, 0, 0 }, "sampler", "sampler_3" })
equal("⛔ a behavior with no room warns, and adds nothing: a fifth sequencer patch", (function()
  local s = seeded()
  for r = 4, 6 do R.add(s, { r, "sequencer", "sampler" }) end
  return { R.add(s, { 7, "sequencer", "sampler" }), s.patches[7] == nil }
end)(), { { { "err", "warn", { "u_patches", "too-many-sequencer" } } }, true })

equal("an instrument the behavior can't play on fails", R.add(st, { 6, "keys", "sampler" }),
      { { "err", "fail", { "u_patches", "bad-instrument" } } })
equal("a behavior it doesn't know fails", R.add(st, { 6, "dance", "fm" }),
      { { "err", "fail", { "u_patches", "bad-behavior" } } })
equal("a row off the eight does nothing", R.right(st, 9), {})

print("\n--- aux, and Setup ---")
st = seeded()
R.left(st, 2)
equal("⛔ aux: the songs page, from anywhere", { page(R.aux(st)), st.row }, { "songs", 0 })
equal("⛔ aux again: back where it was", { page(R.aux(st)), st.kind, st.row }, { "harmony", "behavior", 2 })
equal("⛔ Setup: the diagnostics page, the same way", page(R.setup(st)), "diag")
equal("⛔ Setup again: back where it was", { page(R.setup(st)), st.row }, { "harmony", 2 })
R.aux(st)
R.setup(st)
equal("⛔ opened over each other, each closes back to what it opened over: diag to songs, songs to the patch",
      { page(R.setup(st)), page(R.aux(st)), st.row }, { "songs", "harmony", 2 })
R.aux(st)
R.remove(st, { 2 })
equal("⛔ a patch that went while they were open comes back as the performance page", page(R.aux(st)), "perform")

print("\n--- PLAY ---")
st = seeded()
R.left(st, 1)
equal("⛔ PLAY: the performance page, from a patch's page", { page(R.start(st)), st.kind }, { "perform", "perform" })
R.right(st, 1)
equal("⛔ ... and its setup page", page(R.start(st)), "perform")
R.aux(st)
equal("⛔ not from the songs page", { R.start(st), st.kind }, { {}, "songs" })
R.aux(st)
R.setup(st)
equal("⛔ nor the diagnostics", { R.start(st), st.kind }, { {}, "diag" })
R.setup(st)

print("\n--- the engines ---")
st = R.new()
out = R.restore(st, {})
equal("⛔ the first patches tell each line of each engine its patch's instrument, or off: the seed's harmony and "
      .. "melody on engine 1", { #assigns(out), table.unpack(assigns(out), 1, 4) },
      { 3 * R.ENGINES, { 1, "h", "strings" }, { 1, "m", "fm" }, { 1, "n", "off" }, { 2, "h", "off" } })
out = R.add(st, { 5, "melody", "sine" })
equal("⛔ after that, only a line whose instrument changed is told: each goes to all eight engines, on a section's "
      .. "downbeat", assigns(out), { { 2, "m", "sine" } })
equal("⛔ a patch's page says which engine it is in", of(R.left(st, 5), "engine")[1],
      { "engine", "active", { 2 } })
equal("... a keys patch in none", (function()
  local s = seeded()
  R.add(s, { 4, "keys", "sine" })
  return of(R.left(s, 4), "engine")[1]
end)(), { "engine", "active", { 0 } })
equal("⛔ u_perform is told the row on show and each row's engine, a sequencer patch's too",
      of(R.left(st, 3), "perform")[1], { "perform", "rows", { 3, 1, 1, 1, 0, 2, 0, 0, 0 } })
equal("⛔ the nanoKEY plays a hardware patch's instrument, unsaved: instrument, to c_synth", of(R.left(st, 2), "synth")[1],
      { "synth", "instrument", { "strings" } })
R.set_instrument(st, { 5, "saw" })
equal("... and is left on the last for one that's no hardware", of(R.left(st, 5), "synth"), {})

print("\n--- too many, and the phone's patch page ---")
st = seeded()
R.add(st, { 4, "keys", "sine" })
R.add(st, { 5, "keys", "saw" })
R.add(st, { 6, "keys", "square" })
equal("a second harmony patch is fine, on an engine of its own", { #of(R.set_behavior(st, { 4, "harmony" }), "save"),
      st.patches[4].engine }, { 1, 2 })
equal("⛔ so is a third, and any number of them: there are as many engines as rows (Brendan, 2026-11-28)",
      { #of(R.set_behavior(st, { 5, "harmony" }), "save"), st.patches[5].engine }, { 1, 3 })
equal("⛔ ... its line told its new instrument, and no other anything", assigns(R.set_instrument(st, { 5, "square" })),
      { { 3, "h", "square" } })
R.remove(st, { 4 })
equal("⛔ an engine let go is the next one taken", (function()
  R.add(st, { 7, "harmony", "sine" })
  return st.patches[7].engine
end)(), 2)
equal("⛔ a patch made keys plays no line", (function()
  R.set_behavior(st, { 7, "keys" })
  return { st.patches[7].engine, of(R.left(st, 7), "engine")[1] }
end)(), { nil, { "engine", "active", { 0 } } })
equal("⛔ a fifth sequencer patch warns, and changes nothing", (function()
  local s = seeded()
  for r = 4, 6 do R.add(s, { r, "sequencer", "sampler" }) end
  R.add(s, { 7, "keys", "sine" })
  return { R.set_behavior(s, { 7, "sequencer" }), s.patches[7].behavior }
end)(), { { { "err", "warn", { "u_patches", "too-many-sequencer" } } }, "keys" })
st = seeded()
R.add(st, { 4, "keys", "sine" })
equal("as many keys patches as there are rows", #of(R.set_behavior(st, { 4, "keys" }), "save"), 0)
out = R.set_behavior(st, { 3, "keys" })
equal("⛔ a behavior that can play on its instrument keeps it", { st.patches[3].instrument, #of(out, "save") }, { "fm", 1 })
equal("⛔ a behavior that can't takes the first one free", (function()
  local s = seeded()
  R.set_behavior(s, { 1, "keys" })
  return s.patches[1].instrument
end)(), "sine")
equal("a behavior it doesn't know fails", R.set_behavior(st, { 3, "dance" }),
      { { "err", "fail", { "u_patches", "bad-behavior" } } })
equal("⛔ the page follows, if it's on this patch", (function()
  local s = seeded()
  R.left(s, 3)
  return page(R.set_behavior(s, { 3, "keys" }))
end)(), "keys")
equal("⛔ an instrument: the song holds it", { #of(R.set_instrument(st, { 2, "saw" }), "save"), st.patches[2].instrument },
      { 1, "saw" })
equal("one the behavior can't play on fails", R.set_instrument(st, { 1, "fm" }),
      { { "err", "fail", { "u_patches", "bad-instrument" } } })
equal("⛔ a name: lowercase, one symbol, as long as a song's", (function()
  R.rename(st, { 3, "My", "Lead", "Line", "With", "Far", "Too", "Many" })
  return st.patches[3].name
end)(), "my_lead_line_wit")
equal("the same name again changes nothing", R.rename(st, { 3, "my_lead_line_wit" }), {})
equal("⛔ a name typed with spaces, one symbol from the phone: each space a _, which the phone shows as one",
      (function()
        R.rename(st, { 3, "  Soft  Pads " })
        return st.patches[3].name
      end)(), "soft_pads")
out = R.rename(st, { 3, "pads" })
equal("⛔ renamed: u_sound hears each row's name, then the rows, then the rename last, for the saved patch it plays",
      { out[#out - 2][2], out[#out - 2][3][3], out[#out - 1][2], out[#out] },
      { "names", "pads", "rows", { "sound", "rename", { 3, "pads" } } })
out = R.remove(st, { 4 })
equal("a patch removed: the song holds that", { st.patches[4], #of(out, "save") }, { nil, 1 })
R.left(st, 3)
equal("⛔ ... on show, back to the performance page", page(R.remove(st, { 3 })), "perform")

print("\n--- the page across a power cycle ---")
st = R.new()
equal("⛔ a patch's page before the song is read waits: the auto file comes first", R.restore_page(st, { "behavior", 2 }), {})
equal("⛔ ... and comes up when its patches do", { page(R.restore(st, {})), st.kind, st.row }, { "harmony", "behavior", 2 })
st = R.new()
R.restore_page(st, { "setup", 7 })
equal("... unless the song holds no such patch", { page(R.restore(st, {})), st.kind }, { "perform", "perform" })
st = seeded()
equal("a page of its own comes straight back", page(R.restore_page(st, { "songs", 0 })), "songs")
equal("one it doesn't know is nothing", R.restore_page(st, { "compose", 0 }), {})
st = seeded()
R.left(st, 3)
equal("⛔ a song with no such row: off that page, to the performance page", page(R.restore(st, { "a", "keys", "fm" })),
      "perform")

print("\n--- a section's patches ---")
st = seeded()
R.left(st, 3)
local same = R.line(st)
equal("⛔ a section starting on the same patches says nothing: they come at every section's start",
      R.restore(st, same), {})
local differ = { table.unpack(same) }
differ[8] = "sine"
out = R.restore(st, differ)
equal("⛔ patches that differ are assigned and the rows told, and the page stays as it is: nothing it hangs on "
      .. "changed", { assigns(out), #of(out, "sound"), #of(out, "perform"), page(out), #of(out, "save") },
      { { { 1, "h", "sine" } }, 2, 1, nil, 0 })
differ[12] = "keys"
equal("⛔ ... and the page follows when its own patch's behavior does", page(R.restore(st, differ)), "keys")
st = seeded()
out = R.restore(st, {})
equal("⛔ a section with none is seeded and saved so, though its patches are the ones already playing",
      { #out, out[1][1] }, { 1, "seed" })

print("\n--- a section with no patches ---")
st = seeded()
R.left(st, 2)
local none = {}
for i = 1, 24 do none[i] = "-" end
out = R.restore(st, none)
equal("⛔ a line that names no patch leaves none, and is no seed: a new song's blank section",
      { next(st.patches), #of(out, "seed"), page(out) }, { nil, 0, "perform" })
equal("... the same again says nothing", R.restore(st, none), {})
st = seeded()
for r = 1, 3 do R.remove(st, { r }) end
local line = R.line(st)
equal("⛔ the last patch removed stays removed when the section starts again",
      { table.concat(line, " "), next((function() R.restore(st, line) return st.patches end)()) },
      { string.rep("- - - 0 0", 8, " "), nil })

print("\n--- a patch moved ---")
-- Held on the phone's rails and dragged to another row (Brendan, 2026-11-28: "just as with songs and
-- sections"): the rows between close up behind it, and all that is kept a row goes with it.
st = seeded()
R.left(st, 2)
out = R.move(st, { 2, 5 })
local function names(s)
  local t = {}
  for r = 1, R.ROWS do t[r] = s.patches[r] and s.patches[r].name or "-" end
  return table.concat(t, " ")
end
equal("⛔ move 2 5: the chords to row 5, the rows between closing up behind it", names(st),
      "drums melody - - chords - - -")
equal("⛔ ... u_sound and u_perform told first, then u_song, then the section's patches saved",
      { out[1], out[2], out[3], out[4][1], out[4][2] },
      { { "sound", "move", { 2, 5 } }, { "perform", "move", { 2, 5 } }, { "save", "rows", { 2, 5 } }, "save", "patches" })
equal("⛔ ... each keeps its engine, so nothing is assigned: they play on as they were",
      { #of(out, "engine"), st.patches[5].engine, st.patches[2].engine }, { 0, 1, 1 })
equal("⛔ ... the page on show was the chords', and follows them", { st.kind, st.row, of(out, "page")[1] },
      { "behavior", 5, { "page", "page", { "behavior", 5 } } })
equal("⛔ ... and the rows told last, where u_sound and u_perform have them now", of(out, "perform")[2],
      { "perform", "rows", { 5, 1, 1, 0, 0, 1, 0, 0, 0 } })
equal("⛔ up the list the same way: move 5 1", (function()
  R.move(st, { 5, 1 })
  return { names(st), st.row }
end)(), { "chords drums melody - - - - -", 1 })
equal("⛔ a page of its own stays up, and its way back follows the patch", (function()
  R.aux(st)
  local o = R.move(st, { 1, 3 })
  return { st.kind, #of(o, "page"), page(R.aux(st)), st.row }
end)(), { "songs", 0, "harmony", 3 })
equal("from a row with no patch, nothing", R.move(st, { 6, 2 }), {})
equal("to the same row, nothing", R.move(st, { 3, 3 }), {})
equal("off the eight, nothing", { R.move(st, { 3, 9 }), R.move(st, { 0, 3 }) }, { {}, {} })
equal("⛔ a section starting again on the moved patches says nothing: they are what it holds",
      R.restore(st, R.line(st)), {})

print("\n--- the sequencer patches, for c_steps ---")
-- A sampler with no sequencer patch plays nothing, and a sequencer patch gone or made throws its engine's
-- pattern away (Brendan, 2026-11-26): each c_steps hears seq-row, its patch's row, when that changes,
-- and clear when its patch goes or comes.
local function drums(out) return of(out, "drums") end
st = R.new()
equal("⛔ the first section: each c_steps told its patch's row, the first's row 1, the others' none",
      drums(R.restore(st, {})), { { "drums", "seq-row", { 1, 1 } }, { "drums", "seq-row", { 2, 0 } },
                                  { "drums", "seq-row", { 3, 0 } }, { "drums", "seq-row", { 4, 0 } } })
equal("⛔ one with none: the first told it has none, and nothing cleared, since starting a section loses nothing",
      drums(R.restore(st, none)), { { "drums", "seq-row", { 1, 0 } } })
equal("... and the same again says nothing", drums(R.restore(st, none)), {})
st = seeded()
equal("⛔ the sequencer patch removed: its c_steps told there is none, and to clear its pattern",
      drums(R.remove(st, { 1 })), { { "drums", "seq-row", { 1, 0 } }, { "drums", "clear", { 1 } } })
equal("⛔ ... and added back: told its row, and cleared, so it starts from nothing whatever the engine held; "
      .. "its setup page on show, the page is its engine's",
      drums(R.add(st, { 5, "sequencer", "sampler" })),
      { { "drums", "seq-row", { 1, 5 } }, { "drums", "clear", { 1 } }, { "drums", "active", { 1 } } })
equal("another patch removed: nothing for c_steps", drums(R.remove(st, { 2 })), {})
equal("nor a sequencer patch renamed", drums(R.rename(st, { 5, "kick", "snare" })), {})
equal("⛔ the sequencer patch made another behavior: told there is none, and to clear",
      drums(R.set_behavior(st, { 5, "keys" })), { { "drums", "seq-row", { 1, 0 } }, { "drums", "clear", { 1 } } })
equal("⛔ ... and a patch made a sequencer: told its row, and cleared", drums(R.set_behavior(st, { 3, "sequencer" })),
      { { "drums", "seq-row", { 1, 3 } }, { "drums", "clear", { 1 } } })
equal("⛔ a second sequencer patch: the second c_steps told its row, and cleared",
      drums(R.add(st, { 6, "sequencer", "sampler" })),
      { { "drums", "seq-row", { 2, 6 } }, { "drums", "clear", { 2 } }, { "drums", "active", { 2 } } })
equal("⛔ a sequencer patch's page on show: its engine's; another patch's leaves it",
      { drums(R.left(st, 3)), drums(R.left(st, 6)), drums(R.left(st, 4)) },
      { { { "drums", "active", { 1 } } }, { { "drums", "active", { 2 } } }, {} })
equal("⛔ a sequencer patch moved: its c_steps told its new row, so it keeps that row's knobs, and the "
      .. "first's, whose row closed up behind it",
      drums(R.move(st, { 6, 2 })), { { "drums", "seq-row", { 1, 4 } }, { "drums", "seq-row", { 2, 2 } } })
equal("⛔ ... and removed: told there is none, and its pattern cleared, the first's left alone",
      drums(R.remove(st, { 2 })), { { "drums", "seq-row", { 2, 0 } }, { "drums", "clear", { 2 } } })
equal("⛔ a section starting with another sequencer patch on show: the page follows it", (function()
  local s = seeded()
  R.add(s, { 4, "sequencer", "sampler" })
  R.left(s, 4)
  local swapped = R.line(s)
  swapped[4], swapped[16] = 2, 1
  return drums(R.restore(s, swapped))
end)(), { { "drums", "seq-row", { 1, 4 } }, { "drums", "seq-row", { 2, 1 } }, { "drums", "active", { 1 } } })
equal("a behavior it doesn't know, on the sequencer patch: refused, and nothing cleared", drums(R.set_behavior(st, { 3, "dance" })), {})

-- The sequencer's behavior was drums until Brendan renamed it (2026-11-29): a section saved before,
-- and a phone not yet reinstalled, still say drums.
local old = { "beat", "drums", "kit", 0 }
for _ = 2, 8 do for _, x in ipairs({ "-", "-", "-", 0 }) do old[#old + 1] = x end end
st = R.new()
R.restore(st, old)
R.left(st, 1)
equal("⛔ a section saved with a sequencer patch: a sequencer, saved so, its page still the map's drums page, "
      .. "on the first engine", { st.patches[1] and st.patches[1].behavior, R.line(st)[2], R.page_name(st), st.patches[1].engine },
      { "sequencer", "sequencer", "drums", 1 })
equal("⛔ ... its kit, as the sampler was called until 2026-12-05, a sampler, saved so",
      { st.patches[1].instrument, R.line(st)[3] }, { "sampler", "sampler" })
st = seeded()
R.remove(st, { 1 })
R.add(st, { 5, "drums", "kit" })
R.set_behavior(st, { 3, "drums" })
equal("⛔ an old phone's add and behavior with drums: sequencers, each on a sampler of its own",
      { st.patches[5] and st.patches[5].behavior, st.patches[3].behavior, st.patches[5].engine, st.patches[3].engine,
        st.patches[5].instrument },
      { "sequencer", "sequencer", 1, 2, "sampler" })
R.set_instrument(st, { 5, "kit" })
equal("... and an old phone's instrument kit, the sampler: nothing changes", st.patches[5].instrument, "sampler")

print("\n--- what the surfaces show ---")
st = seeded()
R.right(st, 2)
equal("g_grid: the row on show, the kind, each row's behavior, then each row's color",
      { table.unpack(R.grid(st), 1, 18) },
      { 2, "setup", "sequencer", "harmony", "melody", "-", "-", "-", "-", "-", 1, 2, 3, 4, 5, 6, 7, 8 })
local ph = R.phone(st)
equal("the phone: the page's name, kind and row, then the patches, three atoms each, then each row's color: 35",
      { #ph, ph[1], ph[2], ph[3], ph[4], ph[8], ph[28], ph[35] }, { 35, "sound", "setup", 2, "drums", "harmony", 1, 8 })
equal("⛔ every field of it writes as many atoms as it says, so each is where the app is told",
      { T.fields(R.PHONE_FIELDS, st), R.PHONE, R.PHONE_AT.patch, R.PHONE_AT.color }, { {}, 35, 4, 28 })

print("\n--- a patch's color ---")
-- Its own, wherever it moves (Brendan, 2026-11-29: "they should keep their assigned colors").
local function colors(st)
  local a = {}
  for r = 1, R.ROWS do a[r] = st.patches[r] and st.patches[r].color or 0 end
  return a
end
st = seeded()
R.move(st, { 1, 4 })
equal("⛔ a patch moved keeps its color, and so do the rows that close up behind it", colors(st),
      { 2, 3, 0, 1, 0, 0, 0, 0 })
equal("⛔ ... saved with them, five atoms a row", { table.unpack(R.line(st), 1, 20) },
      { "chords", "harmony", "strings", 1, 2, "melody", "melody", "fm", 1, 3, "-", "-", "-", 0, 0,
        "drums", "sequencer", "sampler", 1, 1 })
equal("⛔ a row with none shows the color a patch made there would take: its own, or the first no patch has",
      { R.colors(st)[3], R.colors(st)[5], R.grid(st)[13], R.phone(st)[R.PHONE_AT.color + 2] }, { 4, 5, 4, 4 })
R.add(st, { 3, "keys", "sine" })
equal("⛔ ... and a patch added there takes it", st.patches[3].color, 4)
R.set_behavior(st, { 3, "melody" })
R.set_instrument(st, { 3, "saw" })
equal("⛔ a patch keeps its color through a new behavior and instrument", st.patches[3].color, 4)
local kept = R.line(st)
local again = R.new()
R.restore(again, kept)
equal("⛔ a section starting restores each patch's color", colors(again), colors(st))
local old = { "drums", "sequencer", "kit", 1, "chords", "harmony", "strings", 1, "melody", "melody", "fm", 1 }
for _ = 4, R.ROWS do old[#old + 1] = "-"; old[#old + 1] = "-"; old[#old + 1] = "-"; old[#old + 1] = 0 end
again = R.new()
R.restore(again, old)
equal("⛔ a section saved before patches kept their colors, four atoms a row: each takes its row's",
      colors(again), { 1, 2, 3, 0, 0, 0, 0, 0 })
local twice = R.line(seeded())
twice[5] = 2
again = R.new()
R.restore(again, twice)
equal("⛔ two patches saved with one color: the later takes another, its row's taken, the first free",
      colors(again), { 2, 1, 3, 0, 0, 0, 0, 0 })

print("\n--- the Pd face ---")
local class = T.load_class(DIR .. "u_patches-lua.pd_lua", DIR)
local o = T.new(class, {})
check("an object has three inlets and eleven outlets", o.inlets == 3 and o.outlets == 11)
local at_init = T.send(o, 3, "init", {})
equal("init: the bang on outlet 8 that says it loaded", at_init[#at_init], { 8, "bang", {} })
local sent = T.send(o, 3, "restore", { "patches" })
local function sel(s, n)
  local r = {}
  for _, m in ipairs(s) do if m[1] == n then r[#r + 1] = m[2] end end
  return r
end
equal("⛔ a song's patches: outlet 1 the page, 2 the grid, 3 the seed, 4 the engines, 6 the phone, 9 u_perform",
      { sel(sent, 1), sel(sent, 2)[1], sel(sent, 3), sel(sent, 4)[1], sel(sent, 6)[1], sel(sent, 9) },
      { { "perform" }, "patches", { "seed", "page" }, "assign", "patches", { "rows" } })
local moved = T.send(o, 2, "move", { 2, 5 })
local function at(sent, n) local t = {} for _, e in ipairs(sent) do if e[1] == n then t[#t + 1] = e end end return t end
equal("⛔ move on inlet 2: outlet 10 hears move before names and rows, outlet 9 the same, outlet 3 put rows",
      { at(moved, 10)[1], at(moved, 10)[2][2], at(moved, 10)[3][2], at(moved, 9)[1], at(moved, 3)[1] },
      { { 10, "move", { 2, 5 } }, "names", "rows", { 9, "move", { 2, 5 } }, { 3, "rows", { 2, 5 } } })
T.send(o, 2, "move", { 5, 2 })
sent = T.send(o, 1, "left-1", { 1 })
equal("u_map's left-1: its page on outlet 1, and the grid and the phone hear it", { sel(sent, 1), sel(sent, 2), sel(sent, 6) },
      { { "drums" }, { "patches" }, { "patches" } })
equal("⛔ a release does nothing", T.send(o, 1, "left-1", { 0 }), {})
equal("... and one it doesn't know is bad-selector, on outlet 7", T.send(o, 1, "left-9", { 1 }),
      { { 7, "fail", { "u_patches", "bad-selector" } } })
sent = T.send(o, 2, "left", { 1 })
equal("the phone's left 1, the lit one: back to the performance page", sel(sent, 1), { "perform" })
sent = T.send(o, 2, "remove", { 1 })
equal("⛔ the sequencer patch removed: seq-row 1 0 and clear 1 on outlet 11, for c_steps", (function()
  local r = {}
  for _, m in ipairs(sent) do if m[1] == 11 then r[#r + 1] = { m[2], m[3] } end end
  return r
end)(), { { "seq-row", { 1, 0 } }, { "clear", { 1 } } })
sent = T.send(o, 3, "restore", { "page", "behavior", 2 })
equal("restore page on inlet 3", sel(sent, 1), { "harmony" })
equal("a key not its own is nothing", T.send(o, 3, "restore", { "tempo", 120 }), {})

print("\n--- the phone's tabs, and a behavior left and gone back to (Brendan, 2026-11-29) ---")
st = seeded()
R.add(st, { 4, "harmony", "sine" })
equal("⛔ show <row> behavior: its page", { page(R.phone_cmds.show(st, { 4, "behavior" })), st.kind, st.row },
      { "harmony", "behavior", 4 })
equal("⛔ ... again, nothing: a tab never closes the screen", R.phone_cmds.show(st, { 4, "behavior" }), {})
equal("show <row> setup: its setup", { page(R.phone_cmds.show(st, { 4, "setup" })), st.kind }, { "sound", "setup" })
equal("a row with no patch, or another kind: nothing",
      { R.phone_cmds.show(st, { 6, "behavior" }), R.phone_cmds.show(st, { 4, "perform" }), st.kind }, { {}, {}, "setup" })
equal("the seed's harmony patch on engine 1, this one on 2", { st.patches[2].engine, st.patches[4].engine }, { 1, 2 })
R.set_behavior(st, { 4, "melody" })
R.add(st, { 5, "harmony", "saw" })
equal("⛔ a new harmony patch passes over the engine row 4 left", st.patches[5].engine, 3)
out = R.set_behavior(st, { 4, "harmony" })
local told
for _, e in ipairs(of(out, "engine")) do if e[3][1] == 2 and e[3][2] == "h" then told = e[3][3] end end
equal("⛔ back on harmony, row 4 takes the engine it left, as it left it, its line told the instrument again",
      { st.patches[4].engine, told }, { 2, "sine" })
R.set_behavior(st, { 5, "melody" })
R.remove(st, { 4 })
R.set_behavior(st, { 5, "harmony" })
equal("⛔ its own engine even with a lower one free", st.patches[5].engine, 3)
R.set_behavior(st, { 5, "melody" })
R.restore(st, R.line(st))
R.set_behavior(st, { 5, "harmony" })
equal("⛔ ... and after a section starts with it, the same patch", st.patches[5].engine, 3)
R.set_behavior(st, { 5, "melody" })
local line = R.line(st)
line[5 * 4 + 1] = "another"
R.restore(st, line)
R.set_behavior(st, { 5, "harmony" })
equal("⛔ another patch on the row: the first free", st.patches[5].engine, 2)

print("\n--- saved before 2026-11-29, under the old names ---")
local saved = R.line(seeded())
st = R.new()
R.internal.restore(st, { "voices", table.unpack(saved) })
equal("⛔ a section that holds its patches as voices restores them", R.line(st), saved)
st = seeded()
equal("⛔ an auto file's page voice is the behavior page", { page(R.internal.restore(st, { "page", "voice", 2 })),
      st.kind, st.row }, { "harmony", "behavior", 2 })
local voices = R.line(seeded())
voices[8] = "sine"
sent = T.send(o, 3, "restore", { "voices", table.unpack(voices) })
equal("... and so on the Pd face: a section's voices, its patches, to the grid and the engines",
      { sel(sent, 2)[1], sel(sent, 4)[1] }, { "patches", "assign" })

os.exit(T.report() == 0)
