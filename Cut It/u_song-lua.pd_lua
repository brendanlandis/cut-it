-- u_song-lua -- u_song.lua's Pd face, made inside u_song.pd as [u_song-lua $1]. It turns messages
-- into calls on the rules and the rules' answers into outlets, reads the songs' files at the load
-- and writes them when the rules ask: what the store does is in u_song.lua.
-- ref/component/songs.md.
--
-- creation arg: the state directory, u_state's, absolute with no trailing slash: the songs' list
-- and the setlists are cut-it-songs.txt there, and each song is two files, its saved song and its
-- draft, cut-it-song.txt and cut-it-song-draft.txt for song 1 and cut-it-song-<id>.txt and
-- cut-it-song-<id>-draft.txt for the rest (R.files).
-- inlet 1: u_map's top row and the Organelle's keys -- top <1-8>, key <1-25>.
-- inlet 2: the phone's sections, through u_net -- select, blank, copy, saveas, up, down, length, delete,
-- name, tweaks (R.phone_cmds); and its songs and setlists, songs <command> ... (R.songs_cmds).
-- inlet 3: u_song.pd's own -- put <key> <atoms...> off the state bus, bar and recall <key> from
-- c_steps, start and stop, load at the restore, flush on the draft's timer, init.
-- outlet 1: to g_grid -- top <8 lamps>, when it changes.
-- outlet 2: to u_net, when it changes: lists <R.lists' atoms>, the setlists, the songs and the
-- loaded song's sections, whole.
-- outlet 3: to the state bus: restore <key> <atoms...>, a section starting, at a bar one at a time
-- (LATER_EVERY), with stage <key> <atoms...> for each part it reads ahead and commit <key> on step 1, and sync before a press, a phone command, start or stop, so a part holding back a put puts
-- it first.
-- outlet 4: err. outlet 5: a bang on init, the proof the Lua loaded. outlet 6: to the kit-move bus, kit-move
-- <kit> <a> <b> <fallback>, two pads of a kit swapped, once their files are (R.kit_move), to every c_steps and
-- u_sound.
--
-- A Lua error leaves outlet 4 as fail u_song lua-<selector>, and its text goes to Pd's console
-- where there is one: the device has none (C-12). A file that can't be written is fail u_song
-- write-failed.

local SongLua = pd.Class:new():register("u_song-lua")

-- The rules, from the file beside this one, loaded when this file is: a reload of the class
-- (`; pdluax reload u_song-lua`) reloads them too, and every object keeps its songs.
local R = dofile(SongLua._loadpath .. "u_song.lua")

local OUTLET = { state = 3, err = 4, kit = 6 }

-- Answering under pcall, the proof bang on init and the dispatch shortcut are lua-face.lua's,
-- shared by every class that carries rules into Pd.
local F = dofile(SongLua._loadpath .. "lua-face.lua")
F.carry(SongLua, R, OUTLET, 3, 5)
F.clocks(SongLua, { "later", "gc" })

-- A section starting at a bar restores what it doesn't hold for its step 1, the four drum patterns the bulk
-- of it, some 2,300 atoms. All at once, on the old section's last step, they were 4.6 ms on the Organelle
-- beside the step's own work, which a 6 ms audio buffer doesn't cover: a glitch at the change (Brendan,
-- 2026-12-04). Nothing they change is heard before step 1, so they go one at a time, this many ms apart,
-- each in an audio block of its own, and any left go at once before u_song hears anything else. The melody
-- lines read ahead for step 1 (R.STAGED) go the same way.
local LATER_EVERY = 2

function SongLua:initialize(_, atoms)
  self.inlets, self.outlets = 3, 6
  self.dir = type(atoms[1]) == "string" and atoms[1] or "."
  self.state = R.new()
  return true
end

local function read(path)
  local fh = io.open(path, "r")
  if not fh then return nil end
  local text = fh:read("a")
  fh:close()
  return text
end

-- A file written whole or not at all: into a neighbor, then renamed over it, so a power cut
-- mid-write leaves the last good file.
function SongLua:write(name, text)
  local path = self.dir .. "/" .. name
  local tmp = path .. ".tmp"
  local fh = io.open(tmp, "w")
  local ok = fh and fh:write(text) and fh:close()
  if ok then ok = os.rename(tmp, path) end
  if not ok then
    if fh then os.remove(tmp) end
    self:outlet(4, "fail", { "u_song", "write-failed" })
  end
end

-- Both of one song's files, the saved song and the draft, so the two agree.
function SongLua:write_song(id, saved, draft)
  local s, d = R.files(id)
  self:write(s, R.text(saved))
  self:write(d, R.text(draft))
end

-- After every answer: the top row's lamps and the phone's lists, each when it differs from the
-- last sent; a song's two files, the saved song and the draft beside it, when a save, a rename or
-- a new song asked for them; and the files of a song deleted, gone.
function SongLua:answered()
  -- Step 1's parts going out change none of it, and the lists cost half a ms there.
  if self.quiet then return end
  local st = self.state
  F.changed(self, "top", 1, "top", R.top, st)
  local ok2, unsaved = pcall(R.unsaved, st)
  -- The lists change with what a put changes only through the song loaded's unsaved, so a put
  -- that leaves that as it was skips them: a knob's sweep puts many.
  if not (self.putting and ok2 and unsaved == self.lists_unsaved) then
    self.lists_unsaved = ok2 and unsaved
    F.changed(self, "lists", 2, "lists", R.lists, st, ok2 and unsaved)
  end
  for _, rec in ipairs(st.songs or {}) do
    if rec.write_saved then
      rec.write_saved, rec.dirty = false, false
      self:write_song(rec.id, rec.saved, rec.song)
    end
  end
  if st.removed and #st.removed > 0 then
    for _, id in ipairs(st.removed) do
      local s, d = R.files(id)
      os.remove(self.dir .. "/" .. s)
      os.remove(self.dir .. "/" .. d)
    end
    st.removed = {}
  end
end

-- A part may hold its put back while it changes fast: c_steps sends its pattern at most every
-- 100 ms (ref/component/sequencer.md). Anything here that saves, reverts, copies, starts a section
-- or loads a song needs the latest, so it asks for it first: sync on the state bus, which a
-- holding part answers with its put at once, landing here, in the section still playing, before
-- the press.
function SongLua:sync()
  self:catch_up()
  self:outlet(3, "sync", {})
end

-- Lua's garbage collector, for every class, from init on (lua-face.lua, F.collect).
function SongLua:gc_due()
  F.collect_due(self)
end

function SongLua:later_due()
  local q = self.later
  if not q then return end
  local e = table.remove(q, 1)
  if #q > 0 then F.soon(self, "later", LATER_EVERY) else self.later = nil end
  self:outlet(OUTLET.state, e[2], e[3])
end

-- Whatever a bar left to send, all of it now.
function SongLua:catch_up()
  local q = self.later
  if not q then return end
  F.stop(self, "later")
  self.later = nil
  for _, e in ipairs(q) do self:outlet(OUTLET.state, e[2], e[3]) end
end

-- Whether a part's restore is still to go: what it puts until then is the old section's, about to be replaced.
function SongLua:waits(key)
  for _, e in ipairs(self.later or {}) do
    if e[3][1] == key then return true end
  end
  return false
end

function SongLua:in_1(sel, atoms)
  self:sync()
  self:answer(sel, R.presses[sel], self.state, atoms)
end

-- The kits there are, the folders of the state directory's kits/, sorted as c_sampler's [file glob] lists them:
-- what an engine plays whose song names no kit (H.fallback_kit). None where the shell can't be asked.
function SongLua:kits()
  local out = {}
  local ok, p = pcall(io.popen, "LC_ALL=C ls -1 '" .. self.dir .. "/kits' 2>/dev/null")
  if not ok or not p then return out end
  for name in p:lines() do out[#out + 1] = name end
  p:close()
  return out
end

-- Two pads' files in a kit's folder swapped (R.kit_move), NN.wav and their lines of names.txt, so c_sampler reads
-- each sound on the pad it moved to and the phone shows its name there; tools/sync.py renames the Mac's samples
-- to follow. A pad with no file leaves none where the other's was.
function SongLua:hold(e)
  -- A bar's restores and stages, kept to go one at a time (LATER_EVERY).
  if self.spreading and e[1] == "state" and (e[2] == "restore" or e[2] == "stage") then
    self.later = self.later or {}
    table.insert(self.later, e)
    return true
  end
  if e[1] ~= "files" then return false end
  local kit, i, j = tostring(e[3][1]), e[3][2], e[3][3]
  local dir = self.dir .. "/kits/" .. kit
  local a, b = string.format("%s/%02d.wav", dir, i), string.format("%s/%02d.wav", dir, j)
  local tmp = dir .. "/.moving.wav"
  local had = os.rename(a, tmp)
  os.rename(b, a)
  if had then os.rename(tmp, b) end
  local fh = io.open(dir .. "/names.txt", "r")
  if fh then
    local names = {}
    for line in fh:lines() do names[#names + 1] = line end
    fh:close()
    for k = #names + 1, 16 do names[k] = "" end
    names[i], names[j] = names[j], names[i]
    self:write("kits/" .. kit .. "/names.txt", table.concat(names, "\n") .. "\n")
  end
  return true
end

-- The phone's section commands as they come, and its song and setlist commands after songs: the
-- command, then what follows it; kit-move with the kits there are.
function SongLua:in_2(sel, atoms)
  self:sync()
  if sel == "songs" then
    local rest = {}
    for i = 2, #atoms do rest[#rest + 1] = atoms[i] end
    local kits = atoms[1] == "kit-move" and self:kits() or nil
    self:answer("songs", R.songs_cmds[atoms[1]], self.state, rest, kits)
    return
  end
  self:answer(sel, R.phone_cmds[sel], self.state, atoms)
end

-- The load reads the index and every song's files and hands their text to the rules; the flush
-- writes each draft that has changed, and the index, never before the load has read them
-- (ref/component/state.md, u_state must never write a file it has not yet read).
function SongLua:in_3(sel, atoms)
  local st = self.state
  if sel == "put" then
    if self:waits(atoms[1]) then return end
  else
    self:catch_up()
  end
  if sel == "load" then
    local index = read(self.dir .. "/" .. R.INDEX)
    local ix = R.parse_index(index)
    local files = {}
    for _, id in ipairs(ix and ix.songs or {}) do
      if id ~= 1 then
        local s, d = R.files(id)
        files[id] = { read(self.dir .. "/" .. d), read(self.dir .. "/" .. s) }
      end
    end
    local s1, d1 = R.files(1)
    self:answer("load", R.load, st, read(self.dir .. "/" .. d1), read(self.dir .. "/" .. s1),
                index, files)
  elseif sel == "flush" then
    if not st.loaded then return end
    for _, rec in ipairs(st.songs) do
      if rec.dirty then
        rec.dirty = false
        local ok, text = pcall(R.text, rec.song)
        if ok then self:write(select(2, R.files(rec.id)), text) end
      end
    end
    if st.index_dirty then
      st.index_dirty = false
      local ok, text = pcall(R.index_text, st)
      if ok then self:write(R.INDEX, text) end
    end
  else
    if sel == "start" or sel == "stop" then self:sync() end
    if sel == "bar" and R.moves_at_bar(st) then self:sync() end
    if sel == "init" and not self.collecting then F.collect(self) end
    self.putting, self.spreading, self.quiet = sel == "put", sel == "bar", sel == "one"
    self:internal(sel, atoms)
    self.putting, self.spreading, self.quiet = false, false, false
    if self.later then F.soon(self, "later", LATER_EVERY) end
  end
end
