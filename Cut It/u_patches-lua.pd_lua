-- u_patches-lua -- u_patches.lua's Pd face, made inside u_patches.pd as [u_patches-lua]. It turns messages
-- into calls on the rules and the rules' answers into outlets, and nothing else. ref/component/patches.md.
--
-- inlet 1: u_map's <arg> <value>: a left or right button, setup. inlet 2: the phone's patches
-- <cmd> ..., through u_net. inlet 3: u_patches.pd's own -- restore <key> <atoms...>, start, stop, init.
-- outlet 1: the page's name, to the mode bus. outlet 2: to g_grid, patches <atoms>. outlet 3: patches,
-- seed and page <atoms>, to the state bus as put section patches, put seed-section patches and put auto page. outlet 4: to the c_melody engines,
-- assign and active. outlet 5: instrument <instrument>, to c_synth. outlet 6: patches <atoms>, to u_net.
-- outlet 7: err. outlet 8: a bang on init, the proof the Lua loaded. outlet 9: rows, to u_perform. outlet 10: rows, to u_sound.
-- outlet 11: seq-row <engine> <row>, clear <engine> and active <engine>, to the four c_steps, on patches-drums.

local PatchesLua = pd.Class:new():register("u_patches-lua")

local R = dofile(PatchesLua._loadpath .. "u_patches.lua")

local OUTLET = { mode = 1, save = 3, seed = 3, page = 3, engine = 4, synth = 5, err = 7, perform = 9, sound = 10,
                 drums = 11 }

local F = dofile(PatchesLua._loadpath .. "lua-face.lua")
F.carry(PatchesLua, R, OUTLET, 3, 8)

function PatchesLua:initialize()
  self.inlets, self.outlets = 3, 11
  self.state = R.new()
  return true
end

-- After every answer: what the grid and the phone show, each when it differs from the last sent.
function PatchesLua:answered()
  F.changed(self, "grid", 2, "patches", R.grid, self.state)
  F.changed(self, "phone", 6, "patches", R.phone, self.state)
end

function PatchesLua:in_1(sel, atoms)
  if sel == "list" then sel = atoms[1]; atoms = { atoms[2] } end
  if type(atoms[1]) == "number" and atoms[1] == 0 then return end
  self:answer(tostring(sel), R.controls[sel], self.state)
end

function PatchesLua:in_2(sel, atoms)
  -- A command with no argument reaches here as a symbol.
  if sel == "symbol" then sel, atoms = atoms[1], {} end
  self:answer(tostring(sel), R.phone_cmds[sel], self.state, atoms)
end

function PatchesLua:in_3(sel, atoms)
  self:internal(sel, atoms)
end
