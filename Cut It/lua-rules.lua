-- lua-rules.lua -- what the rules share, every abstraction's .lua beside it: the small helpers, a
-- report's shape, the phone's lists laid end to end, and the instruments' names. Plain Lua with no
-- Pd in it, as the rules are. A rule file loads it from beside itself, by its own path, so the faces,
-- the Lua tests and phone/state-at.py load it the same way:
--   local H = dofile((debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "") .. "lua-rules.lua")
-- It sits beside no abstraction, so it is named for what it is (ref/conventions.md, File naming).

local H = {}

-- A number as it came, or 0 for anything else: an atom off a list can be a symbol.
function H.num(x)
  return type(x) == "number" and x or 0
end

-- x held between lo and hi.
function H.clip(x, lo, hi)
  if x < lo then return lo end
  if x > hi then return hi end
  return x
end

-- A warn or a fail as u_err takes it (C-12): <level> <module> <text>, the text one symbol of 21
-- characters at most.
function H.report(module, level, text)
  return { "err", level, { module, string.sub(text, 1, 21) } }
end

-- A table of the phone's fields, each { name, how many atoms, writer }, laid end to end: how many
-- atoms in all, and where each field begins, 1 the first. phone/state-at.py writes the app's
-- positions from them.
function H.laid(fields)
  local n, at = 0, {}
  for _, f in ipairs(fields) do
    at[f[1]] = n + 1
    n = n + f[2]
  end
  return n, at
end

-- The atoms of those fields, for state st, each written by its own writer.
function H.written(fields, st)
  local a = {}
  for _, f in ipairs(fields) do f[3](st, a) end
  return a
end

-- The instruments a voice plays on. The two synths, in the order c_synth's outlets sit: fm the
-- M-VAVE FM-1, strings the Waldorf Streichfett, each one voice's at a time (Brendan, 2026-11-06).
-- Then the Pd voices, c_mono's waveforms, as many voices' as like. And the drum kit, the drum
-- voice's alone.
H.SYNTHS = { "fm", "strings" }
H.PD_VOICES = { "sine", "saw", "square" }
H.KIT = "kit"
H.HARDWARE = { fm = true, strings = true }

-- The synths and then the Pd voices, the order c_melody numbers them in.
function H.melodic()
  local all = {}
  for _, m in ipairs(H.SYNTHS) do all[#all + 1] = m end
  for _, m in ipairs(H.PD_VOICES) do all[#all + 1] = m end
  return all
end

return H
