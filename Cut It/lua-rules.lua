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

-- A patch's or a preset's name: lowercase, one symbol, spaces as _, this long at most, or nil for one with
-- nothing left. The phone shows each _ as a space, and sends a name typed with spaces as one symbol with them
-- in it (Brendan, 2026-11-29: "they should all be able to have spaces in the name"). A row's patch and the saved
-- patch it plays share one (Brendan, 2026-11-29), so u_patches and u_sound make it alike. A number in it reads
-- as typed: a name like 606 comes back from a song's file as one.
H.MAX_NAME = 16
function H.name(words)
  local t = {}
  for _, w in ipairs(type(words) == "table" and words or { words }) do
    if type(w) == "number" then w = string.format("%g", w) end
    if type(w) == "string" then t[#t + 1] = w end
  end
  local s = table.concat(t, "_"):lower():gsub("%s", "_"):gsub("[^%w_%-']", ""):gsub("_+", "_")
  s = s:gsub("^_", ""):sub(1, H.MAX_NAME):gsub("_$", "")
  return s ~= "" and s or nil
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

-- The instruments a patch plays on. The two synths, in the order c_synth's outlets sit: fm the
-- M-VAVE FM-1, strings the Waldorf Streichfett, each one patch's at a time (Brendan, 2026-11-06).
-- Then the Pd instruments, c_mono's waveforms, as many patches' as like. And the drum kit, the
-- sequencer patches' alone.
H.SYNTHS = { "fm", "strings" }
H.PD_INSTRUMENTS = { "sine", "saw", "square" }
H.KIT = "kit"
H.HARDWARE = { fm = true, strings = true }

-- How many generator engines there are, c_melody built this many times in u_root.pd, each a harmony line and
-- a melody line: one a row, so every row's patch can be either (Brendan, 2026-11-28). A section saves each
-- one's part, melody, then melody-2 to melody-8.
H.ENGINES = 8

-- An engine's part, as a section saves it.
function H.engine_part(e)
  return e == 1 and "melody" or ("melody-" .. e)
end

-- How many drum sequencers there are, c_steps and c_kit built this many times in u_root.pd, one a
-- sequencer patch (Brendan, 2026-11-29: "4, sounds up to 6 s", each kit's buffers taking some 90 MB).
-- Each has its own pattern, a section's part, and its own kit's sound, a song's: drums and kit for the
-- first, then drums-2 and kit-2 to drums-4 and kit-4.
H.KITS = 4
function H.kit_part(e)
  return e == 1 and "drums" or ("drums-" .. e)
end
function H.kit_key(e)
  return e == 1 and "kit" or ("kit-" .. e)
end

-- A row's place after a patch is moved from one row to another, the rows between closing up behind it as
-- a list's do (the phone's rails, Brendan, 2026-11-28: "just as with songs and sections"). Row 0, none,
-- stays 0.
function H.row_moved(r, from, to)
  if r == from then return to end
  if from < to and r > from and r <= to then return r - 1 end
  if from > to and r >= to and r < from then return r + 1 end
  return r
end

-- A table kept by row, 1 to n, after that move: each row's entry where its row now is.
function H.moved(t, from, to, n)
  local out = {}
  for r = 1, n do out[H.row_moved(r, from, to)] = t[r] end
  return out
end

-- The synths and then the Pd instruments, the order c_melody numbers them in.
function H.melodic()
  local all = {}
  for _, m in ipairs(H.SYNTHS) do all[#all + 1] = m end
  for _, m in ipairs(H.PD_INSTRUMENTS) do all[#all + 1] = m end
  return all
end

return H
