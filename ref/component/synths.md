<!-- schema: component -->
# The synths

**Files:** `Cut It/c_synth.pd`, `Cut It/c_synth.lua`, `Cut It/c_synth-lua.pd_lua`, `Cut It/c_melody.pd`, `Cut It/c_melody.lua`, `Cut It/c_melody-lua.pd_lua`, `Cut It/c_mono.pd` · **Gate:** `test/gate/synths-assert.sh`, `test/gate/display-assert.sh`, `test/gate/phone-assert.sh` · **Checklist:** `test/checklists/synths.md`, `test/checklists/linecheck.md`

## What it is

**`c_synth` holds which synth the nanoKEY plays, and holds it on every page.** There are two:
`fm`, the M-VAVE FM-1, and `strings`, the Waldorf Streichfett, and `fm` at a first load (Brendan,
2026-11-04). A patch's page chooses its instrument, if that's one of these ([patches.md](patches.md)), and the
phone with two buttons, and the choice stays put through a page with none, so the nanoKEY plays the chosen synth
everywhere ([nanokey.md](../device/nanokey.md)).

**The one decision that makes it legible: a key's release goes to the synth its press went to.** A
switch while a chord is held leaves those notes on the synth that started them, and their releases
follow them there, so nothing hangs; the next key plays the new choice.

**It also holds the velocity switch** (Brendan, 2026-11-04): on, a key's velocity reaches the synth;
off, every note-on goes out at 127, on either synth, and a release stays 0. The phone's keys page
flips it; the Launchpad has no control for it.

**The choice and the switch are parts of every section of the song** ([songs.md](songs.md)). A
synth's sound is that of the patch playing it, and a saved patch holds its program ([patches.md](patches.md)). A section
held each synth's program here too from 2026-11-04 until 2026-11-28, when it went (Brendan): nothing
set it once the patches held their sounds, and restored after them, it would have overruled the
patches' own. A song saved before still holds the part, which `u_song` leaves out as it loads.

**Its rules are Lua, and its cords are Pd**, as the sequencer's are: `c_synth.lua` holds the choice
and which synth each held key went to, as plain Lua that runs on the Mac without Pd, and
`c_synth.pd` keeps the cords and the state bus, asking the Lua through one pdlua object,
`[c_synth-lua]` ([sequencer.md](sequencer.md), *The rules in Lua, the timing in Pd*).

## Facts

### The interface

| | Is | Evidence |
|---|---|---|
| Inlet | `<note> <velocity>` from `m_nanokey`, 0 a release; `instrument <choice>` from `u_patches`, the patch on show's; `synth <choice>` from `u_net` (the phone's `/cutit synth <choice>`); `velocity <on or off>` from `u_net` (the phone's `/cutit velocity <on or off>`) | unknown |
| Outlet 1 | `note <n> <v>` to `m_fm1` | unknown |
| Outlet 2 | `note <n> <v>` to `m_streich` | unknown |
| Outlet 3 | `synth <choice>` to `u_net`'s third inlet, which sends `/cutit/synth <choice>` to the phone at once and on every heartbeat ([phone.md](../device/phone.md)) | unknown |
| Outlet 4 | `velocity <on or off>` to `u_net`'s third inlet, which sends `/cutit/velocity` to the phone at once and on every heartbeat | unknown |
| `state` | `put section synth <choice>` and `put section velocity <on or off>` at load and on every change; `restore synth` and `restore velocity` as a section starts, the first at ~3.5 s | unknown |
| `err` | `fail c_synth bad-synth` for a choice it does not know, `bad-velocity` for a setting, `bad-selector` for a message, `lua-<selector>` for a throw, `no-lua` when the Lua never loaded (C-12) | unknown |

Outlet 3 carries the choice, and outlet 4 the velocity switch, at load, at the restore and on
every change, never on a change that changes nothing.

### What it does

| | | Evidence |
|---|---|---|
| A key's press | Goes to the synth chosen now, as `note <n> <v>`, remembered as that key's | unknown |
| Its release | Goes to the synth its press went to, whatever is chosen by then | unknown |
| A press of a key held on the other synth | Releases it there first, then plays it on the choice: a nanoKEY never does this, a stray note-on can | unknown |
| A release with no press on record | Goes to the synth chosen now: a note-off nothing holds is harmless, and one sent nowhere could leave a note hanging | unknown |
| `synth <choice>` | Changes the choice, says so and puts it, and takes the nanoKEY off a Pd instrument, so the line check's FM and STRINGS are heard whatever page was shown last; the same choice again, with no Pd instrument to leave, changes nothing and says nothing; a choice it does not know is `bad-synth` and changes nothing | unknown |
| `instrument <choice>` | Changes the choice and tells the phone, and isn't put: looking at a patch's page changes nothing in the song, so it isn't unsaved. From then the choice is the patch's and the section keeps its own, the one it last restored or `synth` last chose. Otherwise as `synth` | unknown |
| A value of 0 after the choice | A release, ignored; the phone sends no value | unknown |
| `velocity off` | Every note-on from then goes out at 127, on either synth; a release stays 0, so a key held through the switch still lets go (Brendan, 2026-11-04) | unknown |
| `velocity on` | A key's own velocity reaches the synth again. The same setting twice says nothing; anything else is `bad-velocity` | unknown |
| At load | `fm` and velocity `on`, sent to the phone and the store | unknown |
| The restore | The saved choice and switch come back at ~3.5 s and are put straight back, as they came: once a patch's page has said which synth plays, the section's choice doesn't overrule it and still goes back unchanged. Putting back the patch's instead changed the song at every restore, so save and revert lit at a load and stayed lit after a revert (on the rig, 2026-11-24). One that names no synth, or neither on nor off, keeps the one the section held and is repaired by the same put ([state.md](state.md), *A contributor must put back what it restores*) | verified |
| Panic | Not heard here: each synth's layer sends its own All Notes Off, CC 123, on its own channel | unknown |
| A section's programs | None: `restore programs` is not taken, and a song file's `programs` line is left out as it loads (`u_song`'s `R.RETIRED`), so a section sends neither synth a program of its own (`test/gate/lua/c_synth_test.lua`, `song-assert`) | verified |

### The generator

**A melody has shapes (Brendan, 2026-11-06).** Before its notes, a loop is planned: phrases, each with a
shape and a height for each step, and an arrival that ends each one, long, then a breath. The dice choose
notes around that plan, so a loop drifting under a low lock keeps its shape. **arrive** chooses what an arrival
lands on, up a tension on the chord it will meet, down that chord's own notes. **octave** is how often a note
jumps an octave off the line, which carries on where it was. The loop rolls ahead, a few steps at a time,
each hearing the chord it will meet first time round. Hand edits on the phone's notes tab are pinned, through
drift and roll, until cleared.

**Chords by hand.** With a chord's box held on the harmony tab, keys played on the nanoKEY are that chord, sounding
at once, pinned, and named if the mode knows it. A finger left on a box for 700 ms pins or unpins it, a pinned
chord's box outlined, and its words amber on the rhythm tab. Roll leaves pinned chords, but with a box held rolls
just that one, unpinned.

**On the Launchpad** (Brendan, 2026-11-06), a patch's own page ([display.md](display.md)). The harmony page: a chord on
the top row, held, sounds, the nanoKEY writes it and roll rolls just it; below, pressing a step with a chord held moves
it there, and a step a chord starts on holds that chord. Its commands: on, roll chords, roll rhythm, bass only and modal
or functional. The melody page: a step on the top four rows, held, takes its pitch from the four rows below, and
tapped alone turns on or off; a note there alone sounds. Its commands: on, roll and clear pins. These are the map's
`h<NN>` and `m<NN>`, from one `pad-*` row each ([map.md](map.md)).

**There are eight engines**, `[c_melody 1 melody]` to `[c_melody 8 melody-8]`, a row's worth, each a harmony line and a
melody line (Brendan, 2026-11-28: any number of any patch but hardware). Each harmony and melody patch keeps one of its
own ([patches.md](patches.md)), and `u_patches` says what each plays on: `assign <e> <h or m> <instrument or off>`, `off` silencing that line. **Only the
engine whose patch is on show hears the Launchpad, the phone and the nanoKEY and speaks to them**, told by `active
<e>`; a message `e<n>-<name>`, from `u_perform`, is for engine n, on show or not. A section holds each under its own
key, `melody`, then `melody-2` to `melody-8`. An engine with no patch costs next to nothing: its Pd voices are off by
`switch~` until they sound. The section's own word for an instrument is overruled by the patch's.

**`c_melody` rolls a loop of up to 8 chords and a loop of up to 32 notes in a key and mode, by
weighted dice, and a lock on each keeps or drifts what it rolled** (Brendan, 2026-11-05). `c_steps`'
clock drives it, each part plays on its own instrument, and the phone's tabs and the patches' pages in the
map control it. `c_melody.lua` holds the rules, and `c_melody.pd` the cords, the note timing and the
state bus, as `c_synth`'s are.

| | Is | Evidence |
|---|---|---|
| Inlet | `step <count> <ms> <place>` and `last <step>` from `c_steps`; a control or a pad from `u_map`'s `melody` destination ([map.md](map.md)); `set`, `audition`, `move` and the pads from the phone ([phone.md](../device/phone.md)); the nanoKEY's keys, which mean nothing to it yet | unknown |
| Outlets | 1 `note <n> <v>` to `m_fm1`; 2 the same to `m_streich`; 3 `melody <R.phone's atoms>` and `here <step>` to `u_net`'s third inlet; 4 the Pd voices' signal to `u_root`, summed with the input, the mic, into the right output, the Fx channel, mixer channel 2 | unknown |
| `state` | `put section melody <R.save's numbers>` at load, as it starts, and at most every 100 ms under a drag; what a roll drifts only on `sync`, so a loop drifting writes nothing to the card; `restore melody` on the step 1 a section starts ([songs.md](songs.md)) | unknown |
| Voices | Each part's own: `fm`, `strings`, or the Pd voices `sine`, `saw` and `square` | unknown |
| A chord | A stack from the mode's notes, weighed by two families of chord tension picks, how little its notes move (`smooth`), how it sits with the tonic (`home`) and how its root moves, modal or functional. On a synth all of it, on a Pd voice each note a voice of its own, four at most; bass only, its root alone, low, on any voice | unknown |
| Where a chord sounds | Its start on a grid `span` times the pattern's last step long, placed by dice or dragged on the phone; dropped on another's start, the two swap. It sounds until the next start, and before the first start the loop's last chord rings on. A new span or last step keeps each in the same place along the grid | unknown |
| A melody note | A rest or a note, weighed by how it sits with the chord and mode (`fit`), how far it is from the one before (`leap`), and what the loop did a phrase back (`echo`) | unknown |
| A lock | Each time round, a chord or step is rolled again with a chance of (1 − lock / 100)²: 100 keeps it and 0 rewrites it | unknown |
| On | A part's on button, a press; on, it starts a stopped transport, the one thing here that does | unknown |
| A step seen before | A repeat pad replaying it: what played plays again, nothing moves on and nothing rolls | unknown |
| A saved line | One without the later fields, `R.LATER`, still loads, those as they stand; any other length keeps what plays and puts that back | unknown |
| A song patch's knobs | Each line's playing knobs, `R.KNOBS` (harmony: chord-lock, smooth, tension, home, style, bass; melody: lock, fit, leap, notes, length, echo, range, arrive, octave), go to `u_sound` on `sound-behavior` as `knobs <engine> <h or m> <knob value>...` when one changes, for a song patch saved from that line. A song patch recalled sends them back on the inlet, and only the engine named takes its line's, style and bass as their own presses, saved once (`test/gate/lua/c_melody_test.lua`) | verified |

**`c_mono` is the Pd voice**, one note at a time: `note <n> <v>`, 0 a release only the note sounding
answers, and `wave <0 sine, 1 saw, 2 square>`, -1 off, through a `vcf~` that opens with the envelope.
Only the chosen wave runs, and the whole voice only while a note sounds and for 220 ms after.
`c_melody` holds five: one for the melody, four for the chords, which share a wave. Their `outlet~`s go
up through `c_melody` to `u_root`: everything Cut It sends out leaves there.

### The notes line

**A sequencer (notes) patch plays its engine's third line, a piano roll drawn on the phone (Brendan, 2026-12-04)**,
with none of the generator: the notes as written, each a step, a pitch, a length in steps and the velocity 100.

| | | Evidence |
|---|---|---|
| What it plays on | Its patch's instrument, told by `assign <engine> n <instrument or off>`; with none, nothing, its loop going on so it stays in time. On a Pd instrument a note takes the first of the engine's five voices free by its time, else the one free soonest, the engine being the notes patch's alone ([patches.md](patches.md)) (`test/gate/lua/c_melody_test.lua`) | verified |
| Its loop | `last-n`, 1 to 32 steps, 16 for a new line: its own, beside the melody's and the chords' (`test/gate/lua/c_melody_test.lua`) | verified |
| The phone's presses | `roll-add <step> <pitch> <steps>`, a note where one is taking the new length; `roll-del <step> <pitch>`; `roll-edit <step> <pitch> <to step> <to pitch> <steps>`, one where it lands going; `roll-clear 1`; `last-n <steps>`; `roll-undo 1` and `roll-redo 1`; and `roll-hear <pitch> <1 or 0>`, a note under a finger on the line's instrument. Up to 128 notes: one off the grid fails `bad-note`, one more `roll-full` (`test/gate/lua/c_melody_test.lua`) | verified |
| Undo | The last 50 edits, each kept as the notes and loop length before it. A new edit clears redo; the loop's length dragged is one edit until another edit or an undo. A section starting with other notes clears both, so an undo never brings back another section's; one starting again with the same keeps them (`test/gate/lua/c_melody_test.lua`) | verified |
| Answered at once | Each of those presses but `roll-hear` sends `/cutit/notes` at once, changed or not, out of its 250 ms pacing ([phone.md](../device/phone.md), *A note drawn on the piano roll waits for its answer*) (`test/gate/lua/c_melody_test.lua`) | verified |
| Saved | The section's, at the end of its engine's `melody` line: 1, the block's layout (a line saved on 2026-12-04 before the on switch went holds 0 or 1 there, read the same), the loop's length, how many notes, then each one's step, pitch, length and velocity. A line saved before the notes line has none, and the default length (`test/gate/lua/c_melody_test.lua`) | verified |

### Where each part lives

| | Lives in | Evidence |
|---|---|---|
| The choice, which synth each held key went to, the velocity switch, the restores | `c_synth.lua`: a state table and a function per rule, each returning what leaves as `{outlet, selector, atoms}` | verified |
| Turning messages into those calls and their answers into outlets | `c_synth-lua.pd_lua`, the class `c_synth-lua`: two inlets (keys, choices and the switch; `c_synth.pd`'s own `restore`, `restore-velocity` and `init`), seven outlets (the FM-1, the Streichfett, the choice, the key and value to save, `err`, a bang on `init`, the switch for the phone) | verified |
| The cords out, `put auto` under the key the Lua names, the restores off the `state` bus, the `no-lua` guard | `c_synth.pd` | verified |

### The choice and the switch in a section

| | | Evidence |
|---|---|---|
| Parts | `synth` and `velocity`, two parts of the section playing, kept by `u_song` ([songs.md](songs.md)) | unknown |
| Lines | `synth fm` or `synth strings`, `velocity on` or `velocity off`, written and read back by `synths-assert`, which boots with a song whose one section holds `strings` and `off` | verified |
| Written | `put section` at load and on every change; `u_song` writes the song's draft within 2 s | unknown |
| Before sections | `synth` and `velocity` were `auto` keys; `u_state`'s restore of either, at the first load after the update, is taken the same way and put as the section's | verified |

## Traps

### A release sent to the synth chosen now hangs a note

⛔ A key held while the choice switches would be released on the new synth, which never heard its
press, and the old synth's note sounds until a panic. The two synths are on different ports, so a
note-off on one is nothing on the other.

**Fix:** the Lua remembers, per held key, the synth its press went to, and sends the release there.
`synths-assert` holds a key on fm, switches from the phone and requires the release on the FM-1's
channel.

### Only a press chooses

⛔ With two patches' buttons held, the first one let go would undo the choice the second one made, if
a release chose.

**Fix:** `u_patches` takes a press alone. `synths-assert` presses row 3's, row 2's, lets row 3's go and requires
strings.

### A Lua that never loads leaves the nanoKEY playing nothing

⛔ Without pdlua, or with an error in the Lua, `[c_synth-lua]` fails to create and every key goes
nowhere, in silence.

**Fix:** `c_synth.pd`'s `[u_nolua c_synth]` sends `init` at load and says `fail c_synth no-lua`
when no bang comes back, as every Lua component's does (C-12); a throwing rule says `fail c_synth lua-<selector>`. The gates' side of it is the
sequencer's trap, *A Lua that never loads is invisible to the gate's Pd half*
([sequencer.md](sequencer.md)).

### A saved line comes back in floats

⛔ Pd's numbers are all floats, and a float prints as `7.0`, so a name or a key built from one matches
nothing, with no error: chord names were keyed on `7.0`.

**Fix:** `num` in `c_melody.lua` makes a whole float an integer as a message arrives.
`test/gate/lua/c_melody_test.lua` restores a line of floats and requires the phone's line back to
the character.

## Design

### The nanoKEY bypasses the map

A device publishes on `param` and `u_map` decides what each control means per page
([architecture.md](../architecture.md)). The nanoKEY's keys mean one thing on every page, the
chosen synth's note (Brendan, 2026-11-04), so `m_nanokey` hands them to `c_synth` by a cord. What
the choice is follows the patch on show ([patches.md](patches.md)).

### Lua, as the sequencer's rules are

The router is a choice and a table of held keys, a few lines of Lua where Pd would need an array
of 128 destinations and the boxes to read and write it; `test/gate/lua/c_synth_test.lua` drives it
without Pd. A key costs about 0.1 ms in Lua on the Organelle (the Organelle's Reference page), and
a keyboard sends a few notes a second, where the cost that kept the Launchpad's layer in Pd is a
pressure stream.

### The choice leaves by cords, and no bus carries it

The phone is the one place that shows the choice, and it gets it on a cord into a
file that already shows `c_synth`'s neighbors' state: `u_net`'s third inlet beside `c_steps`' drum
state. A bus would be a new name on C-2's allowlist for something one file publishes and one file reads.
The velocity switch has an outlet of its own, into the same inlet of `u_net`.

### The velocity switch is the router's

Every note-on already passes through `c_synth` on its way to one synth or the other, so one line of
the router covers both synths and every page; a switch in each synth's layer would be two to keep
in step. Releases are left alone: a 0 forced to 127 would be a new note. The Launchpad has no
control for it for now (Brendan, 2026-11-04).

### Two parts of a section

The choice and the switch are put whenever they change, with the section policy, so each section of
a song holds its own (`cut-it/songs-and-sections`).

### `c_`, because there can be more than one

A second keyboard, or a sequencer's track, would want its own choice and its own held keys: a
second `c_synth` with its own cords. Not `u_`: nothing about it is one per instrument.

## Open

- ⬜ **Not played on the rig**: each synth from the nanoKEY, a switch mid-chord, the patches' buttons,
  the phone's keyboard tab, its velocity switch, and the line check's FM and STRINGS.
  `test/checklists/synths.md`, `cut-it/pages-and-displays`.
