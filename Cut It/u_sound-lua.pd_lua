-- u_sound-lua -- u_sound.lua's Pd face, made inside u_sound.pd as [u_sound-lua <state directory>]. It reads the
-- instruments' and the factory's tables, the DX7 library and the library of presets beside the songs (seeding it
-- from the factory and the songs the first time), writes that library whole when it changes, turns messages into
-- calls on the rules and the rules' answers into outlets, and nothing else. ref/component/patches.md.
--
-- inlet 1: u_map's <row>:<param> <value>. inlet 2: the phone's sound <cmd> ..., through u_net. inlet 3:
-- u_sound.pd's own -- restore <key> <atoms...>, sync off the state bus, rows, init, and u_song's kit-move <kit> <a> <b> <fallback>, two pads
-- of a kit swapped, off kit-move (R.kit_move). outlet 1: to m_fm1. outlet 2: to m_streich.
-- outlet 3: tone, to the c_melody engines. outlet 4: sound <atoms>, to u_net, and dx7 <bank> <name family...>, a
-- bank's voices the phone asked for, sent once. outlet 5: section sounds <atoms> or section presets <atoms>, to put
-- on the state bus. outlet 6: err. outlet 7: a bang on init, the proof the Lua loaded. outlet 8: heard, to u_perform.
-- outlet 9: a bang when the sampler's sound is saved, to c_steps. outlet 10: sound <11 atoms>, to g_grid. outlet 11: to c_keys.
-- outlet 12: name <row> <name>, to u_patches, a row named after the saved patch it plays.

local SoundLua = pd.Class:new():register("u_sound-lua")

local R = dofile(SoundLua._loadpath .. "u_sound.lua")
-- u_song's rules, for where its songs' files are: the library is seeded from them.
local Song = dofile(SoundLua._loadpath .. "u_song.lua")

local OUTLET = { fm = 1, strings = 2, engine = 3, phone = 4, save = 5, err = 6, heard = 8, steps = 9, keys = 11,
                 patches = 12 }

local F = dofile(SoundLua._loadpath .. "lua-face.lua")
F.carry(SoundLua, R, OUTLET, 3, 7)
F.clocks(SoundLua, { "save", "show", "library" })

-- A library seeded at load is written once the object is made: its outlets, which a failed write
-- reports on, aren't there while initialize runs.
local made = SoundLua.postinitialize
function SoundLua:postinitialize()
  made(self)
  if self.lib_unwritten then F.soon(self, "library", 0) end
end

local SAVE_EVERY, SHOW_EVERY = 300, 60

local function read(path)
  local fh = io.open(path, "r")
  if not fh then return nil end
  local text = fh:read("a")
  fh:close()
  return text
end

function SoundLua:initialize(_, atoms)
  self.inlets, self.outlets = 3, 12
  -- With no state directory (a gate's u_sound alone), there is no library file: nothing read or written.
  self.dir = type(atoms[1]) == "string" and atoms[1] or nil
  self.state = R.new(F.read(self, "cut-it-instruments.txt"), F.read(self, "cut-it-factory.txt"))
  -- The DX7 library's banks, in cut-it-dx7.txt's order. One that isn't there is no error: the files are
  -- outside git, and its voices just aren't sent (ref/component/patches.md).
  local files, families = R.parse_library(F.read(self, "cut-it-dx7.txt"))
  self.state.bank_files, self.state.bank_family = files, families
  for i, name in ipairs(files) do
    local bank = F.read(self, "dx7/" .. name, true)
    if bank and not R.bank(self.state, i, bank) then self:error("u_sound-lua: not a DX7 bank: " .. name) end
  end
  if self.dir then self:load_library() end
  return true
end

-- The library of presets, or, the first time, the library seeded from the factory and every song's saved
-- patches, each song's draft or else its saved file, and written at once.
function SoundLua:load_library()
  local text = read(self.dir .. "/" .. R.LIBRARY)
  if text then
    R.load_library(self.state, text)
    return
  end
  local ix = Song.parse_index(read(self.dir .. "/" .. Song.INDEX))
  local texts = {}
  for _, id in ipairs(ix and ix.songs or { 1 }) do
    local s, d = Song.files(id)
    texts[#texts + 1] = read(self.dir .. "/" .. d) or read(self.dir .. "/" .. s)
  end
  R.seed_library(self.state, texts)
  self.lib_unwritten = true
end

function SoundLua:library_due()
  self.lib_unwritten = false
  self:write_library()
end

-- The library written whole or not at all: into a neighbor, then renamed over it, as a song is. Not while
-- the state folder isn't there, which state-dir.sh makes at load on the device and nothing makes for main.pd
-- on the Mac: it stays to write.
function SoundLua:write_library()
  local there = io.open(self.dir, "r")
  if not there then return end
  there:close()
  self.state.lib_dirty = false
  local ok, text = pcall(R.library_text, self.state)
  if not ok then return end
  local path = self.dir .. "/" .. R.LIBRARY
  local tmp = path .. ".tmp"
  local fh = io.open(tmp, "w")
  local done = fh and fh:write(text) and fh:close()
  if done then done = os.rename(tmp, path) end
  if not done then
    if fh then os.remove(tmp) end
    self:outlet(6, "fail", { "u_sound", "library-write-failed" })
  end
end

function SoundLua:save_due()
  local ok, lines = pcall(R.save_lines, self.state)
  if not ok then return end
  for _, line in ipairs(lines) do self:outlet(5, "section", line) end
end

-- What the phone and the grid show, each when it differs from the last sent.
function SoundLua:show_due()
  if not F.changed(self, "phone", 4, "sound", R.phone, self.state) then return end
  F.changed(self, "grid", 10, "sound", R.grid, self.state)
end

function SoundLua:answered()
  if self.state.lib_dirty and self.dir then self:write_library() end
  F.soon(self, "show", SHOW_EVERY)
  if self.state.dirty_sounds and F.soon(self, "save", SAVE_EVERY) then self.state.dirty_sounds = false end
end

function SoundLua:in_1(sel, atoms)
  if sel == "list" then sel = atoms[1]; atoms = { atoms[2] } end
  self:answer("mapped", R.mapped, self.state, sel, atoms[1])
end

function SoundLua:in_2(sel, atoms)
  -- A command with no argument reaches here as a symbol.
  if sel == "symbol" then sel, atoms = atoms[1], {} end
  self:answer(tostring(sel), R.phone_cmds[sel], self.state, atoms)
end

function SoundLua:in_3(sel, atoms)
  -- sync, off the state bus: u_song is about to save, start a section or load a song, so what's held back is
  -- put now, in the section still playing (ref/component/songs.md).
  if sel == "sync" then
    if F.stop(self, "save") then
      self.state.dirty_sounds = false
      self:save_due()
    end
    return
  end
  self:internal(sel, atoms)
end
