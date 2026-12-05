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

-- A warn or a fail as u_err takes it (C-12): <level> <source> <text>, the text one symbol of 21
-- characters at most.
function H.report(source, level, text)
  return { "err", level, { source, string.sub(text, 1, 21) } }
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
-- Then the Pd instruments, c_mono's waveforms, as many patches' as like. And the sampler, which plays a
-- kit, sixteen samples, one a pad: the sequencer patches' alone today.
H.SYNTHS = { "fm", "strings" }
H.PD_INSTRUMENTS = { "sine", "saw", "square" }
H.SAMPLER = "sampler"
-- The sampler was called the kit until Brendan's words (2026-12-05): a section, a saved patch or a preset
-- saved before, or a phone not yet reinstalled, still says kit, read as the sampler.
function H.instrument(w)
  return w == "kit" and H.SAMPLER or w
end
H.HARDWARE = { fm = true, strings = true }

-- How many generator engines there are, c_melody built this many times in u_root.pd, each a harmony line and
-- a melody line: one a row, so every row's patch can be either (Brendan, 2026-11-28). A section saves each
-- one's part, melody, then melody-2 to melody-8.
H.ENGINES = 8

-- An engine's part, as a section saves it.
function H.engine_part(e)
  return e == 1 and "melody" or ("melody-" .. e)
end

-- How many drum sequencers there are, c_steps and c_sampler built this many times in u_root.pd, one a
-- sequencer patch (Brendan, 2026-11-29: "4, sounds up to 6 s", each sampler's buffers taking some 90 MB).
-- Each has its own pattern, a section's part, and its own sampler's sound, a song's: drums and sampler for the
-- first, then drums-2 and sampler-2 to drums-4 and sampler-4.
H.SAMPLERS = 4
function H.drums_part(e)
  return e == 1 and "drums" or ("drums-" .. e)
end
function H.sampler_part(e)
  return e == 1 and "sampler" or ("sampler-" .. e)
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

-- The kit a drum line names (c_steps' R.sampler_line, 2026-11-29): a folder of the state directory's kits/, its
-- name a symbol, or a number where a file read one back, as 606. A line that names none plays H.DEFAULT_KIT,
-- and while there is no kit of that name, the first there is (c_steps' R.kits, 2026-11-30).
H.DEFAULT_KIT = "drums"
function H.kit_name(v)
  if type(v) == "number" then return string.format("%g", v) end
  if type(v) == "string" and v ~= "" then return v end
  return H.DEFAULT_KIT
end

-- The kit an engine plays whose line names none: H.DEFAULT_KIT while it's among kits, the kits there are,
-- else the first of them.
function H.fallback_kit(kits)
  for _, k in ipairs(kits or {}) do
    if H.kit_name(k) == H.DEFAULT_KIT then return H.DEFAULT_KIT end
  end
  return kits and kits[1] ~= nil and H.kit_name(kits[1]) or H.DEFAULT_KIT
end

-- The kit a kit line plays, fallback being H.fallback_kit's: the one it names, or with no name, or no line
-- (nil), the default's.
function H.kit_played(line, fallback)
  local whole = line and (#line == H.SAMPLER_NAMED_ATOMS or #line == H.SAMPLER_MODED_ATOMS or #line == H.SAMPLER_LINE_ATOMS)
  local name = whole and H.kit_name(line[H.SAMPLER_NAMED_ATOMS]) or H.DEFAULT_KIT
  if name == H.DEFAULT_KIT then return fallback or H.DEFAULT_KIT end
  return name
end

-- Two pads of a kit swapped (Brendan, 2026-11-30: rearranged on the phone, everything follows the sound):
-- c_steps', u_song's and u_sound's lines that hold a value a pad, each a copy with pad i's and pad j's
-- values changed places. The lines are c_steps': its sampler line (R.sampler_line, R.SAMPLER_LINE atoms, R.SAMPLER_MODED from
-- before the staccato lengths, R.SAMPLER_NAMED from before the modes, or R.SAMPLER_SOUND with no name), its sequencer's
-- (R.seq_line) and a section's (R.save, and the older lengths R.restore reads), and test/gate/lua/c_steps_test.lua checks these against them.
H.PADS, H.PAD_STEPS = 16, 32
local SAMPLER_FX, SAMPLER_VERB = 9, 2
-- Where the sampler line names its kit, which ended a line before each pad had a mode (2026-12-04), and its
-- length since, each pad's mode and then its staccato length after the name; a line of the modes alone is
-- H.SAMPLER_MODED_ATOMS.
H.SAMPLER_NAMED_ATOMS = 2 * H.PADS + SAMPLER_FX * H.PADS + SAMPLER_VERB + 1 + H.PADS + 1
H.SAMPLER_MODED_ATOMS = H.SAMPLER_NAMED_ATOMS + H.PADS
H.SAMPLER_LINE_ATOMS = H.SAMPLER_MODED_ATOMS + H.PADS

-- A copy of a line with each block's pad i and pad j swapped: blocks, where each sixteen pads' values start
-- (0 for the line's first), and width, how many values a pad holds there, one but for the pattern's steps.
local function pads_swapped(line, i, j, blocks, width)
  local a = { table.unpack(line) }
  width = width or 1
  for _, at in ipairs(blocks) do
    for w = 1, width do
      local x, y = at + (i - 1) * width + w, at + (j - 1) * width + w
      if x <= #a and y <= #a then a[x], a[y] = a[y], a[x] end
    end
  end
  return a
end

-- The sampler line: each pad's volume and pitch, its nine effects, then the reverb's size, damping and type,
-- then each pad's random pitch, then the kit's name, then each pad's mode and staccato length, as far as the
-- line goes.
function H.sampler_line_moved(line, i, j)
  local blocks = {}
  for b = 0, 1 + SAMPLER_FX do blocks[#blocks + 1] = b * H.PADS end
  blocks[#blocks + 1] = (2 + SAMPLER_FX) * H.PADS + SAMPLER_VERB + 1
  blocks[#blocks + 1] = H.SAMPLER_NAMED_ATOMS
  blocks[#blocks + 1] = H.SAMPLER_MODED_ATOMS
  return pads_swapped(line, i, j, blocks)
end

-- The sequencer's values: each pad's own last step, randomness, random pitch, mute and solo.
function H.seq_line_moved(line, i, j)
  return pads_swapped(line, i, j, { 0, 16, 32, 48, 64 })
end

-- A section's drum line: each pad's steps, 32 of them (16 in a line of 256, from before the 32), then each
-- pad's own last step, randomness, and what were its volume and pitch (three blocks in a line of 563, from
-- before the pitch), the time signature and the rest; then, as long as the line goes, eight effects a pad
-- and the reverb's two, the mutes and the solos, the characters, the reverb's type, and the random pitch.
function H.drums_line_moved(line, i, j)
  local n = #line
  if n == 256 then return pads_swapped(line, i, j, { 0 }, 16) end
  local a = pads_swapped(line, i, j, { 0 }, H.PAD_STEPS)
  local cells = H.PADS * H.PAD_STEPS
  local blocks = { cells, cells + 16, cells + 32 }
  if n >= cells + 4 * H.PADS + 3 then blocks[#blocks + 1] = cells + 48 end
  local fx = cells + 4 * H.PADS + 5
  if n >= fx + 8 * H.PADS + SAMPLER_VERB then
    for f = 1, 8 do blocks[#blocks + 1] = fx + (f - 1) * H.PADS end
    local flags = fx + 8 * H.PADS + SAMPLER_VERB
    if n >= flags + 2 * H.PADS then blocks[#blocks + 1] = flags; blocks[#blocks + 1] = flags + 16 end
    local char = flags + 2 * H.PADS
    if n >= char + H.PADS then blocks[#blocks + 1] = char end
    if n >= char + H.PADS + 1 + H.PADS then blocks[#blocks + 1] = char + H.PADS + 1 end
  end
  return pads_swapped(a, i, j, blocks)
end

-- The synths and then the Pd instruments, the order c_melody numbers them in.
function H.melodic()
  local all = {}
  for _, m in ipairs(H.SYNTHS) do all[#all + 1] = m end
  for _, m in ipairs(H.PD_INSTRUMENTS) do all[#all + 1] = m end
  return all
end

return H
