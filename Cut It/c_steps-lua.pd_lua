-- c_steps-lua -- c_steps.lua's Pd face, made inside c_steps.pd as [c_steps-lua $1]. It turns
-- messages into calls on the rules and the rules' answers into outlets, and nothing else: what
-- the sequencer does is in c_steps.lua. ref/component/sequencer.md.
--
-- creation arg: its engine, 1 to 4, one a sequencer patch (Brendan, 2026-11-29). The first is the
-- clock, and the others follow it through their third inlet (c_steps.lua's R.takes). Its bank, vestigial
-- since the SP-404 left the rig, is always 1, as c_sampler plays pads 1 to 16.
-- inlet 1: the presses and releases, from u_map -- step <n> <vel>, vel <level> <vel>, pad <n>
-- <vel>, rep <n> <vel>, fast and recall <n> <vel>, the 500 BPM repeat and the saved tempo, and
-- knobs 2 and 3, last and track-last <0-1>, and swing, if a row of the table names it -- rush <0-1>,
-- rush-back <bpm> and rush-off, knob 4 past the handoff and back, from u_tempo, rush-at <0-1>, the
-- loop's place, and kit-dir <folder>, where its kit is, from c_sampler, and the phone's
-- sync, snap, select, vol, pitch, randomness, set-track-last, num, den, drunk, set-swing and
-- set-last, its effects, drive, tone, dist, char, delay-note, delay-feel, feedback, delay, send,
-- size, damping and verb-type, and each track's mute, solo and rnd-pitch, from u_net.
-- inlet 2: c_steps.pd's own -- tick <bpm>, start, stop, restore <the saved line>, restore-old <the
-- line the auto key held before sections>, init, and sync off the state bus: put the pattern now if
-- it is being held, and saved, the song saved: its sampler as it stands is what it snaps back to; and u_patches', off patches-drums: seq-row <engine> <row>, the row of an engine's
-- sequencer patch, 0 for none, clear <engine>, its patch gone or new, and active <engine>, the
-- engine whose patch's page is on show; and u_song's, off kit-move: kit-move <kit> <a> <b>, two pads
-- of a kit swapped (R.kit_move).
-- inlet 3: the first engine's thirteenth outlet, to the others: step <place> <bpm>, timing <num>
-- <den> <swing> <drunk> <last>, and rush's rush, rush-rate, rush-mix, rush-back and rush-off, which
-- go to its sampler as they are.
-- outlet 1: pad <pad> <velocity>, and a track's vol <pad> <dB> and pitch <pad> <semitones> and
-- its effects, drive, tone, dist, char, delay-time, feedback, delay and send <pad> <value>, and the
-- reverb's size and damping <value> and verb-type <0-2>, and a held repeat's tape <span> <units>
-- and tape-off, and rush's rush <span> <hz>, rush-rate <hz>, rush-mix <loop> <sine>, rush-back, rush-off and tape-run <1 or 0>, to c_sampler. outlet 2: the page, to g_grid. outlet 3: the pattern to save, at most once every
-- SAVE_EVERY ms (below). outlet 4: err. outlet 5: a
-- bang on init, the proof the Lua loaded. outlet 6: a knob's row, to disp. outlet 7: the phone's
-- state, R.phone's 165 atoms, whenever it changes, from the engine on show.
-- outlet 8: the step clock's swing <0.5-0.75>, rate <x>, ticks <1 or 0> and place <phase>, to c_steps.pd's clock.
-- outlet 9: bar, on the global loop's last step, to u_song: a bar is the pattern's loop, and a
-- queued section starts as the loop comes round to its step 1; and recall <key>, a part's saved
-- value asked for. outlet 10: fast <1 or 0>, the 500 BPM repeat's tempo, and rush-home, to u_tempo.
-- outlet 11: step <count> <ms> <place in the pattern>, each step of the clock, and last <step>, the
-- global last step when it changes, to c_melody. outlet 12: song <the line>, the sampler's sound, when it
-- changes, or seed <the line>, what a song with no sampler's sound starts as, for put song sampler and put seed sampler.
-- outlet 13, the first engine's, to the others' third inlets: step <place> <bpm>, each step it takes,
-- timing <num> <den> <swing> <drunk> <last> when it changes, and rush's messages to its sampler, as it
-- sends them. outlet 14: sampler <engine> <its sampler line>, to u_sound, from the engine on show, when what's
-- saved or restored has changed it.
--
-- A Lua error leaves outlet 4 as fail c_steps lua-<selector>, and its text goes to Pd's console
-- where there is one: the device has none (C-12).

local StepsLua = pd.Class:new():register("c_steps-lua")

-- The rules, from the file beside this one, loaded when this file is: a reload of the class
-- (`; pdluax reload c_steps-lua`) reloads them too, and every object keeps its pattern.
local R = dofile(StepsLua._loadpath .. "c_steps.lua")

local OUTLET = { note = 1, page = 2, save = 3, err = 4, disp = 6, clock = 8, bar = 9, one = 9, song = 9,
                 tempo = 10 }

-- Answering under pcall, the proof bang on init and the dispatch shortcut are lua-face.lua's,
-- shared by every class that carries rules into Pd.
local F = dofile(StepsLua._loadpath .. "lua-face.lua")
F.carry(StepsLua, R, OUTLET, 3, 5)
F.clocks(StepsLua, { "save", "sampler" })

function StepsLua:initialize(_, atoms)
  self.inlets, self.outlets = 3, 14
  self.state = R.new(1, atoms[1])
  return true
end

-- Rush's loop, as the first engine tells its sampler: every other sampler is told the same, so all of them
-- loop the same span with it while its steps stop, and theirs with them.
local RUSH = { rush = true, ["rush-rate"] = true, ["rush-mix"] = true, ["rush-back"] = true, ["rush-off"] = true }

-- The pattern to save is 581 numbers, 743 once a track is muted or soloed, and carrying the 581 to
-- u_song and storing them cost about 2.5 ms on the Organelle, so
-- a drag on the phone, a change 30 or 60 times a second, made the audio crackle (2026-11-05: Pd
-- runs with a 6 ms audio buffer, and WiFi hands over two messages at once). So the pattern goes
-- at most once every SAVE_EVERY ms: the first change starts the clock, later ones only mark it
-- held, and the clock puts the pattern as it then stands. Before anything that needs the latest pattern -- a bar, which can start the next section,
-- and u_song's presses, which can save, revert, copy or start one -- it is put at once: on bar
-- here, and on sync, which u_song sends on the state bus before it acts (ref/component/songs.md).
local SAVE_EVERY = 100

-- lua-face.lua's hold: a press's or the phone's save is kept back; the patch's own messages'
-- (init's, and restore-old's, the auto key's line put as the section's) go at once. A bar first
-- puts whatever is held.
function StepsLua:hold(e)
  local st = self.state
  -- Only the engine on show draws the page and a knob's row; but the first engine's clock presses
  -- draw their knob's row whichever is, and the first's tempo pads light theirs.
  if (e[1] == "page" or e[1] == "disp") and not st.active then
    local mine = st.engine == 1 and ((e[1] == "disp" and self.clock_press) or e[2] == "fast" or e[2] == "recall")
    if not mine then return true end
  end
  if st.engine == 1 and e[1] == "note" and RUSH[e[2]] then self:outlet(13, e[2], e[3]) end
  -- Anything saved may be the sampler's sound; a tick saves nothing (answered tells u_sound).
  if e[1] == "save" then self.sampler_moved = true end
  if e[1] == "save" and self.holding then
    F.soon(self, "save", SAVE_EVERY)
    return true
  end
  if e[1] == "save" then self:sampler_check() end
  if e[1] == "bar" then
    self:save_now()
    -- The bar goes once the others have stepped (in_2): the section it starts would otherwise reach them
    -- first, and they'd play the old section's last step from the new one's pattern.
    if self.ticking then
      self.bar_due = e
      return true
    end
  end
  return false
end

-- The sampler's sound, put with the song when it has changed.
function StepsLua:sampler_check()
  if not self.state.sampler_on then return end
  local ok, line = pcall(R.sampler_line, self.state)
  if not ok then return end
  if F.differs(self, "sampler", line) then
    -- What a song with no sampler's sound starts as is no change to it, so it lights no save.
    local first = self.state.sampler_first
    self.state.sampler_first = false
    self:outlet(12, first and "seed" or "song", line)
  end
end

-- The pattern held, put now: nothing if none is.
function StepsLua:save_now()
  if F.stop(self, "save") then self:save_due() end
end

function StepsLua:save_due()
  local ok, e = pcall(R.save, self.state)
  if ok then self:outlet(3, e[2], e[3]) end
  self:sampler_check()
end

-- A sampler snapped back as a section starts (restore-tweaks), put with the song SAVE_EVERY ms later, off the beat,
-- so the song holds the sampler as it sounds, and a save saves that (Brendan, 2026-12-04).
function StepsLua:sampler_due()
  self:sampler_check()
end

-- After every answer, the phone's state, out the seventh outlet only when it differs from
-- the last one sent: a tick changes nothing the phone shows, eight times a second.
-- The first engine's time, out the thirteenth outlet when it changes. Only the engine on show tells
-- the phone, and the one coming on show tells it all.
function StepsLua:answered()
  local st = self.state
  local last = R.global_last(st)
  if last ~= self.last_sent then
    self.last_sent = last
    self:outlet(11, "last", { last })
  end
  if st.engine == 1 then F.changed(self, "timing", 13, "timing", R.timing, st) end
  if st.active ~= self.was_active then
    self.was_active = st.active
    if st.active then
      F.forget(self, "phone")
      F.forget(self, "sampler-told")
      F.forget(self, "seq-told")
      self.sampler_moved = true
    end
  end
  if st.active then F.changed(self, "phone", 7, "list", R.phone, st) end
  -- The sampler's sound and the sequencer's values, only when something saved or restored may have changed them:
  -- R.sampler_line is 200 atoms.
  if st.active and self.sampler_moved then
    self.sampler_moved = false
    F.changed(self, "sampler-told", 14, "sampler", R.sampler_told, st)
    F.changed(self, "seq-told", 14, "seq", R.seq_told, st)
  end
end

-- kit-dir <folder>, from this engine's c_sampler each time it names a kit: its pads' names, a line each, from the
-- names.txt tools/kits.py writes there, and u_song swaps two lines of, none where there is no file (R.internal.names).
function StepsLua:kit_dir(atoms)
  local names = {}
  local fh = atoms[1] ~= nil and io.open(tostring(atoms[1]) .. "/names.txt", "r")
  if fh then
    for line in fh:lines() do names[#names + 1] = line end
    fh:close()
  end
  self:internal("names", names)
end

-- A press, if it is this engine's (R.taken), and its kit's folder and every kit there is, from its c_sampler.
function StepsLua:in_1(sel, atoms)
  if sel == "kit-dir" then return self:kit_dir(atoms) end
  if sel == "kits" then return self:answer(sel, R.kits, self.state, atoms) end
  sel = R.taken(self.state, sel)
  if not sel then return end
  self.holding, self.clock_press = true, R.CLOCK_PRESSES[sel]
  self:answer(sel, R.presses[sel], self.state, atoms)
  self.holding, self.clock_press = false, false
end

-- The first engine's step, time and rush, to the others.
function StepsLua:in_3(sel, atoms)
  local st = self.state
  if st.engine == 1 then return end
  if RUSH[sel] then return self:outlet(1, sel, atoms) end
  if sel == "step" then
    R.follow_step(st, atoms[1])
    if R.one_waits(st) then self:answer(sel, R.take_one, st) end
    return self:internal("tick", { atoms[2] })
  end
  if sel == "timing" then self:internal(sel, atoms) end
end

function StepsLua:in_2(sel, atoms)
  if sel == "sync" then
    self:save_now()
    if F.stop(self, "sampler") then self:sampler_check() end
    return
  end
  -- A follower steps with the first engine (in_3), never its own clock.
  if sel == "tick" and self.state.engine > 1 then return end
  -- What waits for step 1 goes, and is answered, before the step is decided (R.one_waits).
  if sel == "tick" and R.one_waits(self.state) then self:answer(sel, R.take_one, self.state) end
  -- What the Pd patch says may change the sampler's sound: a song's sampler, a section's tweaks, a song patch recalled.
  if sel ~= "tick" and sel ~= "start" and sel ~= "stop" then self.sampler_moved = true end
  if sel == "restore" or sel == "restore-old" then
    -- the pattern is replaced: what was held is the old one's, and u_song's sync put it already
    F.stop(self, "save")
  end
  self.ticking, self.bar_due = sel == "tick", nil
  self:internal(sel, atoms)
  self.ticking = false
  if sel == "restore" or sel == "restore-old" or sel == "restore-sampler" then self:sampler_check() end
  if sel == "restore-tweaks" then F.soon(self, "sampler", SAVE_EVERY) end
  -- After the step's hits and whatever waited for the 1, the same step to c_melody.
  if sel == "tick" and self.state.last_count then
    local st = self.state
    self:outlet(11, "step", { st.last_count, st.last_ms, (st.master - 1) % R.global_last(st) + 1 })
  end
  -- And to the other engines, which step with it.
  if sel == "tick" and self.state.stepped then
    local st = self.state
    st.stepped = false
    self:outlet(13, "step", { (st.master - 1) % R.global_last(st) + 1, st.bpm })
  end
  if self.bar_due then
    local e = self.bar_due
    self.bar_due = nil
    self:outlet(OUTLET.bar, e[2], e[3])
  end
end
