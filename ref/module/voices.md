<!-- schema: module -->
# The voices and the controls in play

**Files:** `Cut It/e_line.pd`, `Cut It/e_echo.pd`, `Cut It/c_keys.pd`, `Cut It/u_sound.pd`, `Cut It/u_sound.lua`, `Cut It/u_sound-lua.pd_lua`, `Cut It/cut-it-instruments.txt`, `Cut It/cut-it-factory.txt`, `Cut It/u_voices.pd`, `Cut It/u_voices.lua`, `Cut It/u_voices-lua.pd_lua`, `Cut It/u_perform.pd`, `Cut It/u_perform.lua`, `Cut It/u_perform-lua.pd_lua`, `Cut It/cut-it-controls.txt` · **Gate:** `test/gate/voices-assert.sh`, `test/gate/display-assert.sh` · **Checklist:** `test/checklists/launchpad.md`, `test/checklists/nanokontrol.md`

## What it is

**A row of the Launchpad is a voice, not a fixed part** (Brendan, 2026-11-06). A section has up to eight voices, one a
row, each section its own (Brendan, 2026-11-25; the song's, before). Each has a name, a behavior, what it does, and an instrument, what it does it on. **Harmony, melody and the drum page
are ways of doing something, not voices.** The button on the left is what the voice does, and the button across from it
on the right sets it up.

**`u_voices` holds the playing section's voices and the page on show, and it alone writes the `mode` bus**, a page's name as the
selector: `perform`, `drums`, `harmony`, `melody`, `keys`, `sound`, `songs` or `diag`. `u_map`, `g_grid` and `u_net`
each hear it and decide what that means to them.

**`u_perform` is what the nanoKONTROL means, section by section.** Its faders, knobs and buttons are the same on
every page: whatever this section has taken into play. It can't show anything, so the Launchpad's columns and the
phone do, and a control waits to be turned through its value after a section changes, because a fader doesn't move by
itself.

## Facts

### The page

| Press | On | Does | Evidence |
|---|---|---|---|
| A left button, CC 90 − 10 × row | A row with a voice | Its behavior's page; the lit one again, the performance page | unknown |
| | A row with none | Nothing | unknown |
| A right button, CC 99 − 10 × row | A row with a voice | `sound`, its setup; the lit one again, the performance page | unknown |
| A tab on the phone's voice screen, `voices show <r> <voice or setup>` | A row with a voice | Its behavior's page or its setup, as its buttons are, and nothing when that's on show already: a tab never closes the screen (Brendan, 2026-11-29). Nothing on a row with none, or for another kind (`test/gate/lua/u_voices_test.lua`) | verified |
| | A row with none | `sound` for that row, with no voice yet: the phone asks what it does and on what, and nothing is made or put until its `add` (Brendan, 2026-11-25). Again, the performance page (`test/gate/lua/u_voices_test.lua`) | verified |
| songs under the phone's left column, `voices aux` | Any page | Opens `songs`; again, back where it was. The Organelle's aux did too until 2026-11-28 | unknown |
| Setup, on the Launchpad | Any page | Opens `diag`; again, back where it was. Its `pad-81` is the diagnostic layer, and `pad-82` test mode | unknown |
| PLAY | A voice's left or right page, stopped | The performance page, by itself. Not from `songs` or `diag`, and not while the transport already runs | unknown |

| | | Evidence |
|---|---|---|
| Across a power cycle | `put auto page <kind> <row>`, on every change of page; restored at boot | unknown |
| A voice's page, restored | Waits for the first section's voices, which come after the auto file; the performance page if it has no such row | unknown |
| The boot, with nothing saved | The performance page | unknown |

### What a section's voices are

| | | Evidence |
|---|---|---|
| A behavior | `sequencer`, `harmony`, `melody` or `keys` (`sequencer` was `drums` until Brendan renamed it, 2026-11-29: a section saved before, or a phone's `add` or `behavior` saying `drums`, is read as `sequencer`, `test/gate/lua/u_voices_test.lua`) | verified |
| An instrument | `kit`, on the sequencer; `fm`, `strings`, `sine`, `saw` or `square`, on the others | unknown |
| How many | Four sequencers, one a drum engine and its kit (Brendan, 2026-11-29: "4, sounds up to 6 s"): a fifth warns `too-many-sequencer` and changes nothing. Harmony, melody and keys as many as there are rows (Brendan, 2026-11-28: any number of any voice but hardware), each harmony and melody voice on an engine of its own. `fm` and `strings` are hardware, one voice's: the phone asks before a second voice takes one (`test/gate/lua/u_voices_test.lua`) | verified |
| A name | Lowercase, one symbol, spaces as `_`, at most 16 characters | unknown |
| Where it's saved | `put section voices <40 atoms>`, name, behavior, instrument, engine and color a row, `- - - 0 0` for one with none, in the section playing ([songs.md](songs.md)). It shows as unsaved, as any change to a song does. A section saved with four a row, before a voice kept its color (2026-11-29), is read with each voice given one as a new voice is; one saved with three, before a voice kept its engine (2026-11-28), with its engines given by row order too (`test/gate/lua/u_voices_test.lua`) | verified |
| A section with no line | Is given the seed's when it starts: row 1 `drums`, sequencer, on `kit`; row 2 `chords`, harmony, on `strings`; row 3 `melody`, on `fm`. `put seed-section voices`, which is no change to the song. That is the first song of a card with none, and a song saved before sections held voices | unknown |
| A section with no voices | A line of eight `- - - 0 0`: a new song's section, or one whose last voice was removed. It has none, and is given nothing (Brendan, 2026-11-25) (`test/gate/lua/u_voices_test.lua`) | verified |
| A voice added | The phone's `add <r> <behavior> <instrument>`, on a row with none: named for its instrument, `saw`, then `saw_2` where that's taken, and its setup shown. A name given so goes with the voice to a new instrument, `square`; one typed stays. The phone's left column shows a voice's behavior, the right its name (Brendan, 2026-11-29). A behavior with no room left warns `too-many-<behavior>`; a word that is no behavior fails `bad-behavior`, an instrument it doesn't play `bad-instrument`; none of them makes anything (`test/gate/lua/u_voices_test.lua`) | verified |
| A behavior chosen | The phone's behavior tab lists only the behaviors that play on the voice's instrument and have room for another voice, and its own: a kit voice's is the sequencer alone (Brendan, 2026-11-29). `behavior <r> <behavior>` from anywhere else to one that doesn't play on it moves the voice to the first instrument it plays that no other voice has | unknown |
| A behavior gone back to | A harmony or melody voice keeps the engine it left each one on, and going back takes it when no other voice has it, its line as it left it (Brendan, 2026-11-29: a voice's settings "should remain intact"); one another voice left is passed over by a new voice while a free one is left. Kept while the voice is, and into a section that starts with it, by its name, but not saved: the Organelle started again forgets it. A sequencer voice's pattern is cleared as it leaves (below), so there's nothing to go back to (`test/gate/lua/u_voices_test.lua`) | verified |
| A new section | Copies them, as it copies every part | unknown |
| A voice moved | The phone's `move <from> <to>`, a voice held and dragged on the rails (Brendan, 2026-11-28: "just as with songs and sections"): the rows between close up, as a section's do in its list. What is the row's goes with it: its sound and its engine, so it plays on as it did, its color, what it has in play, the page if it's on show, and whether its knobs reset, in the section playing. `move` on `voices-sound` and `voices-rows`, `put rows <from> <to>` to `u_song`, then the voices saved (`test/gate/voices-assert.sh`, `test/gate/lua/u_voices_test.lua`) | verified |
| A section starting | `restore voices`, first of its parts, on step 1 while the transport runs. The same voices as the last section's say nothing. Others assign the engines and tell the rows, and the page is said again only when what it hangs on changed, its voice's behavior, instrument or engine; a page whose row is gone gives way to the performance page (`test/gate/lua/u_voices_test.lua`) | verified |
| A voice's color | One of eight, its own, kept through a move and a new behavior, instrument or name (Brendan, 2026-11-29: they "should keep their assigned colors"), on the Launchpad and the phone. A new voice takes its row's, or where another voice has that one, the first no voice has. A row with none shows the color a voice made there would take. Two voices saved with one color: the later takes another the same way (`test/gate/lua/u_voices_test.lua`, `test/gate/lua/g_grid_test.lua`) | verified |
| A voice removed | The performance page, if it was on show | unknown |
| A sequencer voice removed, or given another behavior | Takes its engine's drum pattern in the section with it (Brendan, 2026-11-26), so a sequencer voice added back starts from an empty one: `clear <engine>` on `voices-drums`, and that `c_steps` sets every hit and each track's own last step, randomness, mute and solo back to a blank section's and puts that, a change to the section like any other, which revert brings back. The time signature, swing, drunkenness and global last step stay, the section's clock and not the kit's, and so does the kit's sound, the song's. A sequencer voice added, or given that behavior, clears the engine it takes the same way, so it starts from an empty pattern whatever the section held there (`test/gate/lua/u_voices_test.lua`, `test/gate/lua/c_steps_test.lua`) | verified |
| A section with no sequencer voice | Plays no drums, as harmony and melody play nothing with no voice of theirs (Brendan, 2026-11-26): `voiced <engine> <row>` on `voices-drums` whenever which row an engine's voice is on changes, 0 for none, and that `c_steps` plays no hit while it is 0, its playhead and loops going on. It goes by the rows, not the pattern, so a section saved with a pattern and no sequencer voice is quiet too. A section starting while the transport runs says it on its step 1, with its voices, and `c_steps` hears it before it decides that step, so the downbeat plays by the new section's rows (`test/gate/lua/c_steps_test.lua`) | verified |
| A voice's engine | Each harmony and melody voice keeps one of the eight, and each sequencer voice one of the four drum engines, saved with it: a new one, or one given a line to play or a pattern, takes the first its behavior has free (Brendan, 2026-11-28; the sequencer's 2026-11-29). A sequencer voice saved before it kept one, engine 0, takes the first free. `active <engine>` on `voices-drums` names the drum engine whose voice's page is on show, which draws the drum page and tells the phone its state ([sequencer.md](sequencer.md), *Four engines, the first the clock*). The melody line follows its own engine's chords, so a harmony voice and a melody voice on one engine go together. `assign <engine> <h or m> <instrument or off>` tells each `c_melody` what it plays on; `active <engine>` which one the page's voice is in, 0 for neither, so the Launchpad, the phone and the nanoKEY reach only that one ([synths.md](synths.md)) | unknown |
| The nanoKEY | `instrument <fm or strings>` to `c_synth`, on a page whose voice is on hardware. The performance page, and a voice on a Pd instrument, leave it on the last ([synths.md](synths.md)) | unknown |

### The interface of `u_voices`

| | Is | Evidence |
|---|---|---|
| Inlet 1 | From `u_map`'s seventh outlet: `left-<r>`, `right-<r>`, `setup`, each `<value>`; a release does nothing ([map.md](map.md)) | unknown |
| Inlet 2 | The phone's `voices`, through `u_net`: `left <r>`, `right <r>`, `aux`, `setup`, `show <r> <voice or setup>`, `add <r> <behavior> <instrument>`, `name <r> <words>`, `behavior <r> <m>`, `instrument <r> <m>`, `remove <r>`, `move <from> <to>` | unknown |
| Outlet 1 | To `g_grid`, `voices <row> <kind> <8 behaviors> <8 colors>`, when it changes | unknown |
| Outlet 2 | To the `c_melody`s, `assign` and `active` | unknown |
| Outlet 3 | To `c_synth`, `instrument <instrument>` | unknown |
| Outlet 4 | To `u_net`, `voices <page> <kind> <row> <32 atoms>`, each row's name, behavior and instrument, then its 8 colors, sent as `/cutit/voices`, when it changes and on every heartbeat | unknown |
| Buses | Writes `mode`, `put section voices`, `put seed-section voices`, `put rows`, `put auto page` on `state`, `err`, `voices-rows` to `u_perform` and `voices-sound` to `u_sound`, the row on show, each row's engine and a voice moved, and `voices-drums` to the four `c_steps`, `voiced`, `clear` and `active`, each naming its engine. Hears `start`, `stop`, `panic` and `restore voices` and `restore page` on `state` | unknown |

### Taking a control into play

**REC arms, then the control is heard, then a physical control binds it**, and it lasts for this section
(Brendan, 2026-11-06).

| Step | | Evidence |
|---|---|---|
| Arm | `xport-6`, REC, or the phone's `perform arm`. Again, not armed | unknown |
| Heard | A control moved that `cut-it-controls.txt` names, through the map or the phone's `perform ctl <row> <dest> <arg> <value>`. Others aren't taken | unknown |
| Bound | The next physical control, one of the eight groups' `slider-<n>`, `knob-<n>`, `btn-a-<n>` and `btn-b-<n>`, takes it, where it is, live, and sends nothing. It replaces what was there | unknown |
| Removed | A name tapped on the phone, `perform remove <name>` | unknown |

**`Cut It/cut-it-controls.txt` is every control a voice's page or the master has an address for**: `<dest> <arg>
<kind> <label>` a line, the label what the phone shows. `u_map_test.lua` holds every address to one its destination
takes.

| A control's kind | A fader or knob | A button | A tap on its column | Evidence |
|---|---|---|---|---|
| `value` | Its value, 0 to 1 | Its top and back | That height, row / 8 | unknown |
| `toggle` | Flips as it passes a half | Flips | Flips | unknown |
| `hit` | Fires as it passes a half going up | Fires | Fires | unknown |

| | | Evidence |
|---|---|---|
| Where a move goes | `<dest> <arg> <value> <value> 1` on `map-route`, into `u_map`'s destination route, as a mapped control's: the same handlers, the same row on the screen | unknown |
| A generator's control | Its arg gets `e<n>-` in front, the engine of the row it was taken from, so it reaches that engine whichever voice is on show | unknown |
| A kit's control | The same, its sequencer voice's `c_steps`, so two sequencer voices' `drive-3` are two controls, each moving its own kit, and a move on one voice's page is heard by that voice's alone. The section's time, `last`, `kit-swing` and `kit-drunk`, goes as it is, for the first `c_steps`, and follows a move on any voice's page (`test/gate/lua/u_perform_test.lua`) | verified |
| Pickup | A control waits at its value after a section starts, a tap on its column, or a move of its address another way: until turned to within 0.012 of it, or through it. Waiting, it moves nothing | unknown |
| A lane on the Launchpad | Its fader, or its knob; with both, whichever moved last, and the fader until one has | unknown |

### The section's list

| | | Evidence |
|---|---|---|
| Where it's saved | `put section perform <name> <dest> <arg> <row> <value>…`, five atoms a control, in the section playing, at most every 300 ms ([songs.md](songs.md)) | unknown |
| A new section | Copies it, as it copies every part | unknown |
| A section starting | `restore perform <atoms>`: the list, each waiting. A section with none says so, an empty restore, or the last one's would stay | unknown |
| What the surfaces hear | `cols` and `btns` to `g_grid`, `perform <113 atoms>` to `u_net`, sent as `/cutit/perform`, each when it changes, at most every 40 ms | unknown |

### Instruments and patches

**`u_sound` is what each voice sounds like** (Brendan, 2026-11-06). `cut-it-instruments.txt` lists each instrument's
parameters and how each is said: a control change, a program change, a Pd voice's own or a DX7 voice of the library
(below). A **patch** is one behavior's on one instrument (Brendan, 2026-11-29): the instrument's sound and the behavior's
playing knobs, never what the behavior wrote (its chords, notes or pattern), nor the song's swing, drunk or time. A keys
patch is the sound alone; a sequencer's is its kit and the kit's sound. `cut-it-factory.txt` holds factory patches, good
starting points outside any song, each a sound alone; a song copies one, as the behavior of the voice that chose it with
its knobs as they stand, and depends on nothing after that. A song holds its patches (`put song patches`), and each
section each voice's sound as it stands (`put section sounds`).

| | | Evidence |
|---|---|---|
| A parameter moved | `<row>:<param> <value>`, 0 to 1, by way of the map's route: from the phone (`perform ctl <row> instrument <param> <value>`), the Launchpad's sound page or a control in play | unknown |
| An instrument taken up | A hardware synth is told nothing, so it keeps its own sound, and is told only what's then set; a Pd voice takes its defaults at once | unknown |
| An instrument gone back to | A voice keeps the sound it had on each instrument it leaves, its patch and values, and going back to one takes it as it was, said whole, and the section's sound for the voice is that now, as after a tweak (Brendan, 2026-11-29: "if I switch from fm to sine, then back to fm again, my previous fm settings should remain intact"). Kept while the voice is, not saved: the voice removed, or the Organelle started again, forgets them (`test/gate/lua/u_sound_test.lua`) | verified |
| A control change's range | 0 to 127, or to the row's sixth word, its top, where a device's stops short (the FM-1's effects: 100, 107, 10 or 2). A seventh is a switch: that controller said first, 1 while the value is above 0 and 0 at 0, so one control brings an effect in and takes it out (`test/gate/lua/u_sound_test.lua`) | verified |
| A program moved | Said, then every control change that's been set, again behind it: the voice a program brings has settings of its own (`test/gate/lua/u_sound_test.lua`) | verified |
| `sound patch <name>` | The song's patch, recalled: the sound, and on a harmony or melody voice its knobs, `knobs <engine> <h or m> <knob value>...` to every `c_melody`, which the engine named takes; on a sequencer voice its kit, `kit-save take <its kit line>`. A patch of another instrument or behavior is refused (`test/gate/lua/u_sound_test.lua`) | verified |
| The patches a voice lists | Its own pair's, on the phone and the Launchpad: a patch of its instrument saved by its behavior, or one saved before patches had a behavior, which any voice on that instrument takes (`test/gate/lua/u_sound_test.lua`) | verified |
| What a save takes besides the sound | What the voice's behavior says as it plays, on `sound-behavior`: each `c_melody` line's knobs, `R.KNOBS`, whenever one changes, and the `c_steps` on show's kit line whenever its sound or kit changes. A save with none yet keeps what the patch held | verified |
| `sound copy <name>` | A factory patch copied into the song, under a name of its own, and recalled | unknown |
| `sound save` | What the voice sounds like now is what its patch holds; with no patch yet, a new one | unknown |
| `sound saveas` | The same, always a new one | unknown |
| A voice's sound, in a section | `put section sounds`, each row's patch, instrument and values as they stand, 300 ms after a change, a recall or a save, in the section playing: a tweak stays with the section it was made in. `restore sounds`, second of a section's parts and on step 1 while the transport runs, is what its voices snap back to; a row new on its instrument takes it at once, said whole (`test/gate/lua/u_sound_test.lua`) | verified |
| A section starting, a row's `tweaks` 0 | Reset: that voice's sound to what the section holds for it, only what differs said out. A value the section doesn't hold goes back to a Pd instrument's default, and stays as it sounds on a hardware synth, which is told nothing | verified |
| A section starting, a row's `tweaks` 1 | Kept: as it stands. Each row has its own in each section (Brendan, 2026-11-28: "per voice, per section"), `tweaks <the kit's> <row 1> … <row 8>` from `u_song`, for `c_steps`, each of which keeps its kit's sound by its own voice's row ([songs.md](songs.md)) | unknown |
| The kit | `c_steps` holds which kit it plays, a folder of samples chosen on the phone's voice screen, its instrument tab ([sequencer.md](sequencer.md), *Kits*), and its sound, each track's volume, pitch, effects and random pitch and the reverb, and puts it as `put song kit`; a section's `drums` line holds its pattern and a mute or solo. A song with no kit takes its first section's sound, which is no change to it | unknown |
| A voice's save on the kit | What its kit resets to is what it sounds like now, and its patch holds it. Every `c_steps` hears `kit-save save` and `kit-save take`, and only the one whose voice's page is on show takes either, so the other kits keep theirs (`test/gate/lua/c_steps_test.lua`) | verified |
| A Pd voice's effects | `e_line`, one a generator line and one for keys: `drive`, `drive-type`, `echo`, `echo-time`, `echo-fb`, `reverb` and `room`, each off until asked for, at its CPU cost then | unknown |
| A keys voice on a Pd instrument | `c_keys`, four notes at once, from `c_synth` | unknown |
| The fm synth's test | Pads 83 and 84 on the diagnostics page, or the phone's: a DX7 voice built here, sent as the library's are, into the voice kept for them (below) | verified |

### The DX7 library

**The `fm` instrument plays any of 1,024 DX7 voices** (Brendan, 2026-11-24): Yamaha's factory ROMs 1A to 4B and its
VRC-101 to 112 cartridges, 32 banks of 32. `cut-it-dx7.txt` lists the bank files in order and `u_sound`'s face reads each
from the patch's `dx7` folder at load; the files are Yamaha's and outside git, as the drum samples are. Two of the
instrument's parameters choose one, `dx7-bank` and `dx7-voice`.

| | | Evidence |
|---|---|---|
| A bank file | 32 voices as a DX7 saves them, 4104 bytes. One that isn't is turned away and named in Pd's log (`test/gate/lua/u_sound_test.lua`) | verified |
| A bank's number | Its place in `cut-it-dx7.txt`, and a song keeps a voice by it, so a new bank goes at the end | verified |
| A voice chosen | Unpacked to a one-voice dump and sent whole, a byte at a time, into the FM-1's voice 128, which Cut It keeps for it, its program change ahead of it as bytes ([fm1.md](../device/fm1.md), *`byte` is a whole voice, into the one voice kept for it*). Every control change that's been set is said again behind it, as for a program | verified |
| The same voice again | Sends nothing: each one sent is written into the FM-1's memory | verified |
| A bank that isn't there | `warn u_sound no-dx7-bank-<n>`, and nothing is sent | verified |
| A program or a DX7 voice | Whichever was chosen last: choosing one lets go of the other, in the voice's sound and so in its patch | verified |
| A recall, a song loading, a section snapping back | The voice first, a program or a DX7 voice, then what's set | verified |
| A section starting on the voice the FM-1 holds | Sends no dump: the voice last sent is kept by instrument, not by row, and forgotten when a program is chosen | verified |
| What a song keeps | The middle of the bank's, the voice's or the program's step, so the three decimals it writes bring the same one back | verified |

**The Launchpad's sound page:** the instrument's first eight parameters as columns on rows 3 to 8, tapped to set; row 2 its
song patches, tapped to recall; row 1 eight notes to hear it with. A row with no voice yet has none of it.

## Traps

### Pd hands a number over as a float

⛔ An address's arg comes through Pd as a float, and in Lua 5.4 `tostring(0.0)` is `0.0`, not the table's `0`. Tempo and
rush, which the table writes with an arg of `0`, could never be taken into play, and nothing said why.

**Fix:** `u_perform.lua`'s `key_of` writes a number with `%g`. `u_perform_test.lua` and the gate's own run take tempo
into play.

### A start isn't always PLAY

⛔ `pad-38` restarts the transport on the `start` bus while it runs. If that were PLAY, the page would turn to the
performance page under the finger, and the pad's release would land on another page's row, leaving its lamp lit.

**Fix:** `u_voices` hears `stop` and `panic` too, and takes a start only from stopped.

### Seeding a section must not be a change to the song

⛔ A section that holds no voices line is given the seed's when it starts, at load and after every revert. As an ordinary
`put section` it would make the song unsaved at load, and no revert could ever save it.

**Fix:** `put seed-section`, which goes into what's saved of the section as well.

### Looking at a voice's page must not be a change to the song

⛔ A voice's page chooses what the nanoKEY plays. Through `c_synth`'s `synth`, which the phone's buttons use, it would
be put in the section, and making the song unsaved would be all it took to look around.

**Fix:** `instrument`, which sets the choice and tells the phone, and isn't put.

## Design

### Lua, as the map's rules are

`u_voices.lua` and `u_perform.lua` are plain Lua, with the state a table and every rule a function of it, answering
what leaves as `{outlet, selector, atoms}`; their faces are `u_voices-lua.pd_lua` and `u_perform-lua.pd_lua`, and
`test/gate/lua/u_voices_test.lua` and `u_perform_test.lua` run them without Pd. The voices gate runs both before its
Pd half, which holds the cords.

### Pages have names

A page is what a voice does there, so a row's page follows its behavior, and a row's behavior can change. The table's
rows, `g_grid`'s painters and the phone's tabs all key on the name: a voice on the fifth row and one on the second are
the same page, each in its own color.

A page is named for its behavior, except the sequencer's, which is the `drums` page: the behavior was renamed
(2026-11-29) and the page kept its name, which only the map, `g_grid`, `c_steps`' bus and the phone's code read.

### A fader sweep reaches the song store at most every 300 ms

A sweep is a message every few milliseconds. The list changes with each, and writing the song store each time would
be work a beat can't spare, so it's put on a clock of its own, as `c_melody`'s saves are.

## Open

- ⬜ **Not played on the rig**: voices, the pages, taking a control into play, a section's list.
  `test/checklists/launchpad.md`, `test/checklists/nanokontrol.md`, `cut-it/cut-it-app`.


