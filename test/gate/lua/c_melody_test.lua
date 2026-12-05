-- The melody and chord generator's rules, without Pd: "Cut It/c_melody.lua". One proof per
-- behavior. The synths gate runs this before its Pd half (test/gate/scratch-gates.py); by hand,
-- from the repo root:
--
--   lua test/gate/lua/c_melody_test.lua [-v]
--
-- How a loop sounds is the ear's, at the rig. ref/component/synths.md, The generator.

local T = dofile("test/gate/lua/lib_test.lua")
local R = dofile("Cut It/c_melody.lua")
local check, equal = T.check, T.equal

-- Dice that come up the same on any machine.
local function dice(seed)
  return function()
    seed = (seed * 1103515245 + 12345) % 2147483648
    return seed / 2147483648
  end
end

-- A loop one pattern long with its chords at these starts, 0 the first step, rolled and playing.
local function loop(starts, lock)
  local st = R.new(dice(7))
  st.chords, st.span, st.total, st["on-h"], st["chord-lock"] = #starts, 1, st.last, 1, lock or 100
  for i, t in ipairs(starts) do st.slot_start[i] = t end
  R.internal.init(st)
  while #st.to_roll > 0 do R.roll_next(st) end
  return st
end

-- A step of the clock at this place in the pattern. -> what it struck, each {voice, note}.
local function step(st, pos)
  st.count = (st.count or 0) + 1
  local struck = {}
  for _, e in ipairs(R.step(st, { st.count, 125, pos })) do
    if e[1] == "play" and e[3][3] > 0 then struck[#struck + 1] = { e[3][1], e[3][2] } end
  end
  return struck
end

-- Once round the pattern. -> {place, what it struck} for each step that struck something.
local function round(st)
  local out = {}
  for pos = 1, st.last do
    local struck = step(st, pos)
    if #struck > 0 then out[#out + 1] = { pos, struck } end
  end
  return out
end

-- A chord's notes struck on a voice, lowest first, as they leave.
local function on(voice, notes)
  local low, out = { table.unpack(notes) }, {}
  table.sort(low)
  for i, n in ipairs(low) do out[i] = { voice, n } end
  return out
end

-- Every chord's notes, as a copy to hold beside what comes later.
local function chords(st)
  local out = {}
  for i = 1, st.chords do out[i] = table.concat(st.slot[i], " ") end
  return out
end

print("\n--- a saved line ---")
local a = loop({ 4, 12 })
R.inputs.set(a, { "key", 8 })
local line = R.save(a)[3]
local floats = {}
for i, v in ipairs(line) do floats[i] = v + 0.0 end
local b = R.new(dice(2))
R.restore(b, floats)
-- By the text: 7 and 7.0 are equal as numbers, and a name or a key built from one is not.
equal("⛔ a restore from Pd's floats: the phone's line as it was saved, chord names and all",
      table.concat(R.phone(b), " "), table.concat(R.phone(a), " "))

-- The line as first saved: the controls, the steps and the chords, none of what came after.
local old = {}
for i = 1, #R.ORDER + 4 * R.STEPS + (1 + R.MAX_NOTES + 4) * R.SLOTS do old[i] = line[i] end
b = R.new(dice(2))
b.style = 2
R.restore(b, old)
equal("a line saved before the later fields loads: its key and chords, and the rest as they stand",
      { b.key, chords(b), b.style }, { 8, chords(a), 2 })

print("\n--- the lock ---")
local st = loop({ 0, 8 }, 100)
local was = chords(st)
for _ = 1, 4 do round(st) end
equal("chord lock 100 keeps every chord", chords(st), was)
st = loop({ 0, 8 }, 0)
was = chords(st)
for _ = 1, 4 do round(st) end
check("chord lock 0 rewrites them", table.concat(chords(st), "/") ~= table.concat(was, "/"),
      T.show(chords(st)))

print("\n--- when a chord sounds ---")
st = loop({ 4, 12 })
equal("before the first chord's start, the loop's last chord sounds", step(st, 1),
      on(R.STRINGS, st.slot[2]))
for pos = 2, st.last do step(st, pos) end
equal("each chord changes on the step its start says, and nowhere else, the last ringing on through "
      .. "the loop's top", round(st),
      { { 5, on(R.STRINGS, st.slot[1]) }, { 13, on(R.STRINGS, st.slot[2]) } })

print("\n--- the grid ---")
st = loop({ 4, 12 })
R.inputs.move(st, { 1, 7 })
equal("a chord moved goes where it is put", { st.slot_start[1], st.slot_start[2] }, { 7, 12 })
R.inputs.move(st, { 1, 12 })
equal("dropped on another chord's start, the two swap", { st.slot_start[1], st.slot_start[2] },
      { 12, 7 })
st = loop({ 4, 12 })
R.inputs.set(st, { "span", 2 })
equal("twice the span: the grid twice as long, and the chords in the same places along it",
      { st.total, st.slot_start[1], st.slot_start[2] }, { 32, 8, 24 })

print("\n--- what a chord plays on ---")
st = loop({ 0 })
st.slot[1] = { 45, 57, 60, 64 }
st.pedal = 0
R.inputs.bass(st, { 1 })
equal("bass only: one note, low", step(st, 1), { { R.STRINGS, 45 } })
st = loop({ 0, 8 })
st.slot[1], st.slot[2] = { 45, 57, 60, 64 }, { 47, 59 }
R.inputs.set(st, { "instrument-h", R.FIRST_PD })
for pos = 1, 8 do step(st, pos) end
local notes = {}
for _, e in ipairs(R.step(st, { 100, 125, 9 })) do
  if e[1] == "play" then notes[#notes + 1] = { e[3][1], e[3][2], e[3][3] } end
end
equal("on a Pd voice each note of a chord has a voice of its own, and lets go on that voice", notes,
      { { 4, 45, 0 }, { 5, 57, 0 }, { 6, 60, 0 }, { 7, 64, 0 },
        { 4, 47, R.CHORD_VELOCITY_PD }, { 5, 59, R.CHORD_VELOCITY_PD } })

do
  -- The melody grid's hand edits: pinned, so a lock at 0 and a roll leave them, until pins are cleared.
  local st = R.new(dice(9))
  R.internal.init(st)
  while #st.to_roll + #st.to_roll_m > 0 do R.roll_next(st) end
  check("the whole melody is rolled ahead of playing, a note or a rest on every step",
        (function()
          for i = 1, st.loop do if st.note[i] == R.UNROLLED then return false end end
          return true
        end)())
  R.inputs["note-set"](st, { 3, 70 })
  R.inputs["note-move"](st, { 3, 5, 72 })
  R.inputs["note-rest"](st, { 7 })
  equal("a note moved leaves its step free, and lands pinned; one tapped away is a pinned rest",
        { st.note[3], st.pin[3], st.note[5], st.pin[5], st.note[7], st.pin[7] }, { 0, 0, 72, 1, 0, 1 })
  st["on-m"], st.notes, st.lock = 1, 100, 0
  R.internal.start(st)
  for c = 1, 32 do R.step(st, { c, 125, (c - 1) % st.last + 1 }) end
  R.inputs["roll-melody"](st, { 1 })
  equal("pinned steps stay through drift and a roll", { st.note[5], st.note[7] }, { 72, 0 })
  R.inputs["pins-clear"](st, { 1 })
  R.inputs["roll-melody"](st, { 1 })
  equal("cleared, a roll takes them", st.note[5], R.UNROLLED)
  equal("what the grid is sent: the loop, the tonic, seven notes of the mode, then each step's note and code, "
        .. "then the notes line's length, its undos and redos, and its count of notes, none",
        #R.phone_notes(st), 2 + 7 + 2 * R.STEPS + 4)
  equal("⛔ every field of the phone's two states writes as many atoms as it says, so each is where the app "
        .. "is told: 67 and 77, the notes' then the piano roll's notes, none here", { T.fields(R.PHONE_FIELDS, st),
        T.fields(R.NOTES_FIELDS, st), R.PHONE, R.NOTES, R.PHONE_AT.slot, R.PHONE_AT.pin, R.NOTES_AT.code },
        { {}, {}, 67, 77, 14, 60, 42 })
end

do
  -- A melody has shapes and arrives somewhere: each phrase's arrival sounds, and its breath doesn't.
  local st = R.new(dice(11))
  R.internal.init(st)
  while #st.to_roll + #st.to_roll_m > 0 do R.roll_next(st) end
  local ok, arrivals = true, 0
  for i = 1, st.loop do
    if st.flag[i] == R.ARRIVAL then
      arrivals = arrivals + 1
      if st.note[i] <= 0 then ok = false end
    elseif st.flag[i] == R.BREATH and st.note[i] > 0 then
      ok = false
    end
  end
  check("every arrival sounds and every breath is silent", ok and arrivals >= 1, arrivals)
  -- Arrive all the way up: an arrival is a tension on the chord it will meet, not one of that chord's notes.
  st.arrive = 100
  local on_chord, seen = 0, 0
  for _ = 1, 30 do
    R.inputs["roll-melody"](st, { 1 })
    while #st.to_roll_m > 0 do R.roll_next(st) end
    for i = 1, st.loop do
      if st.flag[i] == R.ARRIVAL and st.note[i] > 0 then
        local best, at = nil, -1
        for k = 1, st.chords do
          local s = st.slot_start[k]
          if s >= 0 and s <= i - 1 and s > at then best, at = k, s end
        end
        if not best then
          for k = 1, st.chords do
            if st.slot_start[k] > at then best, at = k, st.slot_start[k] end
          end
        end
        seen = seen + 1
        for _, n in ipairs(st.slot[best]) do
          if n % 12 == st.note[i] % 12 then on_chord = on_chord + 1 end
        end
      end
    end
  end
  check("arrive up: arrivals land off the chord they meet", seen > 20 and on_chord * 10 < seen,
        on_chord .. " of " .. seen)
end

do
  -- Chords by hand: keys played with a box held write that chord, named if the mode knows it, and pinned; a
  -- roll leaves it; a roll with the box held unpins it and rolls it anew; a finger left on a box pins it.
  local st = R.new(dice(13))
  R.internal.init(st)
  while #st.to_roll + #st.to_roll_m > 0 do R.roll_next(st) end
  R.inputs.audition(st, { 2, 1 })
  for _, n in ipairs({ 60, 63, 67 }) do R.inputs.list(st, { n, 100 }) end
  local p = R.phone(st)
  equal("keys played with a box held are that chord, pinned, and named", { st.slot[2], st.slot_pin[2], p[18] },
        { { 60, 63, 67 }, 1, "Cm" })
  for _, n in ipairs({ 60, 63, 67 }) do R.inputs.list(st, { n, 0 }) end
  R.inputs.audition(st, { 2, 0 })
  R.inputs["roll-chords"](st, { 1 })
  while #st.to_roll > 0 do R.roll_next(st) end
  equal("a roll leaves it", st.slot[2], { 60, 63, 67 })
  R.inputs.audition(st, { 2, 1 })
  R.inputs["roll-chords"](st, { 1 })
  check("with its box held, a roll unpins it and rolls it anew",
        st.slot_pin[2] == 0 and #st.slot[2] > 0 and table.concat(st.slot[2], " ") ~= "60 63 67")
  R.inputs.audition(st, { 2, 0 })
  R.inputs.audition(st, { 1, 1 })
  R.inputs["chord-pin"](st, { 1 })
  equal("a finger left on a box pins it", st.slot_pin[1], 1)
  R.inputs.audition(st, { 1, 0 })
  local empty = R.new(dice(13))
  equal("keys with no box held mean nothing here", #R.inputs.list(empty, { 60, 100 }), 0)
end

print("\n--- the Launchpad's pads ---")
do
  local st = R.new(function() return 0.5 end)
  R.internal.init(st)
  for _ = 1, 20 do R.roll_next(st) end
  st.total, st.chords = 32, 4
  st.slot_start[1], st.slot_start[2], st.slot_start[3], st.slot_start[4] = 0, 8, 16, 24
  local h, m = R.inputs, R.inputs
  h.h81(st, { 1 })
  equal("⛔ the top row: a chord held sounds", st.audition, 1)
  h.h71(st, { 1 })
  equal("⛔ with a chord held, a step takes it: the top left of the rhythm, step 0, is held by no other", st.slot_start[1], 0)
  h.h73(st, { 1 })
  equal("⛔ ... pad 73 is step 2", st.slot_start[1], 2)
  h.h81(st, { 0 })
  equal("... let go", st.audition, nil)
  h.h61(st, { 1 })
  equal("⛔ a step a chord starts on holds that chord: row 6's first is step 8, chord 2", st.audition, 2)
  h.h61(st, { 0 })
  equal("... and lets it go", st.audition, nil)
  local list = R.pitches(st)
  st.loop = 32
  m.m81(st, { 1 })
  m.m11(st, { 1 })
  equal("⛔ a step held and a pitch pressed: step 1 is the lowest note of the mode", st.note[1], list[1])
  m.m11(st, { 0 })
  m.m81(st, { 0 })
  equal("⛔ ... and it stays on: the step wasn't tapped alone", st.note[1], list[1])
  m.m81(st, { 1 })
  m.m81(st, { 0 })
  equal("⛔ tapped alone, it turns off", st.note[1], R.REST)
  m.m88(st, { 1 })
  m.m48(st, { 1 })
  equal("⛔ the top right is step 8, the bottom four rows' top right the 32nd note", st.note[8], list[32])
  m.m48(st, { 0 })
  m.m88(st, { 0 })
end

print("\n--- the notes line, sequencer (notes)'s piano roll ---")
-- A loop whose chords and melody are another patch's, so all that plays is the notes line.
local function roll_loop()
  local st = loop({ 0 })
  st.off_h, st.off_m, st["on-h"] = true, true, 0
  return st
end
local function press(st, name, ...) return R.inputs[name](st, { ... }) end
-- Each step's notes struck, {step, voice, note, velocity, off after ms}, steps at 125 ms.
local function roll_round(st, steps)
  local out = {}
  for k = 1, steps do
    st.count = (st.count or 0) + 1
    local got = R.step(st, { st.count, 125, k })
    for j, e in ipairs(got) do
      if e[1] == "play" and e[3][3] > 0 then
        local off = got[j + 1]
        out[#out + 1] = { k, e[3][1], e[3][2], e[3][3], off and off[3][4] }
      end
    end
  end
  return out
end
local function shape(st)
  local t = {}
  for _, e in ipairs(st.roll) do t[#t + 1] = e.s .. ":" .. e.n .. ":" .. e.len end
  table.sort(t)
  return t
end

local nl = roll_loop()
press(nl, "roll-add", 1, 60, 4)
press(nl, "roll-add", 5, 64, 2)
equal("⛔ with no patch of its own the notes line plays nothing, and keeps its place", { roll_round(nl, 16), nl.pos_n },
      { {}, 16 })
press(nl, "assign", 1, "n", "fm")
equal("⛔ with one, each note sounds on its step and instrument, at the roll's velocity, let go after its own length",
      roll_round(nl, 16), { { 1, 1, 60, R.ROLL_VELOCITY, 4 * 125 - 5 }, { 5, 1, 64, R.ROLL_VELOCITY, 2 * 125 - 5 } })
press(nl, "last-n", 4)
local at = {}
for _, e in ipairs(roll_round(nl, 16)) do at[#at + 1] = e[1] .. ":" .. e[3] end
equal("its loop is its own length: four steps, its note on step 1 every four", at, { "1:60", "5:60", "9:60", "13:60" })
press(nl, "assign", 1, "n", "off")
equal("⛔ its patch gone, it plays nothing again", roll_round(nl, 8), {})

local pd = roll_loop()
press(pd, "assign", 1, "n", "sine")
press(pd, "roll-add", 1, 60, 4)
press(pd, "roll-add", 1, 64, 4)
press(pd, "roll-add", 2, 67, 1)
press(pd, "roll-add", 5, 72, 1)
local voices = {}
for _, e in ipairs(roll_round(pd, 5)) do voices[#voices + 1] = e[2] end
equal("on a Pd instrument a note takes a voice free by then: three at once on three, and one free again later",
      voices, { R.MONO_M, R.MONO_H[1], R.MONO_H[2], R.MONO_M })

local ed = roll_loop()
press(ed, "roll-add", 3, 60, 2)
press(ed, "roll-add", 3, 60, 5)
equal("a note written where one is takes the new length", shape(ed), { "3:60:5" })
press(ed, "roll-add", 9, 62, 1)
press(ed, "roll-edit", 3, 60, 9, 62, 3)
equal("one dragged onto another takes its place", shape(ed), { "9:62:3" })
press(ed, "roll-del", 9, 62)
equal("one tapped goes", shape(ed), {})
press(ed, "roll-add", 1, 60, 1)
press(ed, "roll-add", 2, 61, 1)
press(ed, "roll-clear", 1)
equal("clear takes them all", shape(ed), {})
local bad = press(ed, "roll-add", R.STEPS + 1, 60, 1)
equal("⛔ a note past the last step is refused", { bad[1] and bad[1][3][2], #ed.roll }, { "bad-note", 0 })

local un = roll_loop()
press(un, "roll-add", 1, 60, 1)
press(un, "roll-add", 2, 62, 1)
press(un, "roll-undo", 1)
equal("undo takes back the last edit, and redo can bring it", { shape(un), #un.undo_n, #un.redo_n },
      { { "1:60:1" }, 1, 1 })
press(un, "roll-redo", 1)
equal("redo brings it", shape(un), { "1:60:1", "2:62:1" })
press(un, "roll-undo", 1)
press(un, "roll-add", 3, 64, 1)
equal("a new edit after an undo leaves nothing to redo", { shape(un), #un.redo_n }, { { "1:60:1", "3:64:1" }, 0 })
local undos = #un.undo_n
for n = 17, 20 do press(un, "last-n", n) end
equal("the loop's length dragged over four steps is one edit", { #un.undo_n, un["last-n"] }, { undos + 1, 20 })
press(un, "roll-undo", 1)
equal("... which undo takes back whole", un["last-n"], R.ROLL_LAST)
for k = 1, R.ROLL_HISTORY + 10 do press(un, "roll-add", (k - 1) % R.STEPS + 1, 40 + k, 1) end
equal("the last R.ROLL_HISTORY edits are kept", #un.undo_n, R.ROLL_HISTORY)

local told = roll_loop()
told.show_notes = false
press(told, "roll-del", 9, 60)
equal("⛔ a roll press that changes nothing is still answered with the notes, so the phone has an answer to match",
      told.show_notes, true)

print("\n--- the notes line saved and restored ---")
local sv = roll_loop()
press(sv, "roll-add", 2, 48, 3)
press(sv, "roll-add", 7, 55, 1)
press(sv, "last-n", 12)
local line = R.save(sv)[3]
local back = roll_loop()
R.restore(back, line)
equal("⛔ a section's notes and loop length come back as they were saved", { shape(back), back["last-n"] },
      { { "2:48:3", "7:55:1" }, 12 })
local old = { table.unpack(line, 1, #line - 3 - 4 * #sv.roll) }
local before = roll_loop()
press(before, "roll-add", 1, 60, 1)
R.restore(before, old)
equal("⛔ a line saved before the notes line restores with none, and the default length", { shape(before),
      before["last-n"] }, { {}, R.ROLL_LAST })
local first = { table.unpack(line) }
first[#line - 2 - 4 * #sv.roll] = 0
local was_on = roll_loop()
R.restore(was_on, first)
equal("... and one from the day its block began with an on switch, read the same", shape(was_on), { "2:48:3", "7:55:1" })
local again = #sv.undo_n
R.restore(sv, line)
equal("a section starting again with the same notes keeps their undo", #sv.undo_n, again)
R.restore(sv, old)
equal("⛔ other notes coming in clear it: an undo would bring back another section's", { #sv.undo_n, #sv.redo_n },
      { 0, 0 })

print("\n--- a section starting: eight of these at once, on its downbeat ---")
local tu = loop({ 0, 8 })
local chords, line_now = tu.candidates, R.save(tu)[3]
R.restore(tu, line_now)
check("⛔ the same key and mode keep the chords the mode can make as they were worked out, not worked out again",
      tu.candidates == chords and #tu.candidates > 0)
local other = loop({ 0, 8 })
R.inputs.set(other, { "key", 3 })
R.restore(tu, R.save(other)[3])
equal("⛔ another key works them out for it", { tu.tonic, tu.candidates ~= chords, tu.candidates[1].root % 12 },
      { 2, true, other.candidates[1].root % 12 })

print("\n--- a section's line read on the old section's last step, started on step 1 ---")
local sg, sgo = loop({ 0, 8 }), loop({ 0, 8 })
R.inputs.set(sgo, { "key", 5 })
local line_b = R.save(sgo)[3]
local before = R.save(sg)[3]
check("(the two lines differ, in their key)", sg.key ~= sgo.key)
equal("⛔ stage: nothing sent, and nothing it plays changes", { #R.stage(sg, line_b), R.save(sg)[3] }, { 0, before })
local by_restore = loop({ 0, 8 })
local said = R.restore(by_restore, line_b)
equal("⛔ commit: what restore would have done with that line, and says the same", { R.commit(sg), R.save(sg)[3] },
      { said, R.save(by_restore)[3] })
equal("... once: a second commit does nothing", { R.commit(sg), R.save(sg)[3] }, { {}, R.save(by_restore)[3] })
R.stage(sg, before)
R.restore(sg, line_b)
equal("⛔ a restore after a stage drops what was read: the commit after it does nothing",
      { R.commit(sg), sg.key }, { {}, sgo.key })
R.stage(sg, { 1, 2, 3 })
equal("a line that isn't one, committed, keeps what is playing and puts it back, as restore does",
      { R.commit(sg), R.save(sg)[3] }, { { R.save(sg) }, R.save(by_restore)[3] })

print("\n--- a song patch's knobs (u_sound) ---")
local kn = loop({ 0, 8 })
kn.engine = 2
equal("each line's playing knobs, told to u_sound", R.knobs(kn, "h"),
      { 2, "h", "chord-lock", kn["chord-lock"], "smooth", kn.smooth, "tension", kn.tension, "home", kn.home,
        "style", kn.style, "bass", kn.bass })
equal("⛔ a patch's knobs for another engine change nothing", { R.inputs.knobs(kn, { 1, "h", "smooth", 9 }),
      kn.smooth }, { {}, R.BOOT.smooth })
local was_loop = kn.loop
local got = R.inputs.knobs(kn, { 2, "h", "smooth", 9, "bass", 1, "loop", 3, "lock", 5 })
local saves = 0
for _, e in ipairs(got) do if e[1] == "save" then saves = saves + 1 end end
equal("⛔ for this one, its line's knobs set as the phone sets them, bass pressed, put once; another line's "
      .. "knob and the loop's length stay", { kn.smooth, kn.bass, kn.loop, kn.lock, saves },
      { 9, 1, was_loop, R.BOOT.lock, 1 })
equal("... and the same again changes nothing, and puts nothing", R.inputs.knobs(kn, { 2, "h", "smooth", 9, "bass", 1 }),
      {})

print("\n--- the Pd face: the knobs to u_sound ---")
local mclass = T.load_class("Cut It/c_melody-lua.pd_lua", "Cut It/")
local mo = T.new(mclass, { 1 })
T.send(mo, 2, "init", {})
local function on(sent, outlet)
  local t = {}
  for _, e in ipairs(sent) do if e[1] == outlet then t[#t + 1] = e[3][2] .. " " .. e[3][3] .. " " .. e[3][4] end end
  return t
end
equal("⛔ the engine on show tells u_sound a line's knobs when one changes, out outlet 13, and only that line's",
      on(T.send(mo, 1, "set", { "fit", 20 }), 13), { "m lock 75" })
equal("... and nothing when none did", on(T.send(mo, 1, "set", { "key", 3 }), 13), {})
local function notes_out(sent)
  local n = 0
  for _, e in ipairs(sent) do if e[1] == 10 then n = n + 1 end end
  return n
end
T.send(mo, 1, "active", { 1 })
notes_out(T.send(mo, 1, "roll-add", { 1, 60, 1 }))
equal("⛔ a piano roll press sends the notes at once, out outlet 10, before a heartbeat can repeat the ones from "
      .. "before it; a change that isn't one waits its turn", { notes_out(T.send(mo, 1, "roll-add", { 2, 62, 1 })),
      notes_out(T.send(mo, 1, "roll-del", { 9, 40 })), notes_out(T.send(mo, 1, "set", { "key", 5 })) }, { 1, 1, 0 })

print("\n--- the Pd face: a section's line read ahead, started on step 1 ---")
local ko = T.new(mclass, { 3 })
T.send(ko, 2, "init", {})
local kb = loop({ 0, 8 })
R.inputs.set(kb, { "key", 6 })
local kline = R.save(kb)[3]
local key_was = ko.state.key
check("(the line's key differs from the engine's)", key_was ~= kb.key)
T.send(ko, 2, "stage", kline)
equal("⛔ stage: the line read, nothing sent, nothing it plays changed", { ko.state.key, ko.state.staged ~= nil },
      { key_was, true })
T.send(ko, 2, "commit", {})
equal("⛔ commit, on an engine a patch plays: started at once", { ko.state.key, ko.commit_clock.armed },
      { kb.key, nil })
for _, line in ipairs({ "h", "m", "n" }) do T.send(ko, 1, "assign", { 3, line, "off" }) end
T.send(ko, 2, "restore", R.save(loop({ 0, 8 }))[3])
T.send(ko, 2, "stage", kline)
T.send(ko, 2, "commit", {})
equal("⛔ ... on one no patch plays, nothing heard: its clock set for its own number of ms, the line not yet started",
      { ko.commit_clock.armed, ko.state.key }, { 3, key_was })
T.fire(ko, ko.commit_clock)
equal("... and started when it comes", ko.state.key, kb.key)
T.send(ko, 2, "restore", R.save(loop({ 0, 8 }))[3])
T.send(ko, 2, "stage", kline)
T.send(ko, 2, "commit", {})
local pos_was = ko.state.pos
T.send(ko, 1, "step", { 1, 120 })
equal("⛔ its step meanwhile waits for it", { ko.state.key, ko.state.pos, ko.commit_clock.armed }, { key_was, pos_was, 3 })
T.fire(ko, ko.commit_clock)
local ref = T.new(mclass, { 3 })
T.send(ref, 2, "init", {})
for _, line in ipairs({ "h", "m", "n" }) do T.send(ref, 1, "assign", { 3, line, "off" }) end
T.send(ref, 2, "restore", kline)
T.send(ref, 1, "step", { 1, 120 })
equal("⛔ ... and plays after it: the loops where they'd be had it started on step 1",
      { ko.state.key, ko.state.pos, ko.state.ch_pos, ko.state.bar }, { kb.key, ref.state.pos, ref.state.ch_pos, ref.state.bar })
check("(that step moved it)", ref.state.pos ~= pos_was)
T.send(ko, 2, "restore", R.save(loop({ 0, 8 }))[3])
T.send(ko, 2, "stage", kline)
T.send(ko, 2, "commit", {})
T.send(ko, 1, "set", { "fit", 30 })
equal("⛔ anything else it hears before then starts it first", { ko.state.key, ko.commit_clock.armed }, { kb.key, nil })

os.exit(T.report() == 0)
