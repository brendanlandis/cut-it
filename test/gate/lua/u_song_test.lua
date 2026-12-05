-- The song store's rules, without Pd: "Cut It/u_song.lua", and the Pd face that carries them,
-- "Cut It/u_song-lua.pd_lua", loaded through lib_test's stand-in for pdlua, which reads and
-- writes the song's files in a folder of its own here. The song gate runs this before its Pd
-- half (test/gate/scratch-gates.py); by hand, from the repo root:
--
--   lua test/gate/lua/u_song_test.lua [-v]
--
-- What the patch does with these answers -- the parts restored, the lamps on the Launchpad, the
-- phone's page, the files across a reload -- is song-assert.py's, on a running copy of the
-- instrument. ref/component/songs.md.

local T = dofile("test/gate/lua/lib_test.lua")
local DIR = "Cut It/"
local R = dofile(DIR .. "u_song.lua")
local check, equal = T.check, T.equal

local D, S, P, Q, A = R.DARK, R.SECTION, R.PLAYING, R.QUEUED, R.ARROW

-- A song of named sections, loaded as if from no files, each with a part of its own: drums <n>,
-- the section's place, so a restore says which section started.
local function song(names, lengths)
  local st = R.new()
  R.put(st, { "drums", 1 })
  R.load(st, nil, nil)
  st.cur.song.sections[1].name = names[1]
  st.cur.song.sections[1].length = (lengths or {})[1] or 0
  for i = 2, #names do
    st.selected = st.cur.song.sections[i - 1]
    R.add(st)
    local s = st.cur.song.sections[i]
    s.name, s.length, s.parts = names[i], (lengths or {})[i] or 0, { drums = { i } }
  end
  st.selected = st.cur.song.sections[1]
  st.cur.saved = nil
  st.cur.saved = (function()
    local out = { name = st.cur.song.name, sections = {} }
    for i, s in ipairs(st.cur.song.sections) do
      local parts = {}
      for k, v in pairs(s.parts) do parts[k] = v end
      out.sections[i] = { id = s.id, name = s.name, length = s.length, parts = parts }
    end
    return out
  end)()
  return st
end

-- A section's own parts, as a start restores them. The controls in play and the section's patches go out
-- whether or not the song holds any, so "a section starting" below is what it holds, and they have
-- their own section.
local SONG = {}
for _, k in ipairs(R.SONG_PARTS) do SONG[k] = true end
local function own(e)
  local k = e[3] and e[3][1]
  return e[1] == "state" and k ~= "patches" and k ~= "perform" and not SONG[k] and k ~= "sounds"
    and k ~= "tweaks" and k ~= "presets"
end

-- Each restore as its key and atoms; a stage or a commit (R.STAGED) the same, after its selector.
local function restores(out)
  local r = {}
  for _, e in ipairs(out) do
    if own(e) then r[#r + 1] = (e[2] == "restore" and "" or e[2] .. " ") .. table.concat((function()
      local w = {}
      for i, a in ipairs(e[3]) do w[i] = R.fmt(a) end
      return w
    end)(), " ") end
  end
  return r
end

-- The first of a section's own parts to go out.
local function first_own(out)
  for _, e in ipairs(out) do
    if own(e) then return e end
  end
end

-- The same off the Pd face, whose outlet 3 is the state bus: {3, "restore", {key, atoms...}}.
local function first_restore(sent)
  for _, m in ipairs(sent) do
    if m[1] == 3 and m[2] == "restore" and own({ "state", "restore", m[3] }) then
      return m
    end
  end
end

-- The key of every restore, in the order sent.
local function restore_keys(out)
  local r = {}
  for _, e in ipairs(out) do
    if e[1] == "state" and e[2] == "restore" then r[#r + 1] = e[3][1] end
  end
  return r
end

local function names(st)
  local n = {}
  for i, s in ipairs(st.cur.song.sections) do n[i] = s.name end
  return n
end

print("\n--- a fresh load: one section, saved as it is ---")
local st = R.new()

-- A bar's answer and what it held for the next step 1, the tempo and the rest, together.
local function at_one(out)
  for _, e in ipairs(R.one(st)) do out[#out + 1] = e end
  return out
end
equal("before the load: one section, section 1, playing and selected",
      { #st.cur.song.sections, st.cur.song.sections[1].name, st.playing == st.cur.song.sections[1],
        st.selected == st.playing }, { 1, "section 1", true, true })
equal("... nothing is unsaved before the files are read", R.unsaved(st), false)
R.put(st, { "drums", 0, 0, 16 })
R.put(st, { "tempo", 120 })
R.put(st, { "synth", "fm" })
equal("a part's put lands in the section playing, under its key, as its atoms",
      st.playing.parts, { drums = { 0, 0, 16 }, tempo = { 120 }, synth = { "fm" } })
local out = R.load(st, nil, nil)
equal("with no files, the load starts section 1: every part it holds goes back out, in the "
      .. "keys' order", restores(out), { "drums 0 0 16", "synth fm", "tempo 120" })
equal("... and its restores are restore <key> <atoms...> on the state bus", first_own(out),
      { "state", "restore", { "drums", 0, 0, 16 } })
equal("... the song is saved as it is: nothing unsaved, both files to write",
      { R.unsaved(st), st.cur.write_saved }, { false, true })
equal("... one section on the top row: button 3 lit, playing, and neither arrow",
      R.top(st), { D, D, P, D, D, D, D, D })
local tempo = st.playing.parts.tempo
R.put(st, { "tempo", 120.0 })
equal("a part putting back the same atoms changes nothing: still saved, the same table",
      { R.unsaved(st), st.playing.parts.tempo == tempo }, { false, true })
R.put(st, { "tempo", 132 })
equal("a put that changes a part: unsaved, and the draft to write", { R.unsaved(st), st.cur.dirty },
      { true, true })
R.put(st, { "tempo", 120 })
equal("⛔ changed back to what was saved: nothing unsaved again",
      R.unsaved(st), false)
-- A Pd float is 32 bits: 0.1 arrives as 0.100000001490116, and the file says 0.1.
R.put(st, { "swingish", 0.100000001490116 })
equal("a number is kept as the file would write it, so Pd's 0.1 and the file's are one",
      st.playing.parts.swingish, { 0.1 })
equal("a put with no key is fail u_song bad-put", R.put(st, { 3 }),
      { { "err", "fail", { "u_song", "bad-put" } } })

print("\n--- the files ---")
st = song({ "intro", "verse", "chorus" }, { 4, 8, 0 })
st.cur.song.sections[2].parts.synth = { "strings" }
st.cur.song.sections[2].parts.mixed = { "none", 20 }
local text = R.text(st.cur.song)
equal("a song is a line for its name, then each section's line and its parts, keys in order",
      text, "song song 1\nsection 1 4 intro\ndrums 1\nsection 2 8 verse\ndrums 2\n"
      .. "mixed none 20\nsynth strings\nsection 3 0 chorus\ndrums 3\n")
local back = R.parse(text)
equal("... and reads back as it was", R.text(back), text)
equal("a number reads back a number and a word a word",
      { back.sections[2].parts.mixed[1], back.sections[2].parts.mixed[2] }, { "none", 20 })
-- c_synth's programs went (Brendan, 2026-11-28); every song saved before holds them.
local old = R.parse("song old\nsection 1 0 a\ndrums 1\nprograms none none\nsection 2 0 b\nprograms 20 5\n")
equal("⛔ a part retired, programs, is left out as a file loads, from every section",
      { old.sections[1].parts.programs, old.sections[2].parts.programs, old.sections[1].parts.drums[1] },
      { nil, nil, 1 })
equal("... and the song writes back without it", R.text(old), "song old\nsection 1 0 a\ndrums 1\nsection 2 0 b\n")
equal("a name runs to the end of its line", R.parse("song night drive\nsection 4 0 verse 2\n")
      .sections[1].name, "verse 2")
equal("a file with no section, or no song line, or nothing, is no song",
      { R.parse("song x\n"), R.parse("section 1 0 a\ndrums 1\n"), R.parse(""), R.parse(nil) },
      {})
local odd = R.parse("song X\nsection 2 99 A\ndrums 1\nsection 2 -1\ntempo 90\n")
equal("a length past 64 is 64, below 0 is 0, a name with none is section 1, the song's lowered",
      { odd.sections[1].length, odd.sections[2].length, odd.sections[2].name, odd.name },
      { 64, 0, "section 1", "x" })

print("\n--- the load: the draft, the saved song, or both ---")
local saved = "song song 1\nsection 1 0 intro\ndrums 1\ntempo 100\nsection 2 8 verse\ndrums 2\n"
local draft = "song song 1\nsection 1 0 intro\ndrums 1\ntempo 110\nsection 2 8 verse\ndrums 2\n"
st = R.new()
out = R.load(st, draft, saved)
equal("both: the draft plays, its first section started", restores(out), { "drums 1", "tempo 110" })
equal("... and it differs from the saved song, so save and revert are lit", R.unsaved(st), true)
equal("... no file to write", { st.cur.dirty, st.cur.write_saved }, { false, false })
st = R.new()
R.load(st, saved, saved)
equal("both alike: nothing unsaved", R.unsaved(st), false)
equal("... and their equal parts are one table, so comparing them costs a glance",
      st.cur.song.sections[2].parts.drums == st.cur.saved.sections[2].parts.drums, true)
st = R.new()
R.load(st, nil, saved)
equal("the saved song alone: it plays, and the draft is to be written",
      { names(st), R.unsaved(st), st.cur.dirty, st.cur.write_saved }, { { "intro", "verse" }, false,
      true, false })
st = R.new()
R.load(st, draft, nil)
equal("the draft alone: it is saved as it is, both files written",
      { R.unsaved(st), st.cur.write_saved }, { false, true })
st = R.new()
R.load(st, "song a\nsection 3 0 x\nsection 3 0 y\nsection 0 0 z\n", nil)
local ids = {}
for i, s in ipairs(st.cur.song.sections) do ids[i] = s.id end
equal("a section with no id, or one another has, gets a new one", ids, { 3, 4, 5 })
equal("... and the next new section another", st.cur.next_id, 6)

print("\n--- the top row: stopped, a section starts at once ---")
st = song({ "a", "b", "c" })
equal("three sections: a playing, the forward arrow lit, b and c lit as sections",
      R.top(st), { D, A, P, S, S, D, D, D })
out = R.press(st, 4)
equal("stopped, button 4 starts b at once: its parts go out", restores(out), { "drums 2" })
equal("... b plays, and both arrows are lit", R.top(st), { A, A, S, P, S, D, D, D })
equal("the section playing, pressed again while stopped, does nothing", R.press(st, 4), {})
equal("button 7, which shows no section, does nothing", R.press(st, 7), {})
equal("back, button 1: a, at once", restores(R.press(st, 1)), { "drums 1" })
equal("back from the first does nothing", R.press(st, 1), {})
equal("a button past 8 is fail u_song bad-button", R.press(st, 9),
      { { "err", "fail", { "u_song", "bad-button" } } })

print("\n--- the top row: playing, a section is queued for the next bar ---")
st = song({ "a", "b", "c" })
R.start(st)
equal("playing, button 5 queues c: nothing goes out yet", R.press(st, 5), {})
equal("... c blinks, a still plays, and the arrows go from c, the last", R.top(st),
      { A, D, P, S, Q, D, D, D })
equal("... the end of the bar starts c", restores(R.bar(st)), { "drums 3" })
equal("... c plays, solid", R.top(st), { A, D, S, S, P, D, D, D })
R.press(st, 3)
R.press(st, 4)
equal("a second press before the bar queues the second section instead",
      R.top(st), { A, A, S, Q, P, D, D, D })
R.bar(st)
equal("forward, button 2, queues the one after the one playing", { R.press(st, 2), R.top(st) },
      { {}, { A, D, S, P, Q, D, D, D } })
R.press(st, 2)
equal("... and from the one queued: forward past the last does nothing",
      R.top(st), { A, D, S, P, Q, D, D, D })
R.press(st, 1)
R.press(st, 1)
equal("back twice from the one queued: a", R.top(st), { D, A, Q, P, S, D, D, D })
R.bar(st)
R.press(st, 3)
equal("the section playing, pressed while playing, is queued to start again",
      R.top(st), { D, A, Q, S, S, D, D, D })
equal("... at the bar its parts go out again", restores(R.bar(st)), { "drums 1" })
R.press(st, 4)
equal("STOP with a section queued: no bar is coming, so it starts now", restores(R.stop(st)),
      { "drums 2" })
equal("... and nothing is left queued", st.queued, nil)

print("\n--- lengths: a section plays its bars and hands over ---")
st = song({ "a", "b", "c" }, { 2, 0, 0 })
R.start(st)
equal("a section of two bars: after one, nothing", R.bar(st), {})
equal("... after two, the next starts by itself", restores(R.bar(st)), { "drums 2" })
equal("b loops, with no length: bars go by and nothing starts",
      { #R.bar(st), #R.bar(st), #R.bar(st), R.index(st, st.playing) }, { 0, 0, 0, 2 })
st.cur.song.sections[3].length = 1
R.press(st, 5)
R.bar(st)
equal("⛔ the last section with a length has no next: it plays on as a loop",
      { #R.bar(st), #R.bar(st), R.index(st, st.playing) }, { 0, 0, 3 })
st = song({ "a", "b", "c" }, { 4, 0, 0 })
R.start(st)
R.bar(st)
R.press(st, 5)
equal("a press still jumps at the next bar, whatever the length", restores(R.bar(st)),
      { "drums 3" })
st = song({ "a", "b" }, { 2, 0 })
R.start(st)
R.bar(st)
R.start(st)
equal("⛔ PLAY counts the bars again from its downbeat", { #R.bar(st), #restores(R.bar(st)) },
      { 0, 1 })

print("\n--- the six buttons scroll with the section playing ---")
st = song({ "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" })
equal("ten sections: the first six on the buttons", R.top(st), { D, A, P, S, S, S, S, S })
R.press(st, 8)
equal("the sixth started: the window stays", { st.first, R.top(st) },
      { 1, { A, A, S, S, S, S, S, P } })
R.press(st, 2)
equal("forward to the seventh: the window scrolls one section, so button 3 shows section 2 "
      .. "and button 8 section 7 (Brendan, 2026-11-02)", { st.first, R.top(st) },
      { 2, { A, A, S, S, S, S, S, P } })
R.press(st, 2)
R.press(st, 2)
R.press(st, 2)
equal("... to the tenth, a section at a time", { st.first, R.top(st) },
      { 5, { A, D, S, S, S, S, S, P } })
R.press(st, 3)
equal("button 3 is the window's first: section 5", R.index(st, st.playing), 5)
R.start(st)
R.press(st, 1)
equal("playing, back queues the fourth: the window scrolls to show it beside the fifth",
      { st.first, R.top(st) }, { 4, { A, A, Q, P, S, S, S, S } })

print("\n--- the sections, from the phone: select, new, move, length, delete ---")
st = song({ "intro", "verse", "chorus" })
R.select(st, 2)
equal("a row tapped selects that section, and plays nothing", { st.selected.name,
      R.index(st, st.playing) }, { "verse", 1 })
equal("a row with no section selects nothing", { R.select(st, 9), st.selected.name },
      { {}, "verse" })
R.add(st)
equal("new: a copy of the selected, after it, named after it, and selected",
      { names(st), st.selected.name }, { { "intro", "verse", "verse 2", "chorus" }, "verse 2" })
equal("... its parts are the copied section's", st.selected.parts.drums, { 2 })
equal("... and the song differs from the saved one", R.unsaved(st), true)
R.add(st)
equal("a copy of verse 2 is verse 3", st.selected.name, "verse 3")
R.select(st, 1)
R.add(st)
equal("... and of intro, intro 2", names(st), { "intro", "intro 2", "verse", "verse 2",
      "verse 3", "chorus" })
R.up(st)
equal("move up: the selected one a place earlier, still selected",
      { names(st)[1], names(st)[2], st.selected.name }, { "intro 2", "intro", "intro 2" })
equal("move up from the top does nothing", { R.up(st), names(st)[1] }, { {}, "intro 2" })
R.select(st, 6)
equal("move down from the bottom does nothing", { R.down(st), names(st)[6] }, { {}, "chorus" })
R.length(st, 16)
equal("length 16: the selected one plays sixteen bars", st.selected.length, 16)
R.length(st, 99)
equal("... a length past 64 is 64, and below 0 loop", { st.selected.length,
      (function() R.length(st, -3) return st.selected.length end)() }, { 64, 0 })
equal("... and a length with no number changes nothing", { R.length(st, "x"),
      st.selected.length }, { {}, 0 })
R.delete(st)
equal("delete: the selected one goes, and the one now in its place, here the last, is selected",
      { names(st), st.selected.name }, { { "intro 2", "intro", "verse", "verse 2", "verse 3" },
      "verse 3" })
st = song({ "a", "b", "c" })
R.press(st, 4)
R.select(st, 2)
equal("deleting the section playing starts the one now in its place, at once",
      restores(R.delete(st)), { "drums 3" })
equal("... which is playing", st.playing.name, "c")
st = song({ "a" })
equal("⛔ a song keeps one section: deleting the last is warn u_song last-section",
      R.delete(st), { { "err", "warn", { "u_song", "last-section" } } })
st = song({ "a", "b", "c" })
R.start(st)
R.press(st, 5)
R.select(st, 3)
R.delete(st)
equal("deleting the section queued leaves nothing queued", { st.queued, restores(R.bar(st)) },
      { nil, {} })

print("\n--- names ---")
equal("a name is lowered, single-spaced and trimmed", R.clean({ "  Verse ", "2 " }), "verse 2")
equal("... the keyboard's characters only: A to Z, space, - and ', 0 to 9",
      R.clean({ "don't-stop!@#" }), "don't-stop")
equal("... a number in it reads as typed", R.clean({ "take", 12 }), "take 12")
equal("... at most 20 characters", R.clean({ "abcdefghij klmnopqrstuvwxyz" }),
      "abcdefghij klmnopqrs")
equal("... and one with nothing left is no name", { R.clean({}), R.clean({ "!!!" }) }, {})
st = song({ "a", "b" })
R.select(st, 2)
R.rename(st, { "Bridge" })
equal("the name tab's done renames the selected section", names(st), { "a", "bridge" })
equal("... a name with nothing in it changes nothing", { R.rename(st, { "?" }), names(st)[2] },
      { {}, "bridge" })
do
  -- Save as new: what's playing becomes a section of its own, and takes over; the section it was goes back
  -- to what it holds as saved. A section never saved keeps what it has.
  local st = song({ "verse" })
  R.put(st, { "melody", 1 })
  R.save(st)
  R.put(st, { "melody", 5 })
  R.phone_cmds.saveas(st)
  local a, b = st.cur.song.sections[1], st.cur.song.sections[2]
  equal("save as new: the new one holds what was playing, the old one what it had saved, and the new one "
        .. "plays, selected", { a.parts.melody[1], b.parts.melody[1], st.playing == b, st.selected == b },
        { 1, 5, true, true })
  local fresh = song({ "verse" })
  R.add(fresh)
  fresh.playing = fresh.cur.song.sections[2]
  R.put(fresh, { "melody", 5 })
  R.phone_cmds.saveas(fresh)
  equal("... and one never saved keeps what it has", fresh.cur.song.sections[2].parts.melody[1], 5)
  -- The selected section, not the one playing (Brendan, 2026-11-28): copied after itself, and the one
  -- playing plays on.
  local two = song({ "verse", "chorus" })
  R.save(two)
  two.playing = two.cur.song.sections[2]
  R.put(two, { "melody", 5 })
  two.playing = two.cur.song.sections[1]
  R.select(two, 2)
  R.phone_cmds.saveas(two)
  local v, c, n = two.cur.song.sections[1], two.cur.song.sections[2], two.cur.song.sections[3]
  equal("... it copies the selected section, after it, selected, its changes with it, and the one playing "
        .. "plays on", { #two.cur.song.sections, n and n.parts.melody[1], c.parts.melody and c.parts.melody[1], two.playing == v,
        two.selected == n }, { 3, 5, nil, true, true })
end

equal("a copy's name fits in 20, the number kept", R.copy_name({ sections = {} },
      "abcdefghijklmnopqrst"), "abcdefghijklmnopqr 2")
equal("a copy of 2 is 2 2", R.copy_name({ sections = {} }, "2"), "2 2")

print("\n--- save and revert ---")
st = song({ "a", "b" })
R.press(st, 4)
R.put(st, { "drums", 22 })
R.select(st, 1)
R.add(st)
equal("a part changed and a section added: unsaved", R.unsaved(st), true)
equal("⛔ save: the info line, and saved on the state bus, what each sampler snaps back to now; and the saved "
      .. "file to write", R.save(st), { { "err", "info", { "u_song", "saved" } }, { "state", "saved", {} } })
equal("... nothing unsaved now, both files written", { R.unsaved(st), st.cur.write_saved },
      { false, true })
equal("save with nothing to save does nothing", R.save(st), {})
equal("revert with nothing to revert does nothing", R.revert(st), {})
R.put(st, { "drums", 33 })
R.select(st, 1)
R.delete(st)
R.length(st, 4)
equal("three changes since: unsaved", R.unsaved(st), true)
out = R.revert(st)
equal("revert: every section as saved, the one playing started again from the save",
      { names(st), restores(out), R.unsaved(st) }, { { "a", "a 2", "b" }, { "drums 22" }, false })
equal("... with an info line first", out[1], { "err", "info", { "u_song", "reverted" } })
equal("... the section playing is the same section, and the selection kept by id",
      { st.playing.name, st.selected.name }, { "b", "a 2" })
R.select(st, 2)
R.add(st)
R.press(st, 4)
R.revert(st)
equal("revert while a new section plays: the one now in its place plays",
      { names(st), st.playing.name }, { { "a", "a 2", "b" }, "a 2" })

print("\n--- a part's saved value, asked for ---")
st = song({ "a", "b" })
R.put(st, { "tempo", 120 })
R.save(st)
R.put(st, { "tempo", 133 })
equal("⛔ recall tempo: the saved song's, 120, not the draft's 133, as a section starting sends it",
      R.internal.recall(st, { "tempo" }), { { "state", "restore", { "tempo", 120 } } })
check("... and the draft is still the draft: what comes back is the part's to put",
      R.unsaved(st) and st.playing.parts.tempo[1] == 133, T.show(st.playing.parts.tempo))
R.put(st, { "tempo", 120 })
check("⛔ the part's put back: nothing unsaved on its account", not R.unsaved(st), "")
equal("it knows nothing of keys: any part's saved atoms, whole", (function()
  R.put(st, { "synth", "fm", 3 })
  R.save(st)
  R.put(st, { "synth", "strings", 9 })
  return R.internal.recall(st, { "synth" })
end)(), { { "state", "restore", { "synth", "fm", 3 } } })
equal("⛔ the section PLAYING's: section b's saved tempo, once it plays", (function()
  R.press(st, 4)
  R.put(st, { "tempo", 90 })
  R.save(st)
  R.put(st, { "tempo", 95 })
  return R.internal.recall(st, { "tempo" })
end)(), { { "state", "restore", { "tempo", 90 } } })
equal("⛔ a section never saved: the draft's", (function()
  st.selected = st.playing
  R.add(st)
  R.press(st, R.index(st, st.selected) + 2)
  R.put(st, { "tempo", 77 })
  return R.internal.recall(st, { "tempo" })
end)(), { { "state", "restore", { "tempo", 77 } } })
equal("a part its save did not hold: the draft's", (function()
  R.put(st, { "new-part", 5 })
  return R.internal.recall(st, { "new-part" })
end)(), { { "state", "restore", { "new-part", 5 } } })
equal("a part nobody holds: nothing", R.internal.recall(st, { "nothing" }), {})

print("\n--- the lists: the song loaded ---")
-- The lists' last n atoms before the two that count the edits undo and redo have, and the selected section's
-- settings, which end them.
local SET = #R.SETTINGS
local function tail(a, n)
  return { table.unpack(a, #a - SET - n - 1, #a - SET - 2) }
end
-- The song loaded's atoms, then each section's name, length and unsaved, each with its rows' keeps: none set, 0.
local function loaded(head, t)
  local out = { table.unpack(head) }
  for i = 1, #t, 3 do
    for j = 0, 2 do out[#out + 1] = t[i + j] end
    for _ = 1, 8 do out[#out + 1] = 0 end
  end
  return out
end
st = song({ "intro", "verse", "chorus", "verse 2", "bridge", "outro", "end" }, { 8, 16, 0 })
R.select(st, 3)
equal("the lists end with the song loaded: its name, unsaved or not, the section playing, queued "
      .. "and selected, how many, then every section's name, length, unsaved or not and its rows' keeps",
      tail(R.lists(st), 6 + 7 * 11),
      loaded({ "song 1", 0, 1, 0, 3, 7 }, { "intro", 8, 0, "verse", 16, 0, "chorus", 0, 0, "verse 2", 0, 0,
        "bridge", 0, 0, "outro", 0, 0, "end", 0, 0 }))
R.start(st)
R.press(st, 4)
R.length(st, 4)
equal("... a section queued, and a change unsaved, the section changed's alone", tail(R.lists(st), 6 + 7 * 11),
      loaded({ "song 1", 1, 1, 2, 3, 7 }, { "intro", 8, 0, "verse", 16, 0, "chorus", 4, 1, "verse 2", 0, 0,
        "bridge", 0, 0, "outro", 0, 0, "end", 0, 0 }))
R.phone_cmds.copy(st)
equal("⛔ a section never saved is unsaved; one moved isn't, though the song is",
      (function() R.phone_cmds.move(st, { 1, 2 }); local l = R.lists(st)
        local e = #l - SET
        return { l[e - 87], l[e - 76], l[e - 65], l[e - 54] } end)(),
      { 0, 0, 1, 1 })

print("\n--- several songs: a fresh load, and the index ---")
-- A song's text, one section of each name given, each with drums <n> of its place.
local function songtext(name, sections, tempo)
  local out = { "song " .. name }
  for i, n in ipairs(sections) do
    out[#out + 1] = string.format("section %d 0 %s", i, n)
    out[#out + 1] = "drums " .. i
    if tempo then out[#out + 1] = "tempo " .. tempo end
  end
  return table.concat(out, "\n") .. "\n"
end
local function snames(st)
  local n = {}
  for i, rec in ipairs(st.songs) do n[i] = rec.song.name end
  return n
end
local function entries(st)
  local n = {}
  for i, e in ipairs(st.sets[st.set].entries) do n[i] = e.song.song.name end
  return n
end
st = R.new()
R.put(st, { "drums", 4 })
R.load(st, nil, nil)
equal("with no files: one song, song 1, and one setlist, set 1, song 1 its opener",
      { snames(st), st.sets[1].name, entries(st), st.set, st.entry },
      { { "song 1" }, "set 1", { "song 1" }, 1, 1 })
equal("... and the index to write", { st.index_dirty, R.index_text(st) },
      { true, "next 2\ncurrent 1\nchosen 1\nsong 1\nset set 1\nentry 1\n" })
equal("song 1's files keep the one song's names; another's are named for its id",
      { R.files(1), select(2, R.files(1)), R.files(12), select(2, R.files(12)), R.INDEX },
      { "cut-it-song.txt", "cut-it-song-draft.txt", "cut-it-song-12.txt",
        "cut-it-song-12-draft.txt", "cut-it-songs.txt" })
local ixt = "next 9\ncurrent 3\nchosen 2\nsong 3\nsong 1\nsong 5\nsong 7\nsong 3\nset friday at the bell\n"
  .. "entry 7 go\nentry 1 next-bar\nentry 4 go\nentry 3 shuffle\nset\nentry 1 silence\n"
local ix = R.parse_index(ixt)
equal("the index read: next, current, chosen, the songs in order, each once",
      { ix.next, ix.current, ix.chosen, ix.songs }, { 9, 3, 2, { 3, 1, 5, 7 } })
equal("... each set its name and entries, the words an entry once had after its id left; a set "
      .. "with no name set 1", { ix.sets[1].name, #ix.sets[1].entries, ix.sets[1].entries[1].id,
      ix.sets[2].name }, { "friday at the bell", 4, 7, "set 1" })
equal("an index with no song in it, or none, is no index",
      { R.parse_index("next 2\nset a\n"), R.parse_index(nil) }, {})

print("\n--- several songs: the load ---")
local function load3(ixtext)
  local s3 = R.new()
  local out = R.load(s3, songtext("song 1", { "a", "b" }, 100), songtext("song 1", { "a", "b" },
    100), ixtext or ixt, {
      [3] = { songtext("night drive", { "intro" }, 90), songtext("night drive", { "intro" }, 90) },
      [7] = { songtext("lantern", { "x", "y", "z" }, 140), songtext("lantern", { "x" }, 140) } })
  return s3, out
end
st, out = load3()
equal("the songs in the index's order, a song it names with no files gone",
      snames(st), { "night drive", "song 1", "lantern" })
equal("the song loaded last loads, its section 1 starting", { st.cur.id, restores(out) },
      { 3, { "drums 1", "tempo 90" } })
equal("the setlist chosen, its entries whose songs are there, in order",
      { st.set, st.sets[1].name, entries(st) }, { 2, "friday at the bell", { "song 1" } })
st.set = 1
equal("... the other's: an entry naming a song that's gone is gone too",
      entries(st), { "lantern", "song 1", "night drive" })
equal("each song its own draft against its save: lantern's differs", { st.songs[3].unsaved,
      st.songs[2].unsaved, R.unsaved(st) }, { true, false, false })
equal("... nothing to write but the index, which lost a song", { st.index_dirty, st.cur.dirty,
      st.cur.write_saved }, { true, false, false })
equal("the next new song is 9, past every id", st.next_song, 9)
st = load3("next 2\ncurrent 5\nsong 7\nsong 3\n")
equal("a current the index lacks: the first song loads; no set: set 1, empty but for its first song",
      { st.cur.id, #st.sets, entries(st) }, { 7, 1, { "lantern" } })
st = R.new()
R.put(st, { "drums", 4 })
R.load(st, nil, nil, "next 3\ncurrent 2\nsong 2\n", {})
equal("an index whose songs all have no files: the one song before there were several",
      { snames(st), st.cur.id, st.index_dirty }, { { "song 1" }, 1, true })

print("\n--- the songs tab: new, name, add to set, delete ---")
st = load3()
st.running = true
R.song_select(st, 3)
st.running = false
equal("⛔ a row tapped while playing queues that song for the bar; the song selected is still the one loaded "
      .. "(Brendan, 2026-11-29: one kind of selection)",
      { st.sel_song.song.name, st.cur.id, st.pending.rec.song.name }, { "night drive", 3, "lantern" })
R.song_select(st, 3)
equal("... stopped, it loads it at once too, as its key would", { st.sel_song.song.name, st.cur.id },
      { "lantern", 7 })
R.song_select(st, 1)
R.put(st, { "tempo", 95 })
local wrote = st.index_dirty
st.index_dirty = false
out = R.song_new(st)
equal("new song: after the selected, named song 2, selected, the setlist chosen's last entry, "
      .. "and loaded at once, the log told",
      { snames(st), st.sel_song.song.name, entries(st), st.entry, st.cur.id, out[1] },
      { { "night drive", "song 2", "song 1", "lantern" }, "song 2", { "song 1", "song 2" }, 2, 9,
        { "err", "info", { "u_song", "loaded-song-2" } } })
local new = st.sel_song
equal("... one blank section, section 1 with no length: nothing of the section playing, and no patches",
      { #new.song.sections, new.song.sections[1].name, new.song.sections[1].length,
        new.song.sections[1].parts.tempo, new.song.sections[1].parts.drums,
        table.concat(new.song.sections[1].parts.patches, " "), next(new.song.parts) },
      { 1, "section 1", 0, nil, nil, string.rep("-", 24, " "), nil })
do
  -- What every part put before any song loaded is what a blank section starts as.
  local b = R.new()
  R.put(b, { "tempo", 120 })
  R.put(b, { "drums", 0, 0, 16 })
  R.put_song(b, { "sampler", 5, 5 })
  R.load(b, songtext("song 1", { "a" }, 100), songtext("song 1", { "a" }, 100), nil, {})
  R.put(b, { "tempo", 200 })
  R.put_song(b, { "song-patches", "dry", "fm", 0 })
  local made = R.song_new(b)
  local n = b.sel_song.song
  equal("... each part as it put itself before any song loaded, the song's parts too: none of the song left",
        { n.sections[1].parts.tempo, n.sections[1].parts.drums, n.parts.sampler, n.parts["song-patches"],
          table.concat(n.sections[1].parts.patches, " ") },
        { { 120 }, { 0, 0, 16 }, { 5, 5 }, nil, string.rep("-", 24, " ") })
  equal("... and it loads at once: the song's parts, the section's patches, none, and each part as it starts",
        { b.cur.song.name, restore_keys(made), restores(made) },
        { "song 2", { "song-patches", "sampler", "sampler-2", "sampler-3", "sampler-4", "patches", "presets", "sounds", "perform", "tweaks", "drums",
                     "tempo" },
          { "drums 0 0 16", "tempo 120" } })
end
equal("... saved as it is, both its files to write, its id the next, and the index",
      { R.differs(new.song, new.saved), st.cur.write_saved, new.id, st.next_song, st.index_dirty },
      { false, true, 9, 10, true })
R.song_new(st)
equal("another is song 3", st.sel_song.song.name, "song 3")
R.song_select(st, 2)
R.song_rename(st, { "Hollow", "Bell" })
equal("the name tab's done renames the selected song, its draft and its save at once",
      { snames(st)[2], new.song.name, new.saved.name, R.differs(new.song, new.saved),
        new.write_saved }, { "hollow bell", "hollow bell", "hollow bell", false, true })
R.song_select(st, 1)
R.song_load(st)
st.cur.write_saved = false
R.song_rename(st, { "night ride" })
equal("... the song loaded too, its files written at once, nothing unsaved",
      { st.cur.song.name, st.cur.saved.name, st.cur.write_saved, R.unsaved(st) },
      { "night ride", "night ride", true, true })
equal("... a name with nothing in it changes nothing", { R.song_rename(st, { "!" }),
      st.cur.song.name }, { {}, "night ride" })
R.song_select(st, 2)
st.set = 1
R.songs_cmds.add(st, {})
equal("add to set: the selected song the setlist's last, and selected, as the song loaded",
      { entries(st), st.entry }, { { "lantern", "song 1", "night ride",
      "hollow bell" }, 4 })
for _ = 1, 21 do R.song_add(st) end
equal("a setlist holds 25, a song a key", { #st.sets[1].entries, R.song_add(st) },
      { 25, { { "err", "warn", { "u_song", "set-full" } } } })
for _ = 1, 21 do st.entry = 5; R.entry_remove(st) end
st.removed = {}
R.song_select(st, 4)
st.removed = {}
out = R.song_delete(st)
equal("delete: the selected song goes, from the list and every setlist, and the one in its "
      .. "place loads, selected", { out[1], snames(st), entries(st), st.sel_song.song.name },
      { { "err", "info", { "u_song", "loaded-lantern" } }, { "night ride", "hollow bell", "song 3", "lantern" },
        { "lantern", "night ride", "hollow bell" }, "lantern" })
equal("... its files to go", st.removed, { 1 })
R.song_select(st, 1)
out = R.song_delete(st)
equal("⛔ deleting the song loaded loads the one now in its place, at once, and says so",
      { restore_keys(out), out[1], st.cur.song.name },
      { { "song-patches", "sampler", "sampler-2", "sampler-3", "sampler-4", "patches", "presets", "sounds", "perform", "tweaks" }, { "err", "info",
      { "u_song", "loaded-hollow-bell" } }, "hollow bell" })
for _ = 1, 2 do R.song_delete(st) end
equal("⛔ there is always a song: deleting the last is warn u_song last-song",
      R.song_delete(st), { { "err", "warn", { "u_song", "last-song" } } })

print("\n--- the keys: stopped, a song loads at once ---")
st = load3()
st.set = 1
R.put(st, { "tempo", 77 })
equal("night drive changed: unsaved", R.unsaved(st), true)
out = R.key(st, 1)
equal("key 1, the opener, stopped: lantern loads at once, its section 1 started, the log told",
      { out[1], restores(out), st.cur.song.name, R.index(st, st.playing) },
      { { "err", "info", { "u_song", "loaded-lantern" } }, { "drums 1", "tempo 140" }, "lantern",
        1 })
equal("... its own draft, differing from its save: unsaved", R.unsaved(st), true)
equal("⛔ night drive keeps its change as its own draft: unsaved, its draft to write",
      { st.songs[1].unsaved, st.songs[1].dirty, st.songs[1].song.sections[1].parts.tempo },
      { true, true, { 77 } })
out = R.key(st, 3)
equal("⛔ key 3 loads night drive again: its change still there, unsaved",
      { restores(out), R.unsaved(st) }, { { "drums 1", "tempo 77" }, true })
equal("the song loaded, its section 1 playing, asked for while stopped: nothing to do",
      R.key(st, 3), {})
equal("a key past the setlist's end does nothing", { R.key(st, 4), R.key(st, 25), st.cur.id },
      { {}, {}, 3 })
equal("revert on night drive takes its change back", { restores(R.revert(st)), R.unsaved(st) },
      { { "drums 1", "tempo 90" }, false })

print("\n--- the keys, playing ---")
st = load3()
st.set = 1
R.start(st)
equal("a key: nothing at once", { R.key(st, 2), st.cur.id }, { {}, 3 })
equal("... the next arrow blinks blue, and back lights to take it back", { R.top(st)[1], R.top(st)[2] },
      { R.ARROW, R.NEXT_QUEUED })
out = at_one(R.bar(st))
equal("⛔ ... and it loads as the pattern comes round", { out[1], restores(out), st.cur.id },
      { { "err", "info", { "u_song", "loaded-song-1" } }, { "drums 1", "tempo 100" }, 1 })
R.press(st, 4)
R.key(st, 1)
equal("a section queued as well: the song waits with it", { st.cur.id, R.index(st, st.queued) },
      { 1, 2 })
R.press(st, 3)
equal("⛔ the next bar loads the song, ahead of a section queued", { restores(at_one(R.bar(st))),
      st.cur.id, st.queued }, { { "drums 1", "tempo 140" }, 7, nil })
R.key(st, 1)
R.key(st, 2)
equal("one song queued at a time: the next key takes the queue's place", st.pending.rec.id, 1)
equal("⛔ STOP with a song queued: no bar is coming, so it loads now",
      { restores(R.stop(st)), st.cur.id }, { { "drums 1", "tempo 100" }, 1 })
R.start(st)
R.key(st, 2)
R.press(st, 4)
equal("the song loaded asked for again starts again from its section 1, at the bar",
      { restores(at_one(R.bar(st))), st.cur.id }, { { "drums 1", "tempo 100" }, 1 })

print("\n--- the next arrow: the setlist's next song ---")
st = load3()
st.set = 1
local function last_section(s)
  s.playing, s.queued = s.cur.song.sections[#s.cur.song.sections], nil
end
R.key(st, 1)
equal("on lantern's first section of three, the arrow is a section's", { #st.cur.song.sections,
      R.top(st)[2] }, { 3, R.ARROW })
last_section(st)
equal("⛔ on its last section, the arrow is blue, for the next song", R.top(st)[2], R.NEXT_SONG)
out = R.press(st, 2)
equal("... stopped, pressing it loads song 1 at once", { restores(out), st.cur.id, st.at_entry },
      { { "drums 1", "tempo 100" }, 1, 2 })
R.start(st)
last_section(st)
equal("playing, nothing at once", { R.press(st, 2), st.cur.id }, { {}, 1 })
equal("⛔ ... it blinks until it starts", { st.pending.rec.id, R.top(st)[2] }, { 3, R.NEXT_QUEUED })
equal("... pressing again changes nothing", { R.press(st, 2), st.pending.rec.id }, { {}, 3 })
equal("⛔ back takes it back, and it is blue again", { R.press(st, 1), st.pending, R.top(st)[2] },
      { {}, nil, R.NEXT_SONG })
R.press(st, 2)
equal("⛔ the bar loads it", { (at_one(R.bar(st)))[1], st.cur.id },
      { { "err", "info", { "u_song", "loaded-night-drive" } }, 3 })
last_section(st)
equal("⛔ on the setlist's last song, the arrow is dark, and does nothing", { R.top(st)[2],
      R.press(st, 2), st.pending }, { R.DARK, {}, nil })
R.stop(st)
st.set = 2
st.at_entry = nil
last_section(st)
equal("a song not in the setlist chosen: dark", R.top(st)[2], R.DARK)

print("\n--- a song in a setlist twice goes on from where it was ---")
st = load3()
st.set = 1
st.sets[1].entries[#st.sets[1].entries + 1] = { song = st.sets[1].entries[1].song }
st.sets[1].entries[#st.sets[1].entries + 1] = { song = st.sets[1].entries[2].song }
R.key(st, 4)
last_section(st)
R.press(st, 2)
equal("⛔ from the fourth entry, the fifth", st.at_entry, 5)

print("\n--- the phone's sections: a tap cues, the arrows step ---")
st = song({ "a", "b", "c" })
equal("stopped, a tap starts the section at once, and selects it",
      { restores(R.phone_cmds.cue(st, { 2 })), st.selected.name }, { { "drums 2" }, "b" })
equal("... the section playing, tapped while stopped, does nothing", R.phone_cmds.cue(st, { 2 }), {})
R.start(st)
equal("playing, a tap queues it for the bar", { R.phone_cmds.cue(st, { 3 }), st.queued.name, st.selected.name },
      { {}, "c", "c" })
equal("⛔ ... the section playing, tapped, takes the queue back, and doesn't start again",
      { R.phone_cmds.cue(st, { 2 }), st.queued, st.selected.name, R.bar(st) }, { {}, nil, "b", {} })
equal("a row that isn't there does nothing", { R.phone_cmds.cue(st, { 9 }), st.selected.name }, { {}, "b" })
R.phone_cmds.step(st, { 1 })
equal("⛔ the arrow on queues the next from the one playing", st.queued.name, "c")
equal("... on from c, the last, nothing", { R.phone_cmds.step(st, { 1 }), st.queued.name }, { {}, "c" })
R.phone_cmds.step(st, { -1 })
R.phone_cmds.step(st, { -1 })
equal("... back twice from the one queued: a", st.queued.name, "a")
equal("... back from the first, nothing", { R.phone_cmds.step(st, { -1 }), st.queued.name }, { {}, "a" })
equal("... the selection stays where it was", st.selected.name, "b")
st = load3()
st.set = 1
R.key(st, 1)
R.start(st)
R.key(st, 2)
R.phone_cmds.cue(st, { 2 })
equal("⛔ a section tapped takes the place of a song queued", { st.pending, st.queued.name }, { nil, "y" })
R.key(st, 2)
R.phone_cmds.step(st, { 1 })
equal("⛔ ... and so does an arrow", { st.pending, st.queued.name }, { nil, "z" })

print("\n--- the song loaded, tapped, takes back a song queued ---")
st = load3()
st.set = 1
R.key(st, 2)
R.start(st)
R.key(st, 3)
equal("night drive queued", st.pending.rec.song.name, "night drive")
equal("⛔ song 1's row tapped: nothing queued, and song 1 plays on",
      { R.songs_cmds.entry(st, { 2 }), st.pending, st.cur.id, R.bar(st) }, { {}, nil, 1, {} })

print("\n--- a setlist entry goes on to the next song, or waits ---")
st = load3()
st.set = 1
equal("each entry waits at first", { st.sets[1].entries[1].on, st.sets[1].entries[2].on }, { nil, nil })
R.songs_cmds.on(st, { 1, 1 })
equal("on <n> 1: entry 1 goes on", st.sets[1].entries[1].on, true)
equal("... its words say so on the phone", R.lists(st)[7 + 1], "unsaved · goes on")
equal("⛔ ... the index writes it, and reads it back; a word from before, how an entry started, is not on",
      { R.index_text(st):match("entry 7 on\n") ~= nil, R.parse_index(R.index_text(st)).sets[1].entries[1].on,
        R.parse_index(ixt).sets[1].entries[2].on }, { true, true, nil })
equal("... undo takes it back, an edit", { R.undo(st), st.sets[1].entries[1].on }, { {}, nil })
R.redo(st)
R.key(st, 1)
R.start(st)
st.cur.song.sections[3].length = 1
last_section(st)
equal("lantern's last section, of one cycle: the bar moves the song", R.moves_at_bar(st), true)
out = at_one(R.bar(st))
equal("⛔ ... and loads song 1, the next entry, at its section 1", { out[1], st.cur.id, st.at_entry,
      R.index(st, st.playing) }, { { "err", "info", { "u_song", "loaded-song-1" } }, 1, 2, 1 })
st.cur.song.sections[2].length = 1
last_section(st)
equal("⛔ song 1's entry waits: its last section plays on", { R.moves_at_bar(st), R.bar(st), st.cur.id },
      { false, {}, 1 })
R.key(st, 1)
R.bar(st)
st.cur.song.sections[3].length = 0
last_section(st)
equal("⛔ a last section that loops waits, whatever its entry", { R.moves_at_bar(st), R.bar(st), st.cur.id },
      { false, {}, 7 })
R.songs_cmds.on(st, { 1, 0 })
equal("on <n> 0: it waits again", st.sets[1].entries[1].on, nil)
R.songs_cmds.on(st, { 3, 1 })
R.key(st, 3)
R.bar(st)
st.cur.song.sections[1].length = 1
last_section(st)
equal("the setlist's last entry, on, has no next: it waits", { R.moves_at_bar(st), R.bar(st), st.cur.id },
      { false, {}, 3 })

print("\n--- the section selected's settings: the third column ---")
-- c_steps' own save and restore, so the places u_song reads and sets are the ones the drums hold.
local C = dofile(DIR .. "c_steps.lua")
local function drums(num_, den, last, swing, drunk)
  local cs = C.new(1, 1)
  cs.num, cs.den, cs.last, cs.swing, cs.drunk = num_, den, last, swing, drunk
  return C.save(cs)[3]
end
local function heard(a)
  local cs = C.new(1, 1)
  C.restore(cs, a)
  return { cs.num, cs.den, cs.last, cs.swing, cs.drunk }
end
equal("⛔ a section's settings, read where c_steps' save puts the time, and the tempo, in the order the column has them",
      R.settings({ parts = { drums = drums(7, 8, 12, 61, 33), tempo = { 97 } } }), { 7, 8, 12, 97, 61, 33 })
equal("... -1 for each it holds none of", R.settings({ parts = {} }), { -1, -1, -1, -1, -1, -1 })
st = song({ "a", "b", "c" })
for i, x in ipairs(st.cur.song.sections) do
  x.parts.drums, x.parts.tempo = drums(4, 4, 16, 50 + i, 0), { 100 + i }
end
local sb, sc = st.cur.song.sections[2], st.cur.song.sections[3]
local was_b = sb.parts.drums
R.select(st, 2)
local l = R.lists(st)
equal("⛔ the lists end with the section selected's settings, not the playing one's",
      { table.unpack(l, #l - 5, #l) }, { 4, 4, 16, 102, 52, 0 })
local out = R.phone_cmds.set(st, { "tempo", 140 })
equal("⛔ set, the section selected not playing: its tempo is set as it holds it, and nothing is heard",
      { sb.parts.tempo[1], st.playing.parts.tempo[1], out, #st.undo, st.cur.dirty }, { 140, 101, {}, 1, true })
R.phone_cmds.mark(st)
R.phone_cmds.set(st, { "swing", 70 })
R.phone_cmds.set(st, { "swing", 72 })
R.phone_cmds.set(st, { "last", 9 })
R.phone_cmds.set(st, { "num", 5 })
R.phone_cmds.set(st, { "drunk", 40 })
R.phone_cmds["mark-end"](st)
equal("⛔ ... each of the time's, and c_steps restores the section as set, its pattern as it was",
      { heard(sb.parts.drums), #st.undo, sb.parts.drums[1] == was_b[1] }, { { 5, 4, 9, 72, 40 }, 2, true })
equal("... the part a new table: the snapshot keeps the old", was_b[580], 52)
l = R.lists(st)
equal("... and the lists say so", { table.unpack(l, #l - 5, #l) }, { 5, 4, 9, 140, 72, 40 })
out = R.phone_cmds.undo(st)
equal("⛔ undo: the bar's sets back as one, and nothing heard, the section not playing",
      { heard(sb.parts.drums), sb.parts.tempo[1], out }, { { 4, 4, 16, 52, 0 }, 140, {} })
R.phone_cmds.undo(st)
equal("... and the set before it", sb.parts.tempo[1], 102)
R.select(st, 1)
local pd = st.playing.parts.drums
R.phone_cmds.set(st, { "tempo", 150 })
R.phone_cmds.set(st, { "swing", 75 })
equal("⛔ the section playing, selected: a set is nothing, its owners set it as it plays",
      { st.playing.parts.tempo[1], st.playing.parts.drums == pd, #st.undo }, { 101, true, 0 })
R.select(st, 3)
sc.parts.drums, sc.parts.tempo = nil, nil
R.phone_cmds.set(st, { "swing", 60 })
equal("a section holding no drums: a set of the time is nothing, the part the owner's whole state",
      { sc.parts.drums, #st.undo }, { nil, 0 })
R.phone_cmds.set(st, { "tempo", 90 })
equal("... but its tempo, the whole of its part, is given", { sc.parts.tempo, #st.undo }, { { 90 }, 1 })
R.phone_cmds.set(st, { "nothing", 3 })
R.phone_cmds.set(st, { "tempo", "fast" })
equal("a setting it doesn't know, or no number: nothing", { sc.parts.tempo, #st.undo }, { { 90 }, 1 })

print("\n--- a section starts on the 1 ---")
-- The old section's last step plays out at its own tempo (Brendan, 2026-11-05): "the next section
-- begins just a fraction of a second too early".
st = R.new()
st.cur.song.sections[1].parts = { drums = { 1 }, tempo = { 100 }, melody = { 3 } }
st.running, st.queued = true, st.cur.song.sections[1]
equal("⛔ the bar, running: the pattern now, the melody to read ahead, and it and the tempo held for step 1",
      restores(R.bar(st)), { "drums 1", "stage melody 3" })
equal("⛔ ... and step 1 lets them go, the melody's as a commit of what it read", restores(R.one(st)),
      { "commit melody", "tempo 100" })
equal("... once", R.one(st), {})
st.running, st.queued = false, st.cur.song.sections[1]
equal("⛔ stopped, everything at once", restores(R.stop(st)),
      { "drums 1", "melody 3", "tempo 100" })

print("\n--- what every start says, and a song's own parts ---")
-- Every outgoing restore, its key first, in order.
local function keys(out)
  local k = {}
  for _, e in ipairs(out) do if e[1] == "state" then k[#k + 1] = e[3][1] end end
  return k
end
st = R.new()
R.put(st, { "drums", 1 })
out = R.load(st, nil, nil)
equal("⛔ a song with no saved patches or sampler's sound and a section with no patches, sounds or controls in play still say "
      .. "so: the song's first, then the section's patches and their sounds before the rest; without them the "
      .. "last song's and section's would stay",
      { table.unpack(keys(out), 1, 9) }, { "song-patches", "sampler", "sampler-2", "sampler-3", "sampler-4", "patches", "presets", "sounds", "perform" })
st = R.new()
st.cur.song.sections[1].parts = { drums = { 1 }, perform = { "slider-1", "tempo", 0, 0, 0.5 } }
st.queued = st.cur.song.sections[1]
out = R.stop(st)
equal("... a section that holds some says only that", (function()
  local n = 0
  for _, k in ipairs(keys(out)) do if k == "perform" then n = n + 1 end end
  return n
end)(), 1)
st = R.new()
R.load(st, nil, nil)
equal("nothing unsaved before a song part is put", R.unsaved(st), false)
R.put_song(st, { "song-patches", "pad", "saw", 0 })
equal("⛔ put song song-patches: the song holds it, not the section playing, and it shows as unsaved",
      { st.cur.song.parts["song-patches"], st.playing.parts["song-patches"], R.unsaved(st) },
      { { "pad", "saw", 0 }, nil, true })
local text = R.text(st.cur.song)
equal("⛔ ... and is saved between the song's name and its first section",
      text, "song song 1\nsong-patches pad saw 0\nsection 1 0 section 1\n")
equal("⛔ ... and reads back as the song's", R.parse(text).parts, { ["song-patches"] = { "pad", "saw", 0 } })
equal("... with its sections no different", R.parse(text).sections[1].parts, {})
out = R.revert(st)
equal("⛔ revert takes it back and says so: no saved patches in the saved song, so an empty restore",
      { st.cur.song.parts["song-patches"], R.unsaved(st), keys(out)[1] }, { nil, false, "song-patches" })
R.put_song(st, { "song-patches", "a", "fm", 0 })
R.save(st)
equal("once saved it is not unsaved, and the same atoms put back leave it that way",
      { R.unsaved(st), R.put_song(st, { "song-patches", "a", "fm", 0 }), R.unsaved(st) }, { false, {}, false })
R.put_song(st, { "song-patches", "b", "fm", 0 })
out = R.revert(st)
equal("... and a revert restores what was saved", (function()
  for _, e in ipairs(out) do if e[3] and e[3][1] == "song-patches" then return e[3] end end
end)(), { "song-patches", "a", "fm", 0 })

print("\n--- a section's patches ---")
local V1 = { "drums", "sequencer", "kit" }
local V2 = { "lead", "melody", "saw" }
st = R.new()
R.load(st, nil, nil)
out = R.seed_section(st, { "patches", table.unpack(V1) })
equal("⛔ put seed-section patches: the section playing holds them, and what's saved of it, so nothing is unsaved",
      { out, st.playing.parts.patches, st.cur.saved.sections[1].parts.patches, st.cur.song.parts.patches, R.unsaved(st),
        st.cur.write_saved }, { {}, V1, V1, nil, false, true })
R.put(st, { "sounds", 1, "-", "kit", 0 })
R.add(st)
equal("⛔ copy: the selected one as it's saved, so not the sounds put since",
      { st.cur.song.sections[2].parts.patches, st.cur.song.sections[2].parts.sounds }, { V1, nil })
R.delete(st)
R.select(st, 1)
R.save(st)
R.add(st)
equal("... and once saved, a copy of its patches and sounds",
      { st.cur.song.sections[2].parts.patches, st.cur.song.sections[2].parts.sounds }, { V1, { 1, "-", "kit", 0 } })
R.blank(st)
equal("⛔ blank: after the selected one, \"section 1\" and \"section 2\" taken, so \"section 3\"; no patches, no sounds, no length, "
      .. "selected", { #st.cur.song.sections, st.cur.song.sections[3].name, st.cur.song.sections[3].parts.patches,
      st.cur.song.sections[3].parts.sounds, st.cur.song.sections[3].length, st.selected == st.cur.song.sections[3] },
      { 3, "section 3", R.NO_PATCHES, nil, 0, true })
R.delete(st)
R.select(st, 2)
st.cur.song.sections[2].parts.patches = V2
st.cur.song.sections[2].parts.tempo = { 90 }
st.cur.song.sections[2].parts.tweaks = { 0, 1, 0, 0, 0, 0, 0, 0 }
out = R.go(st, st.cur.song.sections[2])
st.cur.song.sections[2].parts.tweaks = nil
equal("⛔ a section starting says its patches first, then the presets their sounds came from, then their sounds, "
      .. "then the rest: what follows plays on them",
      { table.unpack(keys(out), 1, 6) }, { "patches", "presets", "sounds", "perform", "tweaks", "tempo" })
equal("⛔ ... whether each row's knobs reset, row 1's first", out[5][3], { "tweaks", 0, 1, 0, 0, 0, 0, 0, 0 })
equal("... the patches its own", out[1][3], { "patches", table.unpack(V2) })
R.start(st)
st.queued = st.cur.song.sections[1]
out = R.bar(st)
equal("⛔ playing, the patches and their sounds wait for the next step 1 with the tempo, so the last step plays "
      .. "out on the old section's", { keys(out), { table.unpack(keys(R.one(st)), 1, 4) } },
      { { "perform" }, { "patches", "presets", "sounds", "tweaks" } })
R.stop(st)
local old = "song old\nvoices a keys fm\nsounds 1 - fm 0\nkit 1 2\nsection 1 0 one\ndrums 1\n"
            .. "section 2 0 two\nvoices b keys saw\n"
st = R.new()
R.load(st, old, old)
equal("⛔ a song saved while its patches were the song's, as voices: each section with none takes them, and their sounds, "
      .. "and the song lets go of them, keeping what is still its own",
      { st.cur.song.sections[1].parts.patches, st.cur.song.sections[2].parts.patches, st.cur.song.sections[2].parts.sounds,
        st.cur.song.parts.patches, st.cur.song.parts.sounds, st.cur.song.parts.sampler, R.unsaved(st) },
      { { "a", "keys", "fm" }, { "b", "keys", "saw" }, { 1, "-", "fm", 0 }, nil, nil, { 1, 2 }, false })
equal("... and both its files are written again, as it is now", { st.cur.dirty, st.cur.write_saved }, { true, true })
old = "song old\npatches pad saw 0\nkit 1 2\nsection 1 0 one\nvoices a keys fm\n"
      .. "section 2 0 two\nvoices b keys saw\n"
st = R.new()
out = R.load(st, old, old)
equal("⛔ a song saved before 2026-11-29: its saved patches, then patches, are its song-patches, and each "
      .. "section's voices its patches",
      { st.cur.song.parts["song-patches"], st.cur.song.parts.patches, st.cur.song.sections[1].parts.patches,
        st.cur.song.sections[2].parts.patches, st.cur.song.sections[1].parts.voices, R.unsaved(st) },
      { { "pad", "saw", 0 }, nil, { "a", "keys", "fm" }, { "b", "keys", "saw" }, nil, false })
equal("... restored under the new names", (function()
  local r = {}
  for _, e in ipairs(out) do
    if e[1] == "state" and (e[3][1] == "song-patches" or e[3][1] == "patches") then r[#r + 1] = e[3] end
  end
  return r
end)(), { { "song-patches", "pad", "saw", 0 }, { "patches", "a", "keys", "fm" } })
equal("... and saved under them, a kit's sound as the sampler's (2026-12-05)", R.text(st.cur.song), "song old\nsampler 1 2\nsong-patches pad saw 0\n"
      .. "section 1 0 one\npatches a keys fm\nsection 2 0 two\npatches b keys saw\n")
local both = R.parse("song both\npatches old fm 0\nsong-patches new fm 0\nsection 1 0 one\npatches n keys fm\n"
                     .. "voices o keys saw\n")
equal("⛔ a part under its new name beats one under its old, whichever comes first",
      { both.parts["song-patches"], both.sections[1].parts.patches }, { { "new", "fm", 0 }, { "n", "keys", "fm" } })

print("\n--- the whole lists ---")
st = load3()
st.set = 1
R.entry_select(st, 2)
local li = R.lists(st)
equal("the setlist chosen and how many, then their names", { li[1], li[2], li[3], li[4] }, { 1, 2, "friday at the bell", "set 1" })
equal("... the entry selected, how many and each its song", { li[5], li[6], li[7] }, { 2, 3, "lantern" })
R.songs_cmds.choose(st, { 2 })
equal("choose: another setlist, by its place", { st.set, R.lists(st)[1] }, { 2, 2 })
print("\n--- each patch's knobs, reset or kept ---")
local secs = st.cur.song.sections
local function keeps() local t = {} for i, x in ipairs(secs) do t[i] = table.concat(R.keeps(x)) end return t end
equal("a section that holds none resets every patch", keeps()[1], "00000000")
R.phone_cmds.tweaks(st, { 2, 3, 1 })
equal("⛔ tweaks <section> <row> 1: that section's patch on that row keeps its knobs, and no other",
      { keeps(), st.cur.dirty }, { { "00000000", "00100000" }, true })
local li2 = R.lists(st)
equal("... said by the lists, after the section's name, length and unsaved",
      { table.unpack(li2, #li2 - SET - 9, #li2 - SET - 2) }, { 0, 0, 1, 0, 0, 0, 0, 0 })
R.phone_cmds.tweaks(st, { 1, 0, 1 })
equal("row 0: every patch in the section", keeps(), { "11111111", "00100000" })
R.phone_cmds.tweaks(st, { 0, 0, 0 })
equal("⛔ section 0, row 0: every patch in every section, the all", keeps(), { "00000000", "00000000" })
R.phone_cmds.tweaks(st, { 0, 5, 1 })
equal("section 0: that row's patch in every section", keeps(), { "00001000", "00001000" })
equal("one out of range: nothing", { R.phone_cmds.tweaks(st, { 3, 1, 1 }), R.phone_cmds.tweaks(st, { 1, 9, 1 }), keeps() },
      { {}, {}, { "00001000", "00001000" } })
secs[1].parts.tweaks = { 1 }
equal("⛔ a section saved with one for all its patches has it for each", keeps()[1], "11111111")
local pl = st.playing
pl.parts.tweaks = { 0, 1, 0, 0, 1, 0, 0, 0 }
st.cur.dirty = false
equal("⛔ rows 2 5, from u_patches: the keeps of the section playing follow its patches, the rows between closing up",
      { R.internal.rows(st, { 2, 5 }), table.concat(R.keeps(pl)), st.cur.dirty }, { {}, "00011000", true })
pl.parts.tweaks = nil
st.cur.dirty = false
equal("... a section that holds none resets them all, which a move doesn't change",
      { R.internal.rows(st, { 2, 5 }), pl.parts.tweaks, st.cur.dirty }, { {}, nil, false })
equal("⛔ every engine's part waits for the one, the eighth's too", R.ON_THE_ONE["melody-8"], true)
out = R.phone_cmds.select(st, { 1 })
out = R.stop(st)
st.queued = nil

print("\n--- the songs tab's load ---")
st = load3()
st.set = 1
R.start(st)
equal("load: the selected song, the one loaded, its section 1 queued for the bar",
      { R.song_load(st), st.pending.rec.id }, { {}, 3 })

print("\n--- the setlists tab ---")
st = load3()
st.set = 1
R.entry_select(st, 2)
R.songs_cmds.up(st)
equal("move up: the entry a place earlier, its key with it, still selected",
      { entries(st), st.entry }, { { "song 1", "lantern", "night drive" }, 1 })
equal("... from the top, nothing", { R.songs_cmds.up(st), st.entry }, { {}, 1 })
R.songs_cmds.down(st)
R.songs_cmds.down(st)
equal("move down, twice", { entries(st), st.entry }, { { "lantern", "night drive",
      "song 1" }, 3 })
equal("⛔ the keys follow the order: key 3 is song 1 now", (function()
  R.start(st); R.key(st, 3); return st.pending.rec.id end)(), 1)
R.stop(st)
R.entry_remove(st)
equal("remove: the entry goes, and the one now in its place, here the last, is selected",
      { entries(st), st.entry }, { { "lantern", "night drive" }, 2 })
R.set_new(st)
equal("new set: an empty setlist after the one chosen, set 2, chosen",
      { #st.sets, st.set, st.sets[2].name, entries(st), st.entry }, { 3, 2, "set 2", {}, 0 })
equal("... the keys play nothing from it", R.key(st, 1), {})
R.set_rename(st, { "Saturday" })
equal("its name from the name tab", st.sets[2].name, "saturday")
for _, id in ipairs({ 3, 1, 7, 3, 1, 7, 3 }) do
  R.songs_cmds.add(st, { (function() for i, r in ipairs(st.songs) do if r.id == id then return i end end end)() })
end
equal("seven entries, the one selected the song loaded's first", { #st.sets[2].entries, st.entry,
      st.sets[2].entries[st.entry].song == st.cur }, { 7, 2, true })
R.songs_cmds.choose(st, { 3 })
equal("choose: the setlist chosen, the song loaded's entry selected",
      { st.set, st.entry, st.sets[st.set].name }, { 3, 1, "set 1" })
equal("... a setlist that isn't there changes nothing", { R.songs_cmds.choose(st, { 9 }), st.set },
      { {}, 3 })
R.songs_cmds.choose(st, { 2 })
equal("... and back, the song loaded's first entry again", { st.set, st.sets[2].entries[st.entry].song == st.cur,
      st.entry == (function() for i, e in ipairs(st.sets[2].entries) do if e.song == st.cur then return i end end end)() },
      { 2, true, true })

print("\n--- the lists: the setlists and the songs ---")
st = load3()
st.set = 1
R.start(st)
R.put(st, { "tempo", 91 })
R.songs_cmds.entry(st, { 3 })
R.key(st, 2)
local ph = R.lists(st)
equal("the setlist chosen and how many, their names, the entry selected and how many",
      { table.unpack(ph, 1, 6) }, { 1, 2, "friday at the bell", "set 1", 3, 3 })
equal("... each entry its song and words: unsaved, queued, loaded and unsaved",
      { table.unpack(ph, 7, 12) }, { "lantern", "unsaved", "song 1", "next bar", "night drive",
      "loaded · unsaved" })
equal("the song selected and how many, each its name and words",
      { table.unpack(ph, 13, 20) }, { 1, 3, "night drive", "loaded · unsaved", "song 1",
      "next bar", "lantern", "unsaved" })
for _ = 1, 5 do R.song_new(st) end
ph = R.lists(st)
equal("eight songs, every one in the lists, each new one after the one selected and the setlist's last entry, "
      .. "playing, none loaded: the song selected is still the one loaded, at its entry",
      { ph[24], ph[23], ph[6], ph[5], st.cur.song.name, #ph },
      { 8, 1, 8, 3, "night drive", 22 + 2 + 16 + 6 + 11 * #st.cur.song.sections + 2 + SET })

print("\n--- the record, the one place a song lives ---")
-- A song's draft, saved copy, next section id and files to write are its record's, loaded or not
-- (2026-11-28): st kept a copy of the loaded song's, put back by hand, and a missed put back lost
-- a write after a power cut.
do
  local function mirrored(s)
    local out = {}
    for _, k in ipairs({ "song", "saved", "next_id", "dirty", "write_saved" }) do
      if s[k] ~= nil then out[#out + 1] = k end
    end
    return out
  end
  local s = R.new()
  local seen = { mirrored(s) }
  R.load(s, nil, nil)
  seen[2] = mirrored(s)
  R.song_new(s)
  seen[3] = mirrored(s)
  local out = R.song_delete(s)
  seen[4] = mirrored(s)
  equal("⛔ st holds none of a song: at R.new, the load, a song loaded, a song deleted", seen,
        { {}, {}, {}, {} })
  equal("... the song loaded deleted, the one in its place loads as a key would load it",
        { s.cur.song.name, out[1] }, { "song 1", { "err", "info", { "u_song", "loaded-song-1" } } })
end

print("\n--- the Pd face ---")
local tmp = os.tmpname()
os.remove(tmp)
assert(os.execute("mkdir -p " .. tmp))
local class = T.load_class(DIR .. "u_song-lua.pd_lua", DIR)
local o = T.new(class, { tmp })
local function phone(sent)
  for _, e in ipairs(sent) do if e[1] == 2 and e[2] == "lists" then return e[3] end end
end
-- Whether the song loaded is unsaved, as the phone's lists say it, nil when none went: the phone's
-- save and discard follow it.
local function unsaved_of(sent)
  local a = phone(sent)
  if not a then return nil end
  local i = 2 + a[2] + 1
  i = i + 2 + 2 * a[i + 1]
  i = i + 2 + 2 * a[i + 1]
  return a[i + 1]
end
local function file(name)
  local fh = io.open(tmp .. "/" .. name)
  if not fh then return nil end
  local t = fh:read("a")
  fh:close()
  return t
end
local sent = T.send(o, 3, "init", {})
equal("init: the top row's lamps and the phone's lists, once each, then the proof bang",
      { sent[1], sent[2][1], sent[2][2], sent[3], #sent },
      { { 1, "top", { D, D, P, D, D, D, D, D } }, 2, "lists", { 5, "bang", {} }, 3 })
equal("a put the lamps don't show sends nothing", T.send(o, 3, "put", { "drums", 7 }), {})
sent = T.send(o, 3, "flush", {})
equal("⛔ the draft's timer before the load writes nothing", { sent, file("cut-it-song-draft.txt") },
      { {} })
sent = T.send(o, 3, "load", {})
equal("the load, with no files: section 1 starts, out the third outlet to the state bus",
      first_restore(sent), { 3, "restore", { "drums", 7 } })
equal("... and both files are written, the song as it is",
      { file("cut-it-song.txt"), file("cut-it-song-draft.txt") },
      { "song song 1\nsection 1 0 section 1\ndrums 7\n",
        "song song 1\nsection 1 0 section 1\ndrums 7\n" })
T.send(o, 3, "put", { "drums", 8 })
equal("a change: the phone's lists say unsaved", unsaved_of(o.sent), 1)
T.send(o, 3, "flush", {})
equal("the draft's timer writes the draft, and the saved song stays",
      { file("cut-it-song-draft.txt"), file("cut-it-song.txt") },
      { "song song 1\nsection 1 0 section 1\ndrums 8\n",
        "song song 1\nsection 1 0 section 1\ndrums 7\n" })
sent = T.send(o, 2, "copy", {})
equal("⛔ a phone command first asks the parts for what they hold back: sync on the state bus",
      sent[1], { 3, "sync", {} })
table.remove(sent, 1)
local ph = phone(sent)
equal("the phone's copy: the phone's lists, two sections, the copy selected, its name",
      { ph[17], ph[16], ph[29] }, { 2, 2, "section 2" })
equal("... and the top row's second section, and the forward arrow", sent[1],
      { 1, "top", { D, A, P, S, D, D, D, D } })
sent = T.send(o, 1, "top", { 4 })
equal("⛔ a press first asks the parts for what they hold back, before section 2 starts",
      sent[1], { 3, "sync", {} })
table.remove(sent, 1)
equal("the top row's button 4, stopped: section 2, a copy of section 1 as saved, starts", first_restore(sent),
      { 3, "restore", { "drums", 7 } })
sent = T.send(o, 2, "songs", { "save" })
equal("the phone's save: nothing unsaved", unsaved_of(sent), 0)
equal("⛔ ... the parts asked first for what they hold back, and told after that the song is saved",
      { sent[1], (function()
        for _, e in ipairs(sent) do if e[2] == "saved" then return e end end
      end)() }, { { 3, "sync", {} }, { 3, "saved", {} } })
equal("... and both files are the song", { file("cut-it-song.txt") == file("cut-it-song-draft.txt"),
      select(2, file("cut-it-song.txt"):gsub("\nsection ", "")) }, { true, 2 })
T.send(o, 3, "put", { "drums", 9 })
local o2 = T.new(class, { tmp })
T.send(o2, 3, "init", {})
T.send(o2, 3, "load", {})
equal("⛔ a reload before the draft is flushed: the saved song, which is all the files hold",
      R.text(o2.state.cur.song), "song song 1\nsection 1 0 section 1\ndrums 8\nsection 2 0 section 2\n"
      .. "drums 7\n")
T.send(o, 3, "flush", {})
local o3 = T.new(class, { tmp })
T.send(o3, 3, "init", {})
sent = T.send(o3, 3, "load", {})
equal("⛔ after the flush, a reload has the draft, its change unsaved",
      { o3.state.cur.song.sections[2].parts.drums, unsaved_of(sent) }, { { 9 }, 1 })
equal("... and section 1 starts", first_restore(sent), { 3, "restore", { "drums", 8 } })
sent = T.send(o3, 2, "songs", { "revert" })
equal("the phone's discard: back to the save, nothing unsaved",
      { unsaved_of(sent), o3.state.cur.song.sections[2].parts.drums }, { 0, { 7 } })
equal("⛔ STOP first asks the parts for what they hold back, since it can start a queued section",
      T.send(o3, 3, "stop", {})[1], { 3, "sync", {} })
equal("a message the store does not know is fail u_song bad-selector",
      T.send(o3, 2, "shuffle", {}), { { 3, "sync", {} }, { 4, "fail", { "u_song", "bad-selector" } } })
local lost = T.new(class, { tmp .. "/nowhere" })
T.send(lost, 3, "init", {})
sent = T.send(lost, 3, "load", {})
local fails = {}
for _, e in ipairs(sent) do if e[1] == 4 then fails[#fails + 1] = e end end
equal("⛔ a file that can't be written is fail u_song write-failed, not silence",
      fails, { { 4, "fail", { "u_song", "write-failed" } }, { 4, "fail", { "u_song",
      "write-failed" } } })
os.execute("rm -rf " .. tmp)

-- Several songs on disk: song 1 as it was before there were several, then a song made, loaded
-- from a key and a flush of each, a reload, and a song deleted.
tmp = os.tmpname()
os.remove(tmp)
assert(os.execute("mkdir -p " .. tmp))
local function put_file(name, text)
  local w = assert(io.open(tmp .. "/" .. name, "w"))
  w:write(text)
  w:close()
end
local one = "song song 1\nsection 1 0 intro\ndrums 1\ntempo 100\n"
put_file("cut-it-song.txt", one)
put_file("cut-it-song-draft.txt", one)
o = T.new(class, { tmp })
T.send(o, 3, "init", {})
sent = T.send(o, 3, "load", {})
equal("⛔ a state directory from before several songs: its one song is song 1, as it stands",
      { o.state.cur.id, o.state.cur.song.name, #o.state.songs, file("cut-it-songs.txt") },
      { 1, "song 1", 1 })
T.send(o, 3, "flush", {})
equal("... and the first flush writes the index, song 1 the first setlist's opener",
      file("cut-it-songs.txt"), "next 2\ncurrent 1\nchosen 1\nsong 1\nset set 1\nentry 1\n")
equal("... song 1's files as they were", { file("cut-it-song.txt"), file("cut-it-song-draft.txt") },
      { one, one })
sent = T.send(o, 2, "songs", { "new" })
equal("⛔ songs new, from the phone, stopped: after a sync the new song loads, and the phone's "
      .. "lists have it the setlist's last entry and selected, of two songs",
      { sent[1], o.state.cur.id, { table.unpack(phone(sent), 4, 11) } },
      { { 3, "sync", {} }, 2, { 2, 2, "song 1", "-", "song 2", "loaded", 2, 2 } })
equal("... its two files written at once, named for its id",
      { file("cut-it-song-2.txt"), file("cut-it-song-2-draft.txt") },
      { "song song 2\nsection 1 0 section 1\npatches" .. string.rep(" -", 24) .. "\n",
        "song song 2\nsection 1 0 section 1\npatches" .. string.rep(" -", 24) .. "\n" })
T.send(o, 1, "key", { 1 })
T.send(o, 3, "put", { "tempo", 120 })
sent = T.send(o, 1, "key", { 2 })
local held
for _, m in ipairs(sent) do
  if m[1] == 3 and m[2] == "restore" and m[3][1] == "patches" then held = #m[3] end
end
equal("key 2, stopped: song 2 loads, its blank section 1 restored, its patches none",
      { o.state.cur.id, held, first_restore(sent) }, { 2, 25, nil })
equal("... nothing unsaved, since song 2 is as saved", unsaved_of(sent), 0)
T.send(o, 3, "flush", {})
equal("⛔ the flush writes song 1's draft, its change kept, and the index, song 2 loaded",
      { file("cut-it-song-draft.txt"), file("cut-it-song.txt"), file("cut-it-songs.txt") },
      { "song song 1\nsection 1 0 intro\ndrums 1\ntempo 120\n", one,
        "next 3\ncurrent 2\nchosen 1\nsong 1\nsong 2\nset set 1\nentry 1\n"
        .. "entry 2\n" })
o2 = T.new(class, { tmp })
T.send(o2, 3, "init", {})
sent = T.send(o2, 3, "load", {})
local ss = phone(sent)
equal("⛔ a reload: both songs, song 2 loaded, song 1 unsaved", { o2.state.cur.id, ss[12], ss[13],
      ss[14], ss[15] }, { 2, "song 1", "unsaved", "song 2", "loaded" })
sent = T.send(o2, 1, "key", { 1 })
equal("⛔ key 1 loads song 1 again, its change still unsaved",
      { unsaved_of(sent), o2.state.cur.song.sections[1].parts.tempo }, { 1, { 120 } })
sent = T.send(o2, 2, "songs", { "select", 2 })
sent = T.send(o2, 2, "songs", { "delete" })
equal("songs delete: song 2's files go", { file("cut-it-song-2.txt"), file("cut-it-song-2-draft.txt"),
      phone(sent)[9] }, { nil, nil, 1 })
equal("an unknown songs command is fail u_song bad-selector",
      T.send(o2, 2, "songs", { "shuffle" }), { { 3, "sync", {} }, { 4, "fail",
      { "u_song", "bad-selector" } } })
local refused = { { 3, "sync", {} }, { 4, "fail", { "u_song", "bad-selector" } } }
equal("⛔ the pagers went with the TouchOSC layout: page, songs page and songs set are refused",
      { T.send(o2, 2, "page", { 1 }), T.send(o2, 2, "songs", { "page", 1 }),
        T.send(o2, 2, "songs", { "set", 1 }) }, { refused, refused, refused })
T.send(o2, 3, "start", {})
sent = T.send(o2, 2, "songs", { "new" })
equal("⛔ playing, songs new: the new song waits for the bar, as its key would ask: the next arrow "
      .. "blinks blue, nothing loads",
      { sent[2], o2.state.cur.id }, { { 1, "top", { R.ARROW, R.NEXT_QUEUED, P, D, D, D, D, D } }, 1 })
equal("... its key, asked while it waits, changes nothing", T.send(o2, 1, "key", { 2 })[2], nil)
sent = T.send(o2, 3, "bar", {})
equal("⛔ the bar: the parts asked to sync, since it moves the song, then the song loads, and the log "
      .. "says which", { sent[1], sent[2], o2.state.cur.id },
      { { 3, "sync", {} }, { 4, "info", { "u_song", "loaded-song-2" } }, 3 })
os.execute("rm -rf " .. tmp)

print("\n--- a bar's restores go one at a time ---")
-- All at once on the old section's last step they were past the Organelle's 6 ms audio buffer, a glitch at
-- the change (Brendan, 2026-12-04); nothing they change is heard before step 1.
tmp = os.tmpname()
os.remove(tmp)
assert(os.execute("mkdir -p " .. tmp))
put_file("cut-it-song.txt", "song song 1\nsection 1 0 a\ndrums 1\ndrums-2 2\nmelody 3\nsynth 4\n"
         .. "section 2 0 b\ndrums 5\ndrums-2 6\nmelody 7\nsynth 8\n")
o = T.new(class, { tmp })
T.send(o, 3, "init", {})
T.send(o, 3, "load", {})
T.send(o, 3, "start", {})
T.send(o, 1, "top", { 4 })
-- What an object sent out the state bus: each restore as its key, then the rest by selector.
local function bus(sent)
  local w = {}
  for _, e in ipairs(sent) do
    if e[1] == 3 then
      w[#w + 1] = e[2] == "restore" and e[3][1] or (e[2] == "stage" or e[2] == "commit") and e[2] .. " " .. e[3][1]
                  or e[2]
    end
  end
  return w
end
equal("⛔ the bar: the parts asked to sync, and no restore yet, its clock set for 2 ms",
      { bus(T.send(o, 3, "bar", {})), o.later_clock.armed }, { { "sync" }, 2 })
equal("⛔ ... each time it comes, one restore, in the order they'd have gone, and it's set again",
      { bus(T.fire(o, o.later_clock)), bus(T.fire(o, o.later_clock)), o.later_clock.armed },
      { { "perform" }, { "drums" }, 2 })
equal("⛔ a put from a part whose restore is still to come is the old section's, and dropped",
      { T.send(o, 3, "put", { "synth", 9 }), o.state.playing.parts.synth }, { {}, { 8 } })
equal("⛔ anything else first sends all that are left, the melody's stage with them, before its sync",
      bus(T.send(o, 2, "length", { 2 }))[1] and { table.unpack(bus(o.sent), 1, 4) },
      { "drums-2", "stage melody", "synth", "sync" })
equal("... and the clock is stopped", { o.later_clock.armed, T.fire(o, o.later_clock) }, {})
o.state.cur.song.name = "renamed"
sent = T.send(o, 3, "one", {})
equal("⛔ step 1: what was held for it, and nothing for the phone, whose lists it can't change",
      { bus(sent), phone(sent) }, { { "patches", "presets", "sounds", "tweaks", "commit melody" } })
equal("... they go with the next thing u_song answers", phone(T.send(o, 3, "recall", { "drums" })) ~= nil, true)
T.send(o, 1, "top", { 3 })
T.send(o, 3, "bar", {})
equal("⛔ a step 1 that comes before they've all gone sends them first, then what it holds",
      bus(T.send(o, 3, "one", {})), { "perform", "drums", "drums-2", "stage melody", "synth", "patches", "presets",
                                      "sounds", "tweaks", "commit melody" })
os.execute("rm -rf " .. tmp)

print("\n--- Lua's collector, on u_song's clock ---")
-- Its own steps ran up to 12 ms on the Organelle, past the 6 ms audio buffer (Brendan, 2026-12-04).
local g = T.new(class, { "/nonexistent" })
T.send(g, 3, "init", {})
equal("⛔ init stops Lua's own collector, and sets u_song's gc clock for 2 ms",
      { collectgarbage("isrunning"), g.gc_clock.armed }, { false, 2 })
local base = collectgarbage("count")
do
  local junk = {}
  for i = 1, 200000 do junk[i] = { i } end
end
local grown, fires = collectgarbage("count"), 0
while collectgarbage("count") > grown / 2 and fires < 20000 do
  T.fire(g, g.gc_clock)
  fires = fires + 1
end
check("⛔ ... the clock collects what's grown, a little each time it comes",
      collectgarbage("count") < grown / 2 and fires > 10, string.format("%.0f KB to %.0f KB in %d", grown,
      collectgarbage("count"), fires))
equal("... and is set again each time", g.gc_clock.armed, 2)
g:finalize()
equal("⛔ the object gone, Lua collects by itself again", collectgarbage("isrunning"), true)
check("(the heap had grown past half again for this)", grown > base * 1.5, grown .. " " .. base)

print("\n--- undo and redo: the songs page's edits ---")
st = song({ "a", "b", "c" })
local function ph(c, ...) return R.phone_cmds[c](st, { ... }) end
local function sg(c, ...) return R.songs_cmds[c](st, { ... }) end
local function counts() return { #st.undo, #st.redo } end
local function said() local l = R.lists(st) return { l[#l - SET - 1], l[#l - SET] } end
equal("a fresh song has nothing to undo or redo, and the lists say so before the settings", { counts(), said() },
      { { 0, 0 }, { 0, 0 } })
ph("select", 2)
ph("name", "bee")
equal("a rename is one edit, and the lists' two before the settings count undo's and redo's",
      { names(st), counts(), said() }, { { "a", "bee", "c" }, { 1, 0 }, { 1, 0 } })
ph("undo")
equal("... undone: the name back, and redo has it", { names(st), counts() },
      { { "a", "b", "c" }, { 0, 1 } })
ph("redo")
equal("... redone", { names(st), counts() }, { { "a", "bee", "c" }, { 1, 0 } })
ph("name", "bee")
ph("select", 1)
equal("an edit that changes nothing is no edit; nor is a tap", counts(), { 1, 0 })
ph("undo")
ph("select", 3)
ph("length", 2)
equal("a new edit clears redo", counts(), { 1, 0 })
ph("length", 3)
ph("length", 4)
equal("cycles dragged on one section is one edit", { st.selected.length, counts() }, { 4, { 1, 0 } })
ph("undo")
equal("... undone to where the drag began", st.selected.length, 0)
ph("redo")

ph("select", 2)
local b = st.cur.song.sections[2]
ph("delete")
equal("a delete", names(st), { "a", "c" })
ph("undo")
equal("... undone: the same section back where it was, its parts, and selected",
      { names(st), st.cur.song.sections[2] == b, b.parts.drums, st.selected == b },
      { { "a", "b", "c" }, true, { 2 }, true })
ph("redo")
equal("... redone", { names(st), st.selected.name }, { { "a", "c" }, "c" })
ph("undo")
ph("select", 1)
out = ph("delete")
equal("the section playing deleted: the one in its place starts", { names(st), restores(out) },
      { { "b", "c" }, { "drums 2" } })
out = ph("undo")
equal("... undone: back, the one that started playing on", { names(st), st.playing.name, restores(out) },
      { { "a", "b", "c" }, "b", {} })

st = song({ "a", "b" })
R.put(st, { "drums", 1, 0, 0, 0 })
ph("mark")
R.put(st, { "drums", 1, 0, 5, 0 })
R.put(st, { "drums", 1, 0, 6, 0 })
ph("mark-end")
equal("what a bar puts between mark and mark-end is one edit", counts(), { 1, 0 })
R.put(st, { "drums", 9, 0, 6, 0 })
out = ph("undo")
equal("⛔ ... undone, only the atoms the bar changed go back: a pattern changed since stays",
      { st.playing.parts.drums, restores(out) }, { { 9, 0, 0, 0 }, { "drums 9 0 0 0" } })
out = ph("redo")
equal("... redone", { st.playing.parts.drums, restores(out) }, { { 9, 0, 6, 0 }, { "drums 9 0 6 0" } })
ph("mark")
ph("mark-end")
equal("a mark with nothing put is no edit", counts(), { 1, 0 })
ph("mark")
R.put(st, { "drums", 9, 0, 7, 0 })
ph("undo")
equal("an undo ends the bar's edit, and undoes it", { st.playing.parts.drums, counts() },
      { { 9, 0, 6, 0 }, { 1, 1 } })

local function removed(id)
  for _, x in ipairs(st.removed) do if x == id then return true end end
  return false
end
st = load3()
st.set = 1
local nd = st.cur
sg("delete")
equal("a song deleted, the one loaded: its files to go, its entries gone, the next loaded",
      { snames(st), removed(3), entries(st), st.cur.id }, { { "song 1", "lantern" }, true,
      { "lantern", "song 1" }, 1 })
nd.write_saved = false
out = ph("undo")
equal("⛔ ... undone: back where it was and in its setlist, its files kept and written again, and "
      .. "loaded again", { snames(st), removed(3), nd.write_saved, entries(st), st.cur == nd,
      restores(out) }, { { "night drive", "song 1", "lantern" }, false, true,
      { "lantern", "song 1", "night drive" }, true, { "drums 1", "tempo 90" } })
st = load3()
sg("new")
local made = st.cur
equal("a new song, loaded", { snames(st), made.song.name }, { { "night drive", "song 2", "song 1",
      "lantern" }, "song 2" })
ph("undo")
equal("... undone: gone, its files to go, the song before loaded again",
      { snames(st), removed(made.id), st.cur.id }, { { "night drive", "song 1", "lantern" }, true, 3 })
ph("redo")
equal("... redone: back, loaded, its files kept", { snames(st), st.cur == made, removed(made.id) },
      { { "night drive", "song 2", "song 1", "lantern" }, true, false })
st = load3()
sg("new")
R.load(st, songtext("song 1", { "a" }), nil, ixt, {})
equal("a load starts the history again", counts(), { 0, 0 })

print("\n--- kit-move: two pads of a kit swapped in every song ---")
do
  local H = dofile(DIR .. "lua-rules.lua")
  -- A sampler line naming kit, and a drum line, each value its own, so a swap that misses one shows.
  local function kitline(kit, base)
    local a = {}
    for k = 1, H.SAMPLER_NAMED_ATOMS - 1 do a[k] = base + k end
    a[H.SAMPLER_NAMED_ATOMS] = kit
    return table.concat(a, " ")
  end
  local function drumline(base)
    local a = {}
    for k = 1, 776 do a[k] = base + k end
    return table.concat(a, " ")
  end
  -- Row 1's patch on engine 1, row 2's on engine 2, the rest none.
  local patches = { "kick", "sequencer", "kit", 1, 0, "hats", "sequencer", "kit", 2, 0 }
  for _ = 3, R.ROWS do for _, x in ipairs({ "-", "-", "-", 0, 0 }) do patches[#patches + 1] = x end end
  patches = table.concat(patches, " ")
  local perform = "knob-1 drums pitch-3 1 0.5 knob-2 drums pitch-3 2 0.25 knob-3 drums vol-10 1 0.75 "
    .. "slider-1 tempo 0 0 0.5"
  local a_text = "song songa\nkit " .. kitline("606", 1000) .. "\nkit-2 " .. kitline("other", 2000)
    .. "\nsection 1 0 one\ndrums " .. drumline(0) .. "\ndrums-2 " .. drumline(5000) .. "\npatches " .. patches
    .. "\nperform " .. perform .. "\n"
  local b_text = "song songb\nsection 1 0 one\ndrums " .. drumline(7000) .. "\n"
  local c_text = "song songc\nkit " .. kitline("other", 3000) .. "\nsection 1 0 one\ndrums " .. drumline(9000) .. "\n"
  local function three()
    local s = R.new()
    R.load(s, a_text, a_text, "next 4\ncurrent 1\nsong 1\nsong 2\nsong 3\n",
      { [2] = { b_text, b_text }, [3] = { c_text, c_text } })
    return s
  end
  local function parts(text) return R.parse(text) end
  local A, B, C = parts(a_text), parts(b_text), parts(c_text)

  local s = three()
  R.phone_cmds.length(s, { 4 })
  local undo_before = #s.undo
  local out = R.kit_move(s, { 606, 3.0, 10.0 }, { "606", "other" })
  local a, b, c = s.songs[1], s.songs[2], s.songs[3]
  equal("⛔ the sampler's line swaps pads 3 and 10, in the draft and the saved song",
        { a.song.parts.sampler, a.saved.parts.sampler }, { H.sampler_line_moved(A.parts.sampler, 3, 10), H.sampler_line_moved(A.parts.sampler, 3, 10) })
  equal("⛔ ... and its engine's drum line in each section, the draft's and the saved song's still one table; "
        .. "another kit's, and its engine's, as they were",
        { a.song.sections[1].parts.drums, a.saved.sections[1].parts.drums == a.song.sections[1].parts.drums,
          a.song.parts["sampler-2"], a.song.sections[1].parts["drums-2"] },
        { H.drums_line_moved(A.sections[1].parts.drums, 3, 10), true, A.parts["sampler-2"], A.sections[1].parts["drums-2"] })
  equal("⛔ a control in play on pad 3 of a row on that engine follows to 10; one on the other engine's stays",
        a.song.sections[1].parts.perform,
        { "knob-1", "drums", "pitch-10", 1, 0.5, "knob-2", "drums", "pitch-3", 2, 0.25,
          "knob-3", "drums", "vol-3", 1, 0.75, "slider-1", "tempo", 0, 0, 0.5 })
  equal("⛔ a song that names no kit plays the first there is, with no kit drums: its drum line swaps too",
        b.song.sections[1].parts.drums, H.drums_line_moved(B.sections[1].parts.drums, 3, 10))
  equal("... a song of another kit alone, untouched and not written; the two changed written whole",
        { c.song.parts.sampler, c.song.sections[1].parts.drums, c.write_saved, a.write_saved, b.write_saved },
        { C.parts.sampler, C.sections[1].parts.drums, false, true, true })
  local e = s.undo[#s.undo]
  equal("⛔ the history moves too, so an undo puts back the pads as they are now",
        { #s.undo > 0 and #s.undo, e.before.parts.sampler, e.after.secs[1].parts.drums },
        { undo_before, H.sampler_line_moved(A.parts.sampler, 3, 10), H.drums_line_moved(A.sections[1].parts.drums, 3, 10) })
  equal("⛔ out: the section playing's controls in play restored, then the files swapped, then the bus, with the "
        .. "kit a line naming none plays",
        out, { { "state", "restore", { "perform", table.unpack(a.song.sections[1].parts.perform) } },
          { "files", "swap", { "606", 3, 10 } }, { "kit", "kit-move", { "606", 3, 10, "606" } } })

  s = three()
  R.kit_move(s, { "606", 3, 10 }, { "drums", "606" })
  equal("with a sampler's sound named drums among them, a song that names none plays it, and stays as it was",
        { s.songs[2].song.sections[1].parts.drums, s.songs[2].write_saved }, { B.sections[1].parts.drums, false })
  s = three()
  out = R.kit_move(s, { "other", 1, 2 }, {})
  equal("a kit with no control in play on its pads: nothing restored", { out[1][1], out[2][3] },
        { "files", { "other", 1, 2, "drums" } })
  equal("pads off 1 to 16, or not whole: fail bad-kit-move; the same pad twice: nothing",
        { R.kit_move(s, { "606", 0, 3 }, {}), R.kit_move(s, { "606", 3.5, 2 }, {}), R.kit_move(s, { "606", 4, 4 }, {}) },
        { { R.fail("bad-kit-move") }, { R.fail("bad-kit-move") }, {} })

  -- The face: the kit's files swapped in the state directory, then the bus, the fallback from its kits/.
  local dir = os.tmpname()
  os.remove(dir)
  local kd = dir .. "/kits/606"
  assert(os.execute("mkdir -p '" .. kd .. "' '" .. dir .. "/kits/zz'"))
  local function put(name, text)
    local fh = assert(io.open(name, "w"))
    fh:write(text)
    fh:close()
  end
  local function get(name)
    local fh = io.open(name)
    if not fh then return nil end
    local text = fh:read("a")
    fh:close()
    return text
  end
  put(kd .. "/01.wav", "one")
  put(kd .. "/02.wav", "two")
  put(kd .. "/03.wav", "three")
  put(kd .. "/names.txt", "kick\nsnare\nhat\n")
  local o = T.new(T.load_class(DIR .. "u_song-lua.pd_lua", DIR), { dir })
  local sent = T.send(o, 2, "songs", { "kit-move", "606", 1, 3 })
  equal("⛔ face: NN.wav swapped and names.txt's lines, padded to 16", { get(kd .. "/01.wav"), get(kd .. "/03.wav"),
        get(kd .. "/02.wav"), get(kd .. "/names.txt"), get(kd .. "/.moving.wav") },
        { "three", "one", "two", "hat\nsnare\nkick\n" .. string.rep("\n", 13), nil })
  local bus
  for _, m in ipairs(sent) do if m[1] == 6 then bus = m end end
  equal("⛔ ... and kit-move on outlet 6, its kits/ listed for the fallback", bus, { 6, "kit-move", { "606", 1, 3, "606" } })
  T.send(o, 2, "songs", { "kit-move", "606", 2, 5 })
  equal("... a pad with no file leaves none where the other's was", { get(kd .. "/05.wav"), get(kd .. "/02.wav") },
        { "two", nil })
  for _, f in ipairs({ "01.wav", "03.wav", "05.wav", "names.txt" }) do os.remove(kd .. "/" .. f) end
  for _, d in ipairs({ kd, dir .. "/kits/zz", dir .. "/kits" }) do os.remove(d) end
  for name in io.popen("ls '" .. dir .. "' 2>/dev/null"):lines() do os.remove(dir .. "/" .. name) end
  os.remove(dir)
end

-- A broken copy of the rules, from a prefix of its own: a throw reaches err as lua-<selector>.
local bad = os.tmpname()
-- The rules from where they lie, so lua-rules.lua is beside them, and one of them made to throw.
local w = assert(io.open(bad .. "-u_song.lua", "w"))
w:write('local R = dofile("' .. DIR .. 'u_song.lua")\n', "R.add = function() error('broken') end\nreturn R\n")
w:close()
local face = assert(io.open(DIR .. "lua-face.lua"))
local fw = assert(io.open(bad .. "-lua-face.lua", "w"))
fw:write(face:read("a"))
face:close()
fw:close()
local broken = T.new(T.load_class(DIR .. "u_song-lua.pd_lua", bad .. "-"), { "/nonexistent" })
equal("a rule that throws is fail u_song lua-<selector>", T.send(broken, 2, "copy", {})[2],
      { 4, "fail", { "u_song", "lua-copy" } })
os.remove(bad .. "-u_song.lua")
os.remove(bad .. "-lua-face.lua")
os.remove(bad)

os.exit(T.report() == 0)
