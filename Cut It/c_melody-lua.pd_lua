-- c_melody-lua -- c_melody.lua's Pd face, made inside c_melody.pd as [c_melody-lua <engine>]. It turns
-- messages into calls on the rules and the rules' answers into outlets, and nothing else.
--
-- inlet 1: <note> <velocity> from m_nanokey, <control> <0-1>, the roll pads and the home pad from u_map, and
-- step <count> <ms> from c_steps, and set <control> <value>, the roll pads and the home pad from u_net, and
-- u_sound's tone, hear and knobs, each for one engine. inlet 2: c_melody.pd's own -- restore <the saved line>, stage
-- <the saved line> and commit, sync, start, stop, init.
-- outlet 1: <synth> <note> <velocity> <ms>, to the note timing. outlet 2: melody <the line>, to
-- put. outlet 3: err. outlet 4: a bang on init, the proof the Lua loaded. outlet 5: a control's row.
-- outlet 6: melody <what the phone shows>, to u_net. outlet 7: <3 or 4> <wave, or -1 for off>, to the
-- Pd voices, c_mono: 3 the melody's, 4 the chords' four. outlet 8: a bang to start the transport.
-- outlet 9: here <step> <melody step> <notes step>, the loops' places, to u_net. outlet 10: notes <what the
-- melody grid and the piano roll show>, to u_net, at most every NOTES_EVERY ms, and at once after a piano roll
-- press. outlet 11: held <chord> <step> <note>, to g_grid.
-- outlet 12: <3 or 4> <param> <value>, a Pd voice's parameter, to c_mono. outlet 13: knobs <engine> <h or m>
-- <name> <value> ..., each line's playing knobs, to u_sound, when they change, from the engine on show.
--
-- There are as many of these as u_patches.lua's R.ENGINES. Only the one whose patch is on show hears the
-- Launchpad, the phone and the nanoKEY, and speaks to them; a message e<n>-<name>, from u_perform, is for
-- engine n, on show or not.

local MelodyLua = pd.Class:new():register("c_melody-lua")

local R = dofile(MelodyLua._loadpath .. "c_melody.lua")

local OUTLET = { play = 1, save = 2, err = 3, disp = 5, mono = 7, start = 8, here = 9, held = 11, tone = 12 }

local F = dofile(MelodyLua._loadpath .. "lua-face.lua")
F.carry(MelodyLua, R, OUTLET, 2, 4)
F.clocks(MelodyLua, { "save", "roll", "notes", "commit" })

-- The line is a few hundred numbers, so a fader's drag puts it at most this often. What a roll changes is
-- not put at all until something needs it: sync, which u_song sends before it acts, so a loop
-- drifting writes nothing to the card.
local SAVE_EVERY = 100
local ROLL_EVERY = 12
-- The melody grid is 73 numbers, and at a low lock changes on every step, so it goes at most this often.
local NOTES_EVERY = 250

function MelodyLua:initialize(_, atoms)
  self.inlets, self.outlets = 2, 13
  self.engine = type(atoms[1]) == "number" and math.floor(atoms[1]) or 1
  self.part = self.engine == 1 and "melody" or ("melody-" .. self.engine)
  self.active = self.engine == 1
  self.state = R.new(nil, self.engine)
  return true
end

function MelodyLua:hold(e)
  if e[1] == "save" then
    if self.holding then
      F.soon(self, "save", SAVE_EVERY)
    else
      self:outlet(2, self.part, e[3])
    end
    return true
  end
  if (e[1] == "here" or e[1] == "disp" or e[1] == "held") and not self.active then return true end
  return false
end

-- The line put now, held or not.
function MelodyLua:save_now()
  F.stop(self, "save")
  self:save_due()
end

function MelodyLua:save_due()
  local ok, e = pcall(R.save, self.state)
  if ok then self:outlet(2, self.part, e[3]) end
end

function MelodyLua:roll_due()
  self.state.show = true
  self:answer("roll-next", R.roll_next, self.state)
end

-- A section's line read ahead (R.stage), started now. An engine no patch plays starts it this many ms after
-- step 1, its own number, so that instant holds only the ones heard (Brendan, 2026-12-04: a glitch there).
-- Its steps till then wait, and play after it, so its loops keep their place; anything else it hears before
-- then starts it first.
function MelodyLua:commit_due()
  F.stop(self, "commit")
  self.state.show = true
  F.stop(self, "save")
  self:internal("commit", {})
  local due = self.steps_due
  self.steps_due = nil
  for _, a in ipairs(due or {}) do self:in_1("step", a) end
end

function MelodyLua:notes_due()
  self.state.show_notes = false
  local ok, now = pcall(R.phone_notes, self.state)
  if ok then self:outlet(10, "notes", now) end
end

-- After every answer, what the phone shows, out the sixth outlet only when it differs from the last
-- one sent.
function MelodyLua:answered()
  -- Chords queued to roll go one at a time, so a whole new loop is no burst of work in one audio block.
  if #self.state.to_roll > 0 or #self.state.to_roll_m > 0 then F.soon(self, "roll", ROLL_EVERY) end
  if not self.active then
    self.state.show, self.state.show_notes, self.state.notes_now = false, false, false
    return
  end
  if self.state.notes_now then
    self.state.notes_now = false
    F.stop(self, "notes")
    self:notes_due()
    self.notes_sent = true
  elseif self.state.show_notes and F.soon(self, "notes", self.notes_sent and NOTES_EVERY or 20) then
    self.notes_sent = true
  end
  -- Only when something it shows may have changed, not on every step.
  if not self.state.show then return end
  self.state.show = false
  F.changed(self, "phone", 6, "melody", R.phone, self.state)
  F.changed(self, "knobs-h", 13, "knobs", R.knobs, self.state, "h")
  F.changed(self, "knobs-m", 13, "knobs", R.knobs, self.state, "m")
end

function MelodyLua:in_1(sel, atoms)
  if F.waiting(self, "commit") then
    if sel == "step" then
      self.steps_due = self.steps_due or {}
      self.steps_due[#self.steps_due + 1] = atoms
      return
    end
    self:commit_due()
  end
  if sel == "active" then
    local now = atoms[1] == self.engine
    if now and not self.active then
      F.forget(self, "phone")
      F.forget(self, "knobs-h")
      F.forget(self, "knobs-m")
      self.state.show, self.state.show_notes = true, true
    end
    self.active = now
    if now then self:answered() end
    return
  end
  if sel ~= "step" and sel ~= "assign" and sel ~= "tone" and sel ~= "hear" and sel ~= "knobs" then
    local e, name = tostring(sel):match("^e(%d+)%-(.+)$")
    if e then
      if tonumber(e) ~= self.engine then return end
      sel = name
    elseif not self.active then
      return
    end
    self.state.show = true
  end
  self.holding = true
  self:answer(sel, R.inputs[sel], self.state, atoms)
  self.holding = false
end

function MelodyLua:in_2(sel, atoms)
  if F.waiting(self, "commit") then self:commit_due() end
  -- A section's line, read on the old section's last step, changes nothing until its commit (R.stage).
  if sel == "stage" then
    self:internal(sel, atoms)
    return
  end
  if sel == "commit" then
    if R.silent(self.state) then F.soon(self, "commit", self.engine) else self:commit_due() end
    return
  end
  self.state.show = true
  if sel == "sync" then
    if F.waiting(self, "save") or self.state.dirty then self:save_now() end
    return
  end
  if sel == "restore" then F.stop(self, "save") end
  self:internal(sel, atoms)
  -- Its starting line, put at load as every part puts its own: what a blank section starts as.
  if sel == "init" then self:save_now() end
end
