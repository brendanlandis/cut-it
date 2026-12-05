-- standin.lua -- the instrument's rules for phone/standin.py, which runs it from the repo's root: the patches,
-- the page, the controls in play, the sounds and the songs, each the patch's own Lua (u_patches, u_perform,
-- u_sound, u_song, c_steps, c_melody) with no Pd around it. standin.py hands it each press the app sends, as
-- one line of tab-separated words, and it answers with every state the phone reads, one line each: the
-- address, then the atoms, tab-separated, then a line "." to end them. Only the cords between u_patches and
-- the three that follow it are wired here, as u_root wires them, the drums' presses, the phone's and a
-- control in play's, to the one sampler, an instrument's control in play to the sounds, and the phone's melody presses
-- to the one generator, by its own R.inputs. The sounds have the DX7 library, as u_sound-lua reads it, and a
-- message the sounds send the phone once (a bank's names) is a line "!", then its address and atoms.
--
--   lua phone/standin.lua [<page>]     <page> is perform (the default), songs, or patch:<row> or setup:<row>

local function read(path)
  local f = assert(io.open(path, "r"))
  local s = f:read("a")
  f:close()
  return s
end

local V = dofile("Cut It/u_patches.lua")
local P = dofile("Cut It/u_perform.lua")
local S = dofile("Cut It/u_sound.lua")
local G = dofile("Cut It/u_song.lua")
local D = dofile("Cut It/c_steps.lua")
local M = dofile("Cut It/c_melody.lua")

local patches = V.new()
local perform = P.new(read("Cut It/cut-it-controls.txt"))
local sound = S.new(read("Cut It/cut-it-instruments.txt"), read("Cut It/cut-it-factory.txt"))
do
  local files, families = S.parse_library(read("Cut It/cut-it-dx7.txt"))
  sound.bank_files, sound.bank_family = files, families
  for i, name in ipairs(files) do
    local f = io.open("Cut It/dx7/" .. name, "rb")
    if f then
      S.bank(sound, i, f:read("a"))
      f:close()
    end
  end
end
local song = G.new()
local drums = D.new(1, 1)
local melody = M.new(nil, 1)

-- A press to the drums, if it is the sampler's, as c_steps-lua takes one (R.taken, R.presses): the stand-in's one
-- sampler is engine 1, on show.
local function drum(sel, a)
  local name = D.taken(drums, sel)
  if name and D.presses[name] then return D.presses[name](drums, a) end
  return {}
end

-- A control in play, as u_map's destination route passes it on: the drums' to the kit, <arg> <value>; an
-- instrument's to the sounds, <row>:<param> <value>.
local function play(outs)
  for _, o in ipairs(outs or {}) do
    local a = o[3] or {}
    if o[1] == "route" and a[1] == "drums" then drum(a[2], { a[3] }) end
    if o[1] == "route" and a[1] == "instrument" then S.mapped(sound, a[2], a[3]) end
  end
end

-- What u_patches says to the others, as u_root's cords carry it.
local function route(outs)
  for _, o in ipairs(outs or {}) do
    local outlet, sel, atoms = o[1], o[2], o[3] or {}
    local into
    if outlet == "perform" then into = { P.internal[sel], perform }
    elseif outlet == "sound" then into = { S.internal[sel], sound }
    elseif outlet == "save" and sel == "rows" then into = { G.internal.rows, song }
    elseif outlet == "err" then io.stderr:write("standin: " .. table.concat(atoms, " ", 1, #atoms) .. "\n")
    end
    if into and into[1] then into[1](into[2], atoms) end
  end
end

-- The song to start from: five patches, one of each behavior, as the phone would add them.
for _, v in ipairs({ { 1, "sequencer", "sampler" }, { 2, "harmony", "strings" }, { 3, "melody", "fm" },
                     { 4, "keys", "sine" }, { 5, "notes", "saw" } }) do
  route(V.add(patches, v))
end
-- Each add leaves its setup on show; its right button again is the performance page, and the page asked for
-- is opened from there by its own button, so u_perform and u_sound hear of it as they would.
if patches.kind == "setup" then route(V.right(patches, patches.row)) end
local page, row = (arg[1] or "perform"):match("^(%a+):?(%d*)$")
if page == "patch" then route(V.left(patches, tonumber(row)))
elseif page == "setup" then route(V.right(patches, tonumber(row)))
elseif page == "songs" then route(V.aux(patches))
elseif page ~= "perform" then error("standin: no page " .. tostring(arg[1]))
end

-- Each press: its first word says whose it is, as u_net's route does.
local handlers = {
  patches = { V.phone_cmds, patches },
  perform = { P.phone_cmds, perform },
  sound = { S.phone_cmds, sound },
  sections = { G.phone_cmds, song },
  songs = { G.songs_cmds, song },
  melody = { M.inputs, melody },
}
-- The drums', by c_steps' own table, whatever the phone names.
local drum_cmds = setmetatable({}, { __index = function(_, sel) return function(_, a) return drum(sel, a) end end })
handlers.drums = { drum_cmds, drums }

local function atom(w)
  return tonumber(w) or w
end

local function line(address, atoms, once)
  local out = { address }
  if once then table.insert(out, 1, "!") end
  for _, a in ipairs(atoms) do out[#out + 1] = tostring(a) end
  io.write(table.concat(out, "\t"), "\n")
end

local function state()
  for _, s in ipairs({
    { "/cutit/patches", V.phone, patches },
    { "/cutit/perform", P.phone, perform },
    { "/cutit/sound", S.phone, sound },
    { "/cutit/lists", G.lists, song },
    { "/cutit/drums", D.phone, drums },
    { "/cutit/melody", M.phone, melody },
    { "/cutit/notes", M.phone_notes, melody },
  }) do
    local ok, atoms = pcall(s[2], s[3])
    if ok then line(s[1], atoms) else io.stderr:write("standin: " .. s[1] .. ": " .. tostring(atoms) .. "\n") end
  end
  io.write(".\n")
  io.flush()
end

state()
for l in io.lines() do
  local words = {}
  for w in l:gmatch("[^\t]+") do words[#words + 1] = w end
  local who, cmd = words[1], words[2]
  local h = handlers[who]
  local f = h and h[1][cmd]
  if f then
    local a = {}
    for i = 3, #words do a[#a + 1] = atom(words[i]) end
    local ok, outs = pcall(f, h[2], a)
    if not ok then io.stderr:write("standin: " .. l .. ": " .. tostring(outs) .. "\n")
    elseif who == "patches" then route(outs)
    elseif who == "perform" then play(outs)
    elseif who == "sound" then
      for _, o in ipairs(outs or {}) do
        if o[1] == "phone" then line("/cutit/" .. o[2], o[3], true) end
      end
    end
  end
  state()
end
