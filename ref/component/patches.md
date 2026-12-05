<!-- schema: component -->
# The patches and the controls in play

**Files:** `Cut It/e_line.pd`, `Cut It/e_echo.pd`, `Cut It/c_keys.pd`, `Cut It/u_sound.pd`, `Cut It/u_sound.lua`, `Cut It/u_sound-lua.pd_lua`, `Cut It/cut-it-instruments.txt`, `Cut It/cut-it-factory.txt`, `Cut It/u_patches.pd`, `Cut It/u_patches.lua`, `Cut It/u_patches-lua.pd_lua`, `Cut It/u_perform.pd`, `Cut It/u_perform.lua`, `Cut It/u_perform-lua.pd_lua`, `Cut It/cut-it-controls.txt` · **Gate:** `test/gate/patches-assert.sh`, `test/gate/display-assert.sh` · **Checklist:** `test/checklists/launchpad.md`, `test/checklists/nanokontrol.md`

## What it is

**A row of the Launchpad is a patch, not a fixed part** (Brendan, 2026-11-06; called a voice until 2026-11-29). A section
has up to eight patches, one a row, each section its own (Brendan, 2026-11-25; the song's, before). Each has a name, a
behavior, what it does, and an instrument, what it does it on. **Harmony, melody and the drum page are ways of doing
something, not patches.** The button on the left is what the patch does, and the button across from it on the right sets
it up.

**`u_patches` holds the playing section's patches and the page on show, and it alone writes the `mode` bus**, a page's name as the
selector: `perform`, `drums`, `harmony`, `melody`, `notes`, `keys`, `sound`, `songs` or `diag`. `u_map`, `g_grid` and `u_net`
each hear it and decide what that means to them.

**`u_perform` is what the nanoKONTROL means, section by section.** Its faders, knobs and buttons are the same on
every page: whatever this section has taken into play. It can't show anything, so the Launchpad's columns and the
phone do, and a control waits to be turned through its value after a section changes, because a fader doesn't move by
itself.

## Facts

### The page

| Press | On | Does | Evidence |
|---|---|---|---|
| A left button, CC 90 − 10 × row | A row with a patch | Its behavior's page; the lit one again, the performance page | unknown |
| | A row with none | Nothing | unknown |
| A right button, CC 99 − 10 × row | A row with a patch | `sound`, its setup; the lit one again, the performance page | unknown |
| A tab on the phone's patch screen, `patches show <r> <behavior or setup>` | A row with a patch | Its behavior's page or its setup, as its buttons are, and nothing when that's on show already: a tab never closes the screen (Brendan, 2026-11-29). Nothing on a row with none, or for another kind (`test/gate/lua/u_patches_test.lua`) | verified |
| | A row with none | `sound` for that row, with no patch yet: the phone asks what it does and on what, and nothing is made or put until its `add` (Brendan, 2026-11-25). Again, the performance page (`test/gate/lua/u_patches_test.lua`) | verified |
| songs under the phone's left column, `patches aux` | Any page | Opens `songs`; again, back where it was. The Organelle's aux did too until 2026-11-28 | unknown |
| Setup, on the Launchpad | Any page | Opens `diag`; again, back where it was. Its `pad-81` is the diagnostic layer, and `pad-82` test mode | unknown |
| PLAY | A patch's left or right page, stopped | The performance page, by itself. Not from `songs` or `diag`, and not while the transport already runs | unknown |

| | | Evidence |
|---|---|---|
| Across a power cycle | `put auto page <kind> <row>`, on every change of page; restored at boot. A behavior's page is the kind `behavior` (`voice` until 2026-11-29, read as `behavior`) | unknown |
| A patch's page, restored | Waits for the first section's patches, which come after the auto file; the performance page if it has no such row | unknown |
| The boot, with nothing saved | The performance page | unknown |

### What a section's patches are

| | | Evidence |
|---|---|---|
| A behavior | `sequencer`, `notes`, `harmony`, `melody` or `keys`, which the phone and the Launchpad's legend show as sequencer (samples), sequencer (notes), harmony, melody and keys (Brendan, 2026-12-04; `R.SHOWN`, which `phone/lists.py` copies). `notes` plays a piano roll and nothing of the generator ([synths.md](synths.md), *The notes line*) (`sequencer` was `drums` until Brendan renamed it, 2026-11-29: a section saved before, or a phone's `add` or `behavior` saying `drums`, is read as `sequencer`, `test/gate/lua/u_patches_test.lua`) | verified |
| An instrument | `sampler`, on the sequencer (`kit` until 2026-12-05, which is read as it); `fm`, `strings`, `sine`, `saw` or `square`, on the others | unknown |
| How many | Each module's instances: four sequencers, one a drum engine, each with its sampler (Brendan, 2026-11-29: "4, sounds up to 6 s"): a fifth warns `too-many-sequencer` and changes nothing. Harmony, melody, notes and keys as many as there are rows (Brendan, 2026-11-28: any number of any patch but hardware), each harmony, melody and notes patch on an engine of its own. `fm` and `strings` are hardware, one patch's: the phone asks before a second patch takes one (`test/gate/lua/u_patches_test.lua`) | verified |
| A name | A patch's or a preset's: lowercase, one symbol, each run of spaces one `_`, whether the words come as atoms or the phone sends one symbol with spaces in it, at most 16 characters (`lua-rules.lua`'s `H.name`, which `u_sound` uses too); the phone shows each `_` as a space | unknown |
| Where it's saved | `put section patches <40 atoms>`, name, behavior, instrument, engine and color a row, `- - - 0 0` for one with none, in the section playing ([songs.md](songs.md)). It shows as unsaved, as any change to a song does. A section saved before 2026-11-29 holds the part as `voices`, read as `patches`. One saved with four a row, before a patch kept its color (2026-11-29), is read with each patch given one as a new patch is; one saved with three, before a patch kept its engine (2026-11-28), with its engines given by row order too (`test/gate/lua/u_patches_test.lua`) | verified |
| A section with no line | Is given the seed's when it starts: row 1 `drums`, sequencer, on `sampler`; row 2 `chords`, harmony, on `strings`; row 3 `melody`, on `fm`. `put seed-section patches`, which is no change to the song. That is the first song of a card with none, and a song saved before sections held patches | unknown |
| A section with no patches | A line of eight `- - - 0 0`: a new song's section, or one whose last patch was removed. It has none, and is given nothing (Brendan, 2026-11-25) (`test/gate/lua/u_patches_test.lua`) | verified |
| A patch added | The phone's `add <r> <behavior> <instrument>`, on a row with none: named for its instrument, `saw`, then `saw_2` where that's taken, and its setup shown. A name given so goes with the patch to a new instrument, `square`; one typed stays. Both of the phone's columns show a patch's name (Brendan, 2026-11-29). A behavior with no room left warns `too-many-<behavior>`; a word that is no behavior fails `bad-behavior`, an instrument it doesn't play `bad-instrument`; none of them makes anything (`test/gate/lua/u_patches_test.lua`) | verified |
| A behavior chosen | The phone's behavior tab lists only the behaviors that play on the patch's instrument and have room for another patch, and its own: the sampler's is the sequencer alone (Brendan, 2026-11-29). `behavior <r> <behavior>` from anywhere else to one that doesn't play on it moves the patch to the first instrument it plays that no other patch has | unknown |
| A behavior gone back to | A harmony or melody patch keeps the engine it left each one on, and going back takes it when no other patch has it, its line as it left it (Brendan, 2026-11-29: a patch's settings "should remain intact"); one another patch left is passed over by a new patch while a free one is left. Kept while the patch is, and into a section that starts with it, by its name, but not saved: the Organelle started again forgets it. A sequencer patch's pattern is cleared as it leaves (below), so there's nothing to go back to (`test/gate/lua/u_patches_test.lua`) | verified |
| A new section | Copies them, as it copies every part | unknown |
| A patch moved | The phone's `move <from> <to>`, a patch held and dragged on the rails (Brendan, 2026-11-28: "just as with songs and sections"): the rows between close up, as a section's do in its list. What is the row's goes with it: its sound and its engine, so it plays on as it did, its color, what it has in play, the page if it's on show, and whether its knobs reset, in the section playing. `move` on `patches-sound` and `patches-rows`, `put rows <from> <to>` to `u_song`, then the patches saved (`test/gate/patches-assert.sh`, `test/gate/lua/u_patches_test.lua`) | verified |
| A section starting | `restore patches`, first of its parts, on step 1 while the transport runs. The same patches as the last section's say nothing. Others assign the engines and tell the rows, and the page is said again only when what it hangs on changed, its patch's behavior, instrument or engine; a page whose row is gone gives way to the performance page (`test/gate/lua/u_patches_test.lua`) | verified |
| A patch's color | One of eight, its own, kept through a move and a new behavior, instrument or name (Brendan, 2026-11-29: they "should keep their assigned colors"), on the Launchpad and the phone. A new patch takes its row's, or where another patch has that one, the first no patch has. A row with none shows the color a patch made there would take. Two patches saved with one color: the later takes another the same way (`test/gate/lua/u_patches_test.lua`, `test/gate/lua/g_grid_test.lua`) | verified |
| A patch removed | The performance page, if it was on show | unknown |
| A sequencer patch removed, or given another behavior | Takes its engine's drum pattern in the section with it (Brendan, 2026-11-26), so a sequencer patch added back starts from an empty one: `clear <engine>` on `patches-drums`, and that `c_steps` sets every hit and each track's own last step, randomness, mute and solo back to a blank section's and puts that, a change to the section like any other, which revert brings back. The time signature, swing, drunkenness and global last step stay, the section's clock and not the engine's, and so does the sampler's sound, the song's. A sequencer patch added, or given that behavior, clears the engine it takes the same way, so it starts from an empty pattern whatever the section held there (`test/gate/lua/u_patches_test.lua`, `test/gate/lua/c_steps_test.lua`) | verified |
| A section with no sequencer patch | Plays no drums, as harmony and melody play nothing with no patch of theirs (Brendan, 2026-11-26): `seq-row <engine> <row>` on `patches-drums` whenever which row an engine's patch is on changes, 0 for none, and that `c_steps` plays no hit while it is 0, its playhead and loops going on. It goes by the rows, not the pattern, so a section saved with a pattern and no sequencer patch is quiet too. A section starting while the transport runs says it on its step 1, with its patches, and `c_steps` hears it before it decides that step, so the downbeat plays by the new section's rows (`test/gate/lua/c_steps_test.lua`) | verified |
| A patch's engine | Each harmony and melody patch keeps one of the eight, and each sequencer patch one of the four drum engines, saved with it: a new one, or one given a line to play or a pattern, takes the first its behavior has free (Brendan, 2026-11-28; the sequencer's 2026-11-29). A sequencer patch saved before it kept one, engine 0, takes the first free. `active <engine>` on `patches-drums` names the drum engine whose patch's page is on show, which draws the drum page and tells the phone its state ([sequencer.md](sequencer.md), *Four engines, the first the clock*). The melody line follows its own engine's chords, so a harmony patch and a melody patch on one engine go together. A notes patch's engine is its alone (Brendan, 2026-12-04), its line playing on all five of the engine's Pd voices: no harmony or melody patch goes on it, nor it on theirs, and a section saved with one sharing gives the later row the first free (`test/gate/lua/u_patches_test.lua`). `assign <engine> <h, m or n> <instrument or off>` tells each `c_melody` what each of its three lines plays on, only where that isn't what the line was last told: all 24 lines each time were 192 calls on a section's step 1 (Brendan, 2026-12-04: a glitch there); `active <engine>` which one the page's patch is in, 0 for neither, so the Launchpad, the phone and the nanoKEY reach only that one ([synths.md](synths.md)) | unknown |
| The nanoKEY | `instrument <fm or strings>` to `c_synth`, on a page whose patch is on hardware. The performance page, and a patch on a Pd instrument, leave it on the last ([synths.md](synths.md)) | unknown |

### The interface of `u_patches`

| | Is | Evidence |
|---|---|---|
| Inlet 1 | From `u_map`'s seventh outlet: `left-<r>`, `right-<r>`, `setup`, each `<value>`; a release does nothing ([map.md](map.md)) | unknown |
| Inlet 2 | The phone's `patches`, through `u_net`: `left <r>`, `right <r>`, `aux`, `setup`, `show <r> <behavior or setup>`, `add <r> <behavior> <instrument>`, `name <r> <words>`, `behavior <r> <m>`, `instrument <r> <m>`, `remove <r>`, `move <from> <to>` | unknown |
| Outlet 1 | To `g_grid`, `patches <row> <kind> <8 behaviors> <8 colors>`, when it changes | unknown |
| Outlet 2 | To the `c_melody`s, `assign` and `active` | unknown |
| Outlet 3 | To `c_synth`, `instrument <instrument>` | unknown |
| Outlet 4 | To `u_net`, `patches <page> <kind> <row> <32 atoms>`, each row's name, behavior and instrument, then its 8 colors, sent as `/cutit/patches`, when it changes and on every heartbeat | unknown |
| Buses | Writes `mode`, `put section patches`, `put seed-section patches`, `put rows`, `put auto page` on `state`, `err`, `patches-rows` to `u_perform` and `patches-sound` to `u_sound`, the row on show, each row's engine and a patch moved, and `patches-drums` to the four `c_steps`, `seq-row`, `clear` and `active`, each naming its engine. Hears `start`, `stop`, `panic` and `restore patches` and `restore page` on `state` | unknown |

### Taking a control into play

**REC arms, then the control is heard, then a physical control binds it**, and it lasts for this section
(Brendan, 2026-11-06).

| Step | | Evidence |
|---|---|---|
| Arm | `xport-6`, REC, or the phone's `perform arm`. Again, not armed | unknown |
| Heard | A control moved that `cut-it-controls.txt` names, through the map or the phone's `perform ctl <row> <dest> <arg> <value>`. Others aren't taken | unknown |
| Bound | The next physical control, one of the eight groups' `slider-<n>`, `knob-<n>`, `btn-a-<n>` and `btn-b-<n>`, takes it, where it is, live, and sends nothing. It replaces what was there | unknown |
| Removed | A name tapped on the phone, `perform remove <name>` | unknown |

**`Cut It/cut-it-controls.txt` is every control a patch's page or the master has an address for**: `<dest> <arg>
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
| A generator's control | Its arg gets `e<n>-` in front, the engine of the row it was taken from, so it reaches that engine whichever patch is on show | unknown |
| A sampler's control | The same, its sequencer patch's `c_steps`, so two sequencer patches' `drive-3` are two controls, each moving its own sampler, and a move on one patch's page is heard by that patch's alone. The section's time, `last`, `swing-value` and `drunk-value`, goes as it is, for the first `c_steps`, and follows a move on any patch's page (`test/gate/lua/u_perform_test.lua`) | verified |
| Pickup | A control waits at its value after a section starts, a tap on its column, or a move of its address another way: until turned to within 0.012 of it, or through it. Waiting, it moves nothing | unknown |
| A lane on the Launchpad | Its fader, or its knob; with both, whichever moved last, and the fader until one has | unknown |

### The section's list

| | | Evidence |
|---|---|---|
| Where it's saved | `put section perform <name> <dest> <arg> <row> <value>…`, five atoms a control, in the section playing, at most every 300 ms, and at once at `u_song`'s `sync`, before a save ([songs.md](songs.md)) | unknown |
| A new section | Copies it, as it copies every part | unknown |
| A section starting | `restore perform <atoms>`: the list, each waiting. A section with none says so, an empty restore, or the last one's would stay | unknown |
| What the surfaces hear | `cols` and `btns` to `g_grid`, `perform <113 atoms>` to `u_net`, sent as `/cutit/perform`, each when it changes, at most every 40 ms | unknown |

### Instruments and presets

**`u_sound` is what each patch sounds like** (Brendan, 2026-11-06). `cut-it-instruments.txt` lists each instrument's
parameters and how each is said: a control change, a program change, a Pd instrument's own or a DX7 voice of the library
(below). **Three kinds of preset start a patch** (Brendan, 2026-11-29), a tab of its screen on the phone each: an
**instrument preset**, an instrument's sound (the sampler's: which kit it plays, and its sound); a **behavior preset**, a behavior's
playing knobs, a harmony or melody line's or the sequencer's values (each track's own last step, randomness, random pitch,
mute and solo), and keys and notes have none (`u_sound`'s `R.NO_PRESETS`, which the phone copies: a notes patch's roll is its section's, and no knob plays it); and a **patch preset**, a **saved patch**, both. None holds what the behavior wrote (its
chords, notes or pattern), nor the song's swing, drunk or time. A patch preset is its own copy of both, not a pair of the
other two (Brendan, 2026-11-29: "Own copy"). Every preset is in one library, every song's (*The library*, below), and
each section holds each row's sound as it stands (`put section sounds`) and the presets it came from (`put section
presets`).

| | | Evidence |
|---|---|---|
| A parameter moved | `<row>:<param> <value>`, 0 to 1, by way of the map's route: from the phone (`perform ctl <row> instrument <param> <value>`), the Launchpad's sound page or a control in play | unknown |
| An instrument taken up | A hardware synth is told nothing, so it keeps its own sound, and is told only what's then set; a Pd instrument takes its defaults at once | unknown |
| An instrument gone back to | A patch keeps the sound it had on each instrument it leaves, its saved patch and values, and going back to one takes it as it was, said whole, and the section's sound for the patch is that now, as after a tweak (Brendan, 2026-11-29: "if I switch from fm to sine, then back to fm again, my previous fm settings should remain intact"). Kept while the patch is, not saved: the patch removed, or the Organelle started again, forgets them (`test/gate/lua/u_sound_test.lua`) | verified |
| A control change's range | 0 to 127, or to the row's sixth word, its top, where a device's stops short (the FM-1's effects: 100, 107, 10 or 2). A seventh is a switch: that controller said first, 1 while the value is above 0 and 0 at 0, so one control brings an effect in and takes it out (`test/gate/lua/u_sound_test.lua`) | verified |
| A program moved | Said, then every control change that's been set, again behind it: the voice a program brings has settings of its own (`test/gate/lua/u_sound_test.lua`) | verified |
| `sound patch <name>` | A patch preset recalled: the sound, and on a harmony or melody patch its knobs, `knobs <engine> <h or m> <knob value>...` to every `c_melody`, which the engine named takes; on a sequencer patch its sampler's sound and the sequencer's values, `steps-save take`, `take-seq`; the instrument and behavior presets it came from are the patch's, and the patch is named after it (*One name*, below). One of its instrument saved from another behavior brings its sound alone, as an instrument preset does, its knobs being another behavior's (Brendan, 2026-11-29). One of another instrument is refused (`test/gate/lua/u_sound_test.lua`) | verified |
| The presets a patch lists | Of patch presets, its instrument's saved from its behavior, which load whole, and those saved before saved patches had a behavior, which any patch on that instrument takes. The Launchpad lists only these; the phone, in the name's dropdown, then the rest of its instrument's, each with its behavior (Brendan, 2026-11-29: the instrument's, from three choices). Of instrument presets, its instrument's; of behavior presets, its behavior's. Each main, then its subs (`test/gate/lua/u_sound_test.lua`) | verified |
| `sound inst <name>` | An instrument preset chosen: the patch's sound becomes its copy, said whole as a recall says it, and the sampler's goes to `c_steps` as `steps-save take-sound`, which leaves random pitch alone, the sequencer's (`test/gate/lua/u_sound_test.lua`) | verified |
| `sound bhvr <name>` | A behavior preset chosen: its knobs to the patch's line, or its values to the sequencer, `steps-save take-seq` (`test/gate/lua/u_sound_test.lua`) | verified |
| What a save takes besides the sound | What the patch's behavior says as it plays, on `sound-behavior`: each `c_melody` line's knobs, `R.KNOBS`, whenever one changes, and the `c_steps` on show's sampler line whenever its sound or kit changes. A save with none yet keeps what the saved patch held | verified |
| `sound save` | What the patch sounds like now, its behavior's knobs or its sampler's sound and the sequencer's values, and the presets they came from, is what the patch preset it plays holds, under the patch's name: one under another name takes it (Brendan, 2026-11-29: "The patch was already named "606", shouldn't it save as that?"). With none yet, a new main of that name. A name another patch preset has becomes `<name>-2`, and on, and the patch takes it (`test/gate/lua/u_sound_test.lua`) | verified |
| `sound inst-save`, `sound bhvr-save` | The same for the instrument preset the patch plays, its sound (the sampler's, as `c_steps` told it), or its behavior preset, its knobs or the sequencer's values. A new one is named after the patch, the next free name (`test/gate/lua/u_sound_test.lua`) | verified |
| `sound inst-name <name>`, `sound bhvr-name <name>` | The instrument or behavior preset the patch plays renamed, to a name its group doesn't have, its subs' main with it, and every patch that plays it; with none, what the patch has saved as a new main of that name. A patch preset's name is the patch's (*One name*, below) (`test/gate/lua/u_sound_test.lua`) | verified |
| `sound patch-delete`, `sound inst-delete`, `sound bhvr-delete` | The preset of that kind the patch plays deleted from the library, and every patch that played it plays none. Its subs become mains, each named after it, `<main>-<sub>` (Brendan, 2026-11-29: "They become mains, prepended with the old main's name"). The phone's patch tab asks whether its trash removes the patch from its row or deletes its patch preset (Brendan, 2026-11-29) (`test/gate/lua/u_sound_test.lua`) | verified |
| One name | A patch and the saved patch it plays share one (Brendan, 2026-11-29: the phone's name field "renames both"). Renamed, the patch tells `u_sound` `rename <row> <name>` on `patches-sound`, and the saved patch takes the name, with every patch in the section that plays it. A saved patch recalled, copied, or saved under another name names the patch, `name <row> <name>` on `sound-patches`, as the phone's `name` does. Each side stops at a name it has, and a name is cut to fit 16 characters with its `-2`, so it comes back as it went. Going back to an instrument plays its saved patch again only while the patch's name is still that one's. Another section's patch on a renamed saved patch keeps the old name, and its save makes a new saved patch (`test/gate/lua/u_sound_test.lua`, `test/gate/lua/u_patches_test.lua`) | verified |
| `sound saveas <1 or 0>`, `sound inst-saveas`, `sound bhvr-saveas` | The same, always a new one: 1, a sub under the main of the preset the patch plays (that one, or its main, since there is one level); 0, a main of its own. The phone asks which each time there is a main to go under (Brendan, 2026-11-29: "Ask each time") (`test/gate/lua/u_sound_test.lua`) | verified |
| A patch's sound, in a section | `put section sounds`, each row's saved patch, instrument and values as they stand, and `put section presets`, each row's instrument and behavior presets, 300 ms after a change, a recall or a save, or at once at `u_song`'s `sync`, before a song is saved, in the section playing: a tweak stays with the section it was made in. `restore presets` and then `restore sounds`, after the section's patches and on step 1 while the transport runs, are what its patches snap back to; a row new on its instrument takes it at once, said whole (`test/gate/lua/u_sound_test.lua`) | verified |
| A section starting, a row's `tweaks` 0 | Reset: that patch's sound to what the section holds for it, only what differs said out. A value the section doesn't hold goes back to a Pd instrument's default, and stays as it sounds on a hardware synth, which is told nothing | verified |
| A section starting, a row's `tweaks` 1 | Kept: as it stands. Each row has its own in each section (Brendan, 2026-11-28: "per voice, per section"), `tweaks <row 1> … <row 8>` from `u_song`, for `c_steps`, each of which keeps its sampler's sound by its own patch's row ([songs.md](songs.md)) | unknown |
| The sampler | `c_steps` holds which kit it plays, a folder of samples chosen on the phone's patch screen, its instrument tab ([sequencer.md](sequencer.md), *Kits*), and its sound, each track's volume, pitch, effects and random pitch and the reverb, and puts it as `put song sampler`; a section's `drums` line holds its pattern and a mute or solo. A song with no sampler's sound takes its first section's, which is no change to it | unknown |
| A patch's save on the sampler | What its sampler resets to is what it sounds like now, and its saved patch holds it. Every `c_steps` hears `steps-save save` and `steps-save take`, and only the one whose patch's page is on show takes either, so the other samplers keep theirs (`test/gate/lua/c_steps_test.lua`) | verified |
| The song's save on the samplers | The same for every sampler, each as it sounds: `saved` on the state bus, which every `c_steps` takes (Brendan, 2026-12-04: the Songs save keeps everything as it is right now). A sampler reset as a section starts is put with the song 100 ms later, off the beat, so the song holds each sampler as it sounds and a save saves that (`test/gate/lua/c_steps_test.lua`, `test/gate/song-assert.sh`) | verified |
| Two pads of a kit swapped | `kit-move <kit> <a> <b> <fallback>` from `u_song` ([songs.md](songs.md), *Pads swapped*): every kit instrument preset that plays the kit, and every patch preset on it, its kit line and its sequencer's values, take the swap, and the library is written. A behavior preset holds no pad's sound and is left as it is (`R.kit_move`, `test/gate/lua/u_sound_test.lua`) | verified |
| A Pd instrument's effects | `e_line`, one a generator line and one for keys: `drive`, `drive-type`, `echo`, `echo-time`, `echo-fb`, `reverb` and `room`, each off until asked for, at its CPU cost then | unknown |
| A keys patch on a Pd instrument | `c_keys`, four notes at once, from `c_synth` | unknown |
| The fm synth's test | Pads 83 and 84 on the diagnostics page, or the phone's: a DX7 voice built here, sent as the library's are, into the voice kept for them (below) | verified |

### The library

**Every preset is in one file beside the songs, `cut-it-library.txt`, which every song draws from** (Brendan, 2026-11-29:
"Library, all songs"). Each preset is a **main** or a **sub** under one, one level deep, and each is its own copy:
"Changing the main preset will not change the presets underneath it, nor the other way around." A song keeps only which
presets each row's sound came from, so a preset deleted or renamed in the library is gone or renamed in every song.

| | | Evidence |
|---|---|---|
| The file | A preset a line, each field by its place, so a name like 606 stays a name: `instrument <instrument> <name> <main or -> <n> <param value>... <k> <sampler atoms>...`, `behavior <behavior> <name> <main or -> <n> <knob value>... <k> <sequencer atoms>...`, and `patch <name> <main or -> <instrument> <behavior> <instrument preset> <behavior preset>` and then the sound, the knobs, the sampler's and the sequencer's values, each behind its count. Instruments, then behaviors, by name, then the patch presets. A line it can't read is left out (`R.library_text`, `R.load_library`) | verified |
| Written | Whole or not at all, into a neighbor and renamed over it, as a song is, after each answer that changed it. Not while the state folder isn't there, which `state-dir.sh` makes at load on the device and nothing makes for `main.pd` on the Mac; a write that fails with it there is `fail u_sound library-write-failed` | verified |
| The first time | With no file, `u_sound` seeds one at load: the factory's (`cut-it-factory.txt`) as instrument presets, and every song's saved patches, its draft's or else its saved file's `song-patches` line, one whose name is taken under the next free one, then writes it once its outlets exist. A song's `song-patches` is read no more once the library has loaded (`test/gate/lua/u_sound_test.lua`) | verified |

### The DX7 library

**The `fm` instrument plays any of 1,152 DX7 voices** (Brendan, 2026-11-24), and every setting of each (2026-12-04:
"control the whole voice"): Yamaha's factory ROMs 1A to 4B and its VRC-101 to 112 cartridges, then the FM-1's own 128,
its banks A to D as M-VAVE's restore sends them (`github.com/KingParamount/fm1-factory-presets`), 36 banks of 32.
`cut-it-dx7.txt` lists the bank files in order and `u_sound`'s face reads each from the Pd patch's `dx7` folder at load;
the files are Yamaha's and M-VAVE's and outside git, as the drum samples are. Two of the instrument's parameters choose
one, `dx7-bank` and `dx7-voice`, and the voice's 145 settings are parameters of their own, the DX7's names in
`R.VOICE_PARAMS` (`op1-level`, `algorithm`, `lfo-wave`), each 0 to its top as the DX7 numbers it.

| | | Evidence |
|---|---|---|
| A bank file | 32 voices as a DX7 saves them, 4104 bytes. One that isn't is turned away and named in Pd's log (`test/gate/lua/u_sound_test.lua`) | verified |
| A bank's number | Its place in `cut-it-dx7.txt`, and a song keeps a voice by it, so a new bank goes at the end. Kept as the middle of its step of 32, `dx7-bank`'s count in `cut-it-instruments.txt`, and a bank past the first 32 past 1, so a bank added moves none a song holds; a control, its values stopping at 1, reaches the first 32, and the phone's library every one (`test/gate/lua/u_sound_test.lua`) | verified |
| A voice chosen | Unpacked to a one-voice dump and sent whole, a byte at a time, into the FM-1's voice 128, which Cut It keeps for it, its program change ahead of it as bytes ([fm1.md](../device/fm1.md), *`byte` is a whole voice, into the one voice kept for it*). Every control change that's been set is said again behind it, as for a program | verified |
| The same voice again | Sends nothing: each one sent is written into the FM-1's memory | verified |
| A bank that isn't there | `warn u_sound no-dx7-bank-<n>`, and nothing is sent | verified |
| A program or a DX7 voice | Whichever was chosen last: choosing one lets go of the other, in the patch's sound and so in its saved patch | verified |
| A recall, a song loading, a section snapping back | The voice first, a program or a DX7 voice, then what's set | verified |
| A section starting on the voice the FM-1 holds | Sends no dump: the voice last sent is kept by instrument, not by row, and forgotten when a program is chosen | verified |
| What a song keeps | The middle of the bank's, the voice's or the program's step, so the three decimals it writes bring the same one back | verified |
| A setting of the voice moved | Kept as the patch's while it differs from the library's voice, and let go when it is moved back. Said to the FM-1 as the DX7's parameter change, `F0 43 10`, its number in two bytes, its value, `F7`, which the FM-1 doesn't keep, so the voice kept for them stays the library's ([fm1.md](../device/fm1.md)) (`test/gate/lua/u_sound_test.lua`) | verified |
| A setting moved on a program | The patch plays that program's voice from the FM-1's own banks now, as a DX7 voice, sent whole with the setting in it | verified |
| Another voice chosen | Lets go of the last one's settings | verified |
| A recall, a section snapping back | The voice whole, its settings in it. A section starting on the voice the FM-1 holds says only the settings that differ, one by one, and the voice whole past 8 | verified |
| A bank's family | The word after its file in `cut-it-dx7.txt`, all its voices; the FM-1's are `fm-1`, which the phone lists first. Else each voice's name puts it in one, by the first of `R.WORDS`' families with a word it holds, `R.UNLESS` keeping a longer word from counting (`BASS FLUTE` is a wind), and `other` for a name with none (`test/gate/lua/u_sound_test.lua`) | verified |
| `sound names <bank>` | The phone asks for a bank's voices, once a bank: `/cutit/dx7 <bank> <its short name> <name> <family>…`, 32 pairs, a voice's name with its spaces run together and a cartridge's backslashes left off; for a bank that isn't there, none | verified |
| `sound voice <bank> <voice>` | A voice chosen in the phone's library, each from 1: the patch plays it as the library has it, from no instrument preset | verified |
| What the phone shows | `/cutit/sound` ends on the voice the patch plays, behind a count, 0 for an instrument with none: the banks, its bank and voice, 1 if it has settings of its own, its name, then its 145 settings with the patch's in them | verified |

**The Launchpad's sound page:** the instrument's first eight parameters as columns on rows 3 to 8, tapped to set; row 2 the
patch presets it can take, tapped to recall; row 1 eight notes to hear it with. A row with no patch yet has none of it.

## Traps

### Pd hands a number over as a float

⛔ An address's arg comes through Pd as a float, and in Lua 5.4 `tostring(0.0)` is `0.0`, not the table's `0`. Tempo and
rush, which the table writes with an arg of `0`, could never be taken into play, and nothing said why.

**Fix:** `u_perform.lua`'s `key_of` writes a number with `%g`. `u_perform_test.lua` and the gate's own run take tempo
into play.

### A start isn't always PLAY

⛔ `pad-38` restarts the transport on the `start` bus while it runs. If that were PLAY, the page would turn to the
performance page under the finger, and the pad's release would land on another page's row, leaving its lamp lit.

**Fix:** `u_patches` hears `stop` and `panic` too, and takes a start only from stopped.

### Seeding a section must not be a change to the song

⛔ A section that holds no patches line is given the seed's when it starts, at load and after every revert. As an ordinary
`put section` it would make the song unsaved at load, and no revert could ever save it.

**Fix:** `put seed-section`, which goes into what's saved of the section as well.

### Looking at a patch's page must not be a change to the song

⛔ A patch's page chooses what the nanoKEY plays. Through `c_synth`'s `synth`, which the phone's buttons use, it would
be put in the section, and making the song unsaved would be all it took to look around.

**Fix:** `instrument`, which sets the choice and tells the phone, and isn't put.

## Design

### Lua, as the map's rules are

`u_patches.lua` and `u_perform.lua` are plain Lua, with the state a table and every rule a function of it, answering
what leaves as `{outlet, selector, atoms}`; their faces are `u_patches-lua.pd_lua` and `u_perform-lua.pd_lua`, and
`test/gate/lua/u_patches_test.lua` and `u_perform_test.lua` run them without Pd. The patches gate runs both before its
Pd half, which holds the cords.

### Pages have names

A page is what a patch does there, so a row's page follows its behavior, and a row's behavior can change. The table's
rows, `g_grid`'s painters and the phone's tabs all key on the name: a patch on the fifth row and one on the second are
the same page, each in its own color.

A page is named for its behavior, except the sequencer's, which is the `drums` page: the behavior was renamed
(2026-11-29) and the page kept its name, which only the map, `g_grid`, `c_steps`' bus and the phone's code read.

### A fader sweep reaches the song store at most every 300 ms

A sweep is a message every few milliseconds. The list changes with each, and writing the song store each time would
be work a beat can't spare, so it's put on a clock of its own, as `c_melody`'s saves are.

## Open

- ⬜ **Not played on the rig**: patches, the pages, taking a control into play, a section's list.
  `test/checklists/launchpad.md`, `test/checklists/nanokontrol.md`, `cut-it/cut-it-app`.
