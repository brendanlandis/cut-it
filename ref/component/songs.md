<!-- schema: component -->
# Songs and sections

**Files:** `Cut It/u_song.pd`, `Cut It/u_song.lua`, `Cut It/u_song-lua.pd_lua` · **Gate:** `test/gate/song-assert.sh`, `test/gate/phone-assert.sh` · **Checklist:** `test/checklists/sections.md`, `test/checklists/songs.md`

## What it is

**`u_song` is the songs: each one's sections, its draft and its saved song; the one loaded, which
of its sections plays and which is queued; and the setlists.** A song is a name and a list of
sections; a section is a name, a length in bars (0 loops) and **its parts**: what each part of the
instrument put while that section played, under the part's own key. The Launchpad's top row plays
the loaded song's sections, and the phone's sections page makes, orders, names and sets them, and
saves and reverts the song; **the Organelle's keys load songs** from the setlist
chosen, and the next arrow goes on to the next, and the phone's songs page makes, loads, names and arranges songs
into setlists (`cut-it/songs-and-sections`), and plays them: PLAY and STOP, arrows over its songs and its sections,
and a tap on either cues it (Brendan, 2026-12-04). **A song also holds what all its sections share, under each part's key**:
each sampler's sound ([patches.md](patches.md)); its presets are in the library every song shares ([patches.md](patches.md), *The library*).

**The one decision this page turns on: the store knows nothing about what a part's key means**,
as `u_state` knows nothing ([state.md](state.md)). A part stores itself per section by putting
`put section <key> <atoms…>` on the `state` bus, which lands in the section playing, and a section
starting sends every part it holds back as `restore <key> <atoms…>`, which the part takes as it
takes any restore, and needn't put back: the store keeps it. A part added later is per section from its first version
with no change here.

**The whole song is one draft** (Brendan, 2026-11-04). Edits play at once and stay with their
section as the song moves; **save** writes every section and the song, **revert** takes them all
back to the last save, and the phone offers them only while the draft differs from the save
(Brendan, 2026-11-28; the Launchpad's lamps before). The draft is written to the SD card as it
changes, so a crash or a power cut loses at most its last three seconds. **Each song keeps its own draft** (Brendan, 2026-11-05):
loading another with changes unsaved leaves them as that song's draft, and coming back finds them
there, unsaved.

## Facts

### The section policy on the `state` bus

`u_state` routes `put auto` and `put manual` and drops anything else, so `put section` reaches
`u_song` alone; the two never share a key.

| Direction | Message | Meaning | Evidence |
|-----------|---------|---------|----------|
| a part → `u_song` | `put section <key> <atoms…>` | The part as it is now, into the section playing. The same atoms again change nothing | unknown |
| `u_song` → all | `restore <key> <atoms…>` | A section starting: every part it holds, in the keys' order, each once | unknown |
| a part → `u_song` | `put section <key> <atoms…>` | A part put back during its restore, as `u_tempo` puts the tempo: it lands in the section now starting | unknown |
| a part → `u_song` | `put song <key> <atoms…>` | The part as it is now, into the song itself: every section shares it. It shows as unsaved, and save and revert keep it, as they do a section's. Restored as `restore <key> <atoms…>` when the song loads or reverts | unknown |
| a part → `u_song` | `put seed <key> <atoms…>` | What a song that holds none starts as: into the song and what's saved of it together, so it shows as nothing unsaved | unknown |
| `u_song` → all | `saved` | The song saved, after the `sync` that asked each part for what it held back: a part that snaps back to what was last saved takes itself as it stands as that, each `c_steps` its sampler's sound (Brendan, 2026-12-04: the Songs save keeps everything as it is right now) (`test/gate/song-assert.sh`) | verified |
| a part → `u_song` | `put seed-section <key> <atoms…>` | What a section that holds none starts as, its patches: into the section playing and what's saved of that section together, so it shows as nothing unsaved (`test/gate/lua/u_song_test.lua`) | verified |

### The parts a section holds

Each part puts at load and on every change, and takes its restore.

| Key | Part | Atoms | Evidence |
|-----|------|-------|----------|
| `perform` | `u_perform` | The controls in play: each one's physical control, destination, arg, row and value, five atoms ([patches.md](patches.md)). A section with none is told so, `restore perform` with nothing after it, first of all, or the last section's would stay | unknown |
| `drums` | `c_steps` | The pattern, 581 numbers, 743 with a track muted or soloed: 512 velocities, each track's own last step and randomness, the time signature, the drunkenness, the swing and the global last step ([sequencer.md](sequencer.md), *The pattern in a section*). The sampler's sound is the song's, `put song sampler`. Unheard while the section has no sequencer patch, and cleared when its sequencer patch goes ([patches.md](patches.md)) | unknown |
| `melody`, `melody-2` … `melody-8` | `c_melody`, each engine's | The generator, `R.save`'s numbers: its controls, the 32 steps, the 8 chords and the fields added later ([synths.md](synths.md), *The generator*). Put at load as it starts, so a blank section holds it. Its restore waits for step 1, as the tempo's does | unknown |
| `synth` | `c_synth` | `fm` or `strings` | unknown |
| `tempo` | `u_tempo` | The BPM, as the tempo bus carries it ([tempo.md](tempo.md)) | unknown |
| A part asked back | `recall <key>` on the third inlet, from `c_steps`, `pad-38`'s `recall tempo` (Brendan, 2026-11-05): the part as the saved song holds it in the section playing, or for a section never saved, or a part its save didn't hold, the draft's, back out as `restore <key> <atoms...>`, the way a section starting sends it. It still knows nothing of what a key means. The part puts back what it restores, so the draft takes it like any change. A part nobody holds sends nothing | verified |
| `velocity` | `c_synth` | `on` or `off` | unknown |
| `patches` | `u_patches` | The eight rows, name, behavior, instrument, engine and color each, `- - - 0 0` for one with none, 40 atoms; a section saved before 2026-11-29 holds it as `voices`, read as `patches`, with four a row, and before 2026-11-28 three ([patches.md](patches.md)). Said first of a section's parts, with nothing after it for a section that holds no line, which is then given the seed's; a line of eight `- - - 0 0` is a section with no patches, and stays one. Its restore waits for step 1 while the transport runs | verified |
| `presets` | `u_sound` | The presets each patch's sound came from, from the library: `<row> <instrument preset> <behavior preset>` for each row with either, `-` for none ([patches.md](patches.md), *Instruments and presets*). Said after the patches, before their sounds, though the section holds none; waits for step 1 too | verified |
| `sounds` | `u_sound` | Each patch's sound as it stands: its row, its saved patch or `-`, its instrument, how many values, then each parameter and its value ([patches.md](patches.md), *Instruments and presets*). Said third, after the patches it is for and their presets, though the section holds none; waits for step 1 too | verified |

### The parts a song holds

Lines between `song` and the first `section` in its file. Sent on load and on revert, before the section's.

| Key | Part | Atoms | Evidence |
|-----|------|-------|----------|
| `song-patches` | `u_sound` | A song's saved patches from before the library (2026-11-29), which seeded it once and are read no more once it has loaded ([patches.md](patches.md), *The library*): each one's name, its instrument, its behavior or `-`, how many values, then each parameter and its value, how many knobs, then each knob and its value, and how many kit atoms, then the kit line. A song saved before 2026-11-29 holds it as `patches`, read as `song-patches`, and a line from before then has no behavior, knobs or kit, and still loads (`test/gate/lua/u_sound_test.lua`) | verified |
| `sampler` to `sampler-4` | `c_steps` | The sampler's sound, 195 numbers, the name of the kit it plays and each track's mode and staccato length ([sequencer.md](sequencer.md)). A song with none is told so, and takes its first section's (`put seed sampler`). `kit` to `kit-4` until 2026-12-05, read as these | unknown |
| A song from before a section held its patches | Its own `voices`, read as `patches`, and `sounds` are given, at the read, to every section that holds none, and both its files are written without them (`test/gate/lua/u_song_test.lua`) | verified |

### The interface

| | Is | Evidence |
|---|---|---|
| Creation arg 1 | The state directory, `u_state`'s: the songs' list and the setlists are `cut-it-songs.txt` there, and each song is two files (*The files*, below) | unknown |
| Inlet 1 | From `u_map`'s fifth outlet: `top <1-8>`, a top-row button's press, and `key <1-25>`, an Organelle key's press ([map.md](map.md)) | unknown |
| Inlet 2 | From `u_net`'s fourth outlet: the phone's sections, `select <n>`, `blank`, `copy`, `saveas`, `up`, `down`, `move <from> <to>`, `length <bars>`, `delete`, `name <name>`, `tweaks <section> <row> <0 or 1>`; and its songs and setlists, `songs <command> …` ([phone.md](../device/phone.md)) | unknown |
| Inlet 3 | `bar`, from `c_steps`' fourth outlet, on the global loop's last step | unknown |
| Inlet 4 | A bang meaning load now, from `u_init` after `u_state`'s restore, through a trigger in `u_root`: startup order is `u_init`'s | unknown |
| Outlet 1 | To `g_grid`'s state inlet: `top <8 lamps>`, when it changes ([display.md](display.md)) | unknown |
| Outlet 2 | To `u_net`'s fifth inlet, when it changes: `lists <atoms>`, the setlists, the songs and the loaded song's sections, whole (*The lists, on the phone*, below) | unknown |
| Buses | Hears `state` (`put section`, `put song`, `put seed`, `put seed-section`), `start`, `stop` and `panic`; says `restore`, `sync` and `saved` on `state`, and on `err` `info u_song saved`, `reverted` and `loaded-<name>`, `warn u_song last-section`, `last-song` and `set-full`, `fail u_song bad-button`, `bad-put`, `bad-selector`, `bad-starts`, `lua-<selector>`, `write-failed` and `no-lua` (C-12) | unknown |

### The top row

| Button | CC | Does | Lamp | Evidence |
|--------|----|------|------|----------|
| 1 | 91 | Back a section from the one queued, or else the one playing | Dim, palette 1, while there is one that way | unknown |
| 2 | 92 | Forward a section, the same way | The same | unknown |
| — | — | The nanoKONTROL's REW and FF are buttons 1 and 2, on every page (Brendan, 2026-12-04; `test/gate/lua/u_map_test.lua`, [nanokontrol.md](../device/nanokontrol.md)) | — | verified |
| 3–8 | 93–98 | The six section buttons: the section each shows | A section dim green, RGB 0, 32, 8; the one playing full green, 0, 127, 32; the one queued full and dark by turns, a beat each; none dark | unknown |

| | | Evidence |
|---|---|---|
| A press while the transport is stopped | Starts the section at once; the section playing, pressed again, does nothing | unknown |
| A press while it runs | Queues the section for the next bar; a second press queues another instead, and the section playing, pressed, is queued to start again | unknown |
| The six buttons' window | Moves as little as it can, a section at a time: the playing section always in it, a queued one too where both fit. Playing the seventh of ten, button 3 shows section 2 and button 8 section 7 (Brendan, 2026-11-02) | unknown |
| A button with no section | Does nothing | unknown |
| STOP or panic with a section queued | No bar is coming, so the queued section starts at once | unknown |

### Bars and lengths

| | | Evidence |
|---|---|---|
| A bar | **The pattern's loop** (Brendan, 2026-11-05): `c_steps` says `bar` on the step its global loop wraps after, so a queued section starts when the global last step comes round, the whole pattern played. The time signature has no part in it | unknown |
| When a section starts on a bar | On the last step of the old loop, once every drum engine has played it: `c_steps` says `bar` after its step has gone to `c_melody` and the other engines. What the section doesn't hold for its step 1, the four drum patterns most of it, then goes out a part at a time, 2 ms apart (`LATER_EVERY`), and anything else reaching `u_song` first sends what's left at once, so it reaches `c_steps` before the next step is cut: the new section's step 1. A part's put while its restore is still to come is the old section's, and dropped. The eight melody lines go with them as `stage`, which `c_melody` reads and holds, and step 1 says only `commit`, which starts what it read; an engine no patch plays starts it its own number of ms later, its steps till then played after it (`test/gate/lua/u_song_test.lua`, `test/gate/lua/c_steps_test.lua`, `test/gate/lua/c_melody_test.lua`) | verified |
| A bar that moves the song | The face sends `sync` first, `R.moves_at_bar`, so what `c_melody` has drifted lands in the section ending | unknown |
| A section's drums restored | Every loop, the global one and each track's, starts again at step 1 on the next step, as PLAY starts the pattern, whatever last step the section before had | unknown |
| A length | Bars, each the section's own loop; 0 is loop, the phone drags 0 to 64. A section with a length counts its bars from its start, or from PLAY, and at the end of its last starts the next by itself | unknown |
| The last section with a length | Has no next, and plays on as a loop until another is queued; but where the setlist entry it was loaded from goes on, its last bar loads the setlist's next song, at its section 1 (*Songs and setlists*, below). A last section that loops waits, whatever its entry (`test/gate/lua/u_song_test.lua`) | verified |
| A press during a section with a length | Still jumps, at the next bar | unknown |

### Save and revert

| | | Evidence |
|---|---|---|
| Save, `songs save` from the phone's sections menu | Everything as it is at that moment (Brendan, 2026-12-04): `sync` first, so every part holding a put back puts it, then the draft becomes the saved song, both files written at once, `saved` on the state bus, so each kit snaps back to it as a section starts, and `info u_song saved`. With nothing unsaved, nothing (`test/gate/song-assert.sh`) | verified |
| Revert, `songs revert`, its discard changes | Every section back to the save, at once: the section playing starts again from it, or the one now in its place if it was new, and `info u_song reverted`. With nothing unsaved, nothing | unknown |
| On the phone | Both in the sections' **…**, offered only while the lists say the song loaded is unsaved; its name, and each section unsaved, in italics (Brendan, 2026-11-28: the Launchpad's bottom rows' rightmost buttons before, and the word unsaved above the sections) | unknown |
| Unsaved | The song's sections' order, or a section's name, length or any part differing from the save; a change put back to what was saved is saved again. A song's own name is not a change to it: naming one renames its draft and its save at once (*A song's name is what it is called*, below) | unknown |
| Another song loaded | The song left keeps its draft as it stands, unsaved changes and all, written to its own draft file within 2 s; the lists' flag is the song loaded now's (Brendan, 2026-11-05) | unknown |

### The files

| | | Evidence |
|---|---|---|
| Where | `/sdcard/cut-it-state/` on the device, beside `u_state`'s files, so a deploy, `--clean` and a power cycle leave them; `main-dev.pd`'s directory on the Mac | unknown |
| `cut-it-songs.txt` | The index: the songs in the songs tab's order, the song loaded, the setlist chosen and the setlists, written within 2 s of a change | unknown |
| `cut-it-song.txt`, `cut-it-song-<id>.txt` | A song saved, written at a save; song 1's keeps the name the one song had before there were several, and every other's is named for its id (`R.files`) | unknown |
| `cut-it-song-draft.txt`, `cut-it-song-<id>-draft.txt` | Its draft, written within 2 s of a change, and at a save | unknown |
| A new song, a song renamed | Both its files, at once | unknown |
| A song deleted | Both its files removed, at once, and the index without it within 2 s | unknown |
| A write | Into a `.tmp` beside the file, then renamed over it, so a cut mid-write leaves the last good file; a failure is `fail u_song write-failed` | unknown |
| The load | At ~3.5 s, after `u_state`'s restore. Every song the index names, each its draft playing, or with no draft its saved song; a song with neither file is gone. With no index, the one song from before there were several: song 1, from `cut-it-song.txt` and its draft as they stand, the opener of a setlist named set 1; with no file at all, the one section the parts put into since load, saved as it is, so a fresh load has one section and nothing to save. The song loaded last loads again, at section 1 | unknown |

The index, a line a record:

```
next 4                     the id the next new song takes
current 2                  the song loaded
chosen 1                   the setlist chosen, 1 the first
song 1                     the songs, in the songs tab's order
song 3
song 2
set friday at the bell     a setlist, its name to the end of the line, then its entries in order:
entry 2                    entry <song id>, then on where it goes on to the next by itself
entry 3 on
```

One song file is one song, a line a record, read and written by the Lua face, plain text anyone can read:

```
song song 1
section 1 8 intro          section <id> <length> <name>, the name to the end of the line
drums 95 0 0 …             <key> <atoms…>, every part of the section above, keys in order
synth fm
tempo 120
velocity on
section 2 0 verse 2
…
```

The id ties a section of the draft to the same section of the saved song, so a reordering or a
rename is seen as one. A number is written whole, or with `%g` as Pd's own `[text]` writes a float.

### The lists, on the phone

**One address carries every list the app draws, whole**: the app scrolls, so nothing here keeps a
page (`R.lists` in `u_song.lua`).

| | | Evidence |
|---|---|---|
| The state | `/cutit/lists`, sent when it changes and on every heartbeat: the setlist chosen and how many, each one's name; the entry selected and how many, each one's song and its words; the song selected and how many, each one's name and its words; then the song loaded, its name, 1 while it's unsaved, the section playing, the one queued, 0 for none, and the one selected, and how many sections, each one's name, its length, 1 while it's unsaved, so the phone shows it in italics (Brendan, 2026-11-28), and each row's `tweaks`; then how many edits undo has, and redo; last, the section selected's settings as it holds them, `R.settings`: time's two numbers, the last step, the tempo, the swing and the drunkenness, -1 for one it holds none of (*`set`*, below) | unknown |
| A song's words | `loaded`, `next bar` while it waits, and `unsaved` while its draft differs from its save, joined by a middle dot; `-` for none; and an entry's `goes on`, where it does. The phone shows `unsaved` as the name in italics (Brendan, 2026-11-28), and `goes on` as its icon | unknown |
| A section unsaved | One that differs from the saved section of its id, its name, length or parts, or that has never been saved. Moving one changes the song, not the section | unknown |

### The sections page, on the phone

| | | Evidence |
|---|---|---|
| The selection | The phone's, held here: what `blank`, `copy`, `up`, `down`, `length`, `delete`, `name` and `set` act on, and whose settings the third column shows (Brendan, 2026-12-04). `select` sets it and nothing more; the phone sends `cue` | unknown |
| `cue` | `cue <n>`, a row tapped (Brendan, 2026-12-04: a tap cues it too): selected, and asked for as a top-row button asks, at once while stopped and at the bar while playing, in place of a song or a section queued. The section playing, tapped, takes back whatever is queued, and doesn't start again (`test/gate/lua/u_song_test.lua`) | verified |
| `step` | `step <-1 or 1>`, the arrows over the sections: a section back or on from the one queued, or else the one playing, in place of a song queued; at the song's first or last, nothing, and the arrow that way is dim. The selection stays (`test/gate/lua/u_song_test.lua`) | verified |
| `set` | `set <name> <value>`, the third column's bars, for a section selected that isn't playing (Brendan, 2026-12-04: "It should all always follow which section is selected"): `num`, `den`, `last`, `swing` and `drunk`, set where the first engine's `drums` part holds the section's time, its 577th to 581st numbers, and `tempo`, the `tempo` part's one; for when the section next starts, and nothing heard now. The section playing's bars are live, `c_steps`' and `u_tempo`'s as they play, which put them here, so a set of it is nothing; so is one of a setting the section holds none of, but its tempo, which it is given: a part is its owner's whole state. The phone shows the live value for one held as -1. Inside a bar's `mark` part of it, else an edit of its own (`R.setting`, `test/gate/lua/u_song_test.lua`, its places checked against `c_steps`' save and restore) | verified |
| `blank` | The **+** menu's blank: a section after the selected, "section 1", or the first "section 2" up the song does not have, of nothing: no length, each part as it was put before any song loaded, and no patches; selected (Brendan, 2026-11-28) (`test/gate/lua/u_song_test.lua`) | verified |
| `copy` | The **+** menu's copy: the selected section as saved, after it, named after it, "verse" to "verse 2", the first number from 2 the song does not have, and selected. Its changes since the save stay with it, not the copy; one never saved is copied as it stands (Brendan, 2026-11-28) (`test/gate/lua/u_song_test.lua`) | verified |
| `saveas` | The **+** menu's copy with changes: the selected section, as it stands, becomes a new section after it, named after it, and selected; if it was playing, the new one plays, and nothing heard changes. The section it was goes back to what it holds as saved, so playing around leaves it as it was; one never saved keeps what it has (Brendan, 2026-11-06; the selected section, not the one playing, since 2026-11-28) (`test/gate/lua/u_song_test.lua`) | verified |
| `up` and `down` | The selected section a place earlier or later; the one playing and the one queued keep playing and queued | unknown |
| `move` | `move <from> <to>`, a row dragged on the phone: the section at *from* goes to *to*, and is selected; the one playing and the one queued keep playing and queued (Brendan, 2026-11-28) | unknown |
| `delete` | The selected section goes and the one now in its place is selected; a song keeps one section, so the last is `warn u_song last-section`; deleting the one playing starts the one now in its place, at once | unknown |
| `name` | The name tab's done: the selected section renamed. A name is lowercase, A to Z, 0 to 9, space, - and ', single spaces, at most 20 characters | unknown |
| `tweaks` | `tweaks <section> <row> <0 or 1>`: whether the patch on that row keeps its knobs as that section starts, 1, or resets them, 0, each by its place, 0 for every one (Brendan, 2026-11-28: "per voice, per section", and one setting for them all). A patch moved takes its own with it in the section playing, `put rows <from> <to>` from `u_patches`, the rows between closing up. A section that holds none resets every patch, and one saved with one for all its patches has it for each. A section starting says `tweaks <row 1> … <row 8>`, and each sampler follows its sequencer patch's ([patches.md](patches.md)) | unknown |

### Songs and setlists

| | | Evidence |
|---|---|---|
| A setlist | A name and up to 25 entries, each a song; the same song may be in it twice. One is chosen at a time, the one the setlists tab shows (Brendan, 2026-11-05) | unknown |
| An entry goes on, or waits | Each entry but the last either goes on to the next by itself, when its song's last section has played its cycles, or waits for next, as every entry did before (Brendan, 2026-12-04: a setting of the setlist's, not the song's). A new entry waits. `on <n> <0 or 1>` from the phone, an edit undo takes back (`R.entry_on`, `test/gate/lua/u_song_test.lua`) | verified |
| The keys | Key N, from the lowest, `og-key-60`, is the Nth entry of the setlist chosen: moving an entry moves its song to another key. A key past the setlist's end does nothing; a press counts, a release nothing (Brendan, 2026-11-05) | unknown |
| Stopped | A key loads its song at once: nothing is playing to start after. The song loaded, at its section 1 already, is nothing to do | unknown |
| Playing | The song waits for the pattern to come round, as a queued section does, and loads on its step 1 | unknown |
| The next arrow | CC 92 on a song's last section is blue and asks for the setlist's next song, as its key would, whichever entry the song was loaded from; dark on the setlist's last, or for a song not in it. A song queued makes it blink on the beat, whatever asked, and CC 91 takes that song back (Brendan, 2026-11-06). A song to start from silence: STOP, the arrow, which loads at once, then PLAY ([display.md](display.md)) | unknown |
| One queued at a time | A key asked while a song waits takes its place. At the bar a song queued goes before a section queued, which is dropped | unknown |
| STOP or panic with a song waiting | No bar is coming, so it loads at once | unknown |
| The song loaded, asked for again | Starts again from its section 1 | unknown |
| A load | `info u_song loaded-<name>`, logged; nothing on the OLED, which is for alerts and warnings (Brendan, 2026-11-04) | unknown |

### The songs page, on the phone

| | | Evidence |
|---|---|---|
| The selections | One kind (Brendan, 2026-11-29: "There should be only one kind of selection here"): the song selected is the song loaded, for `name` and `delete`, and the entry selected the one it's at, the entry a key, the arrow or a tap loaded it from, else its first, 0 for a song not in the setlist chosen, for `remove`. Every command on the songs page and every load ends by setting them so (`test/gate/lua/u_song_test.lua`) | verified |
| `select` and `entry` | A row tapped asks for its song as its key would, an entry's from that entry, so the next arrow goes on from it: stopped, loaded at once; playing, queued for the bar, and selected as it loads. The song loaded, tapped, stays at the section it's at, takes back a song queued (Brendan, 2026-12-04), and its other entry, in a setlist twice, is selected at once (Brendan, 2026-11-28: a tap that only selected looked like it did nothing) (`test/gate/lua/u_song_test.lua`) | verified |
| The arrows over the songs | The row before or after the song queued, or else the one loaded, in the list on show, asked for as its tap asks; dim where there is none. The app works the row out and sends its `entry` or `select` (Brendan, 2026-12-04) | unknown |
| PLAY and STOP | Centered in the page's top row (Brendan, 2026-12-04): `transport start` and `transport stop`, which `u_net` puts on the `start` and `stop` buses as the nano's PLAY and STOP are; PLAY lit while the drums say they're playing ([phone.md](../device/phone.md), `test/gate/phone-assert.sh`) | verified |
| A setlist entry's icon | At its row's right edge, but the last's: an arrow down while it goes on, two bars while it waits, tapped to flip (Brendan, 2026-12-04) | unknown |
| `load` | The selected song, which is the song loaded, from its section 1, as a key asks for it. The phone no longer sends it | unknown |
| `new` | **+** in all songs, or its new song in a setlist: a song after the selected, "song 2", the first number from 2 no song has, of one blank section: "section 1", no length, each part as it was put before any song loaded, and no patches; its song parts the same way. Nothing of the song it was made from. Saved as it is; the setlist chosen's last entry, while it has room; and asked for as its key would ask, so loaded at once, or at the bar while playing (Brendan, 2026-11-25), and selected, there too, as it loads (`test/gate/lua/u_song_test.lua`) | verified |
| `add` | `add <n>`, song *n*, or with none the selected song, the setlist chosen's last entry, from silence; past 25, `warn u_song set-full`. A setlist's **+** offers the songs not in it, after new song (Brendan, 2026-11-28) | unknown |
| `delete` | **−** in all songs (Brendan, 2026-11-28). The selected song, the one loaded, goes, from every setlist too, its files with it, and the one now in its place loads, at once, and is selected; the last song is `warn u_song last-song`. It loads its kit before its section's parts (`test/gate/lua/u_song_test.lua`). The phone asks first (*Delete asks first*, below) | unknown |
| `up`, `down`, `move`, `remove` | Up and down, which the phone no longer sends, move the selected entry and its key a place; `move <from> <to>`, a row dragged on the phone, the entry at *from* to *to*, its key with it, the entry a song was loaded from staying that entry, and selected; remove, a setlist's **−**, takes the selected entry out | unknown |
| `choose` | `choose <n>`: setlist *n* chosen, the song loaded's first entry in it selected, none where it isn't; a number with no setlist does nothing | unknown |
| `new-set` | An empty setlist after the one chosen, "set 2" the same way as songs, and chosen | unknown |
| `name`, `set-name` | The name tab's done: the selected song, or the setlist chosen, renamed. A name is cleaned as a section's is | unknown |

### Pads swapped

| | | Evidence |
|---|---|---|
| `kit-move` | `songs kit-move <kit> <a> <b>`, a pad held and dragged onto another on the phone's sampler's tab: pads *a* and *b* change places in every song that plays the kit, its draft, its saved copy and the history undo keeps. Each kit line that plays it, the drum lines of each engine playing it, and each control in play on either pad of a row on such an engine. Each song changed is written whole, and the section playing's controls in play restored; the face then swaps the pads' `NN.wav` and their lines of `names.txt` in `<state>/kits/<kit>/`, and says `kit-move <kit> <a> <b> <fallback>` on the bus, to every `c_steps` and `u_sound` ([sequencer.md](sequencer.md), [patches.md](patches.md)). Not an edit undo takes back (`R.kit_move`, `test/gate/lua/u_song_test.lua`) | unknown |
| The fallback | The kit an engine plays whose song names none: `drums` while there is a kit of that name, else the first of `<state>/kits/`, in the order `c_sampler` lists them, which the face asks of `ls` (`H.fallback_kit`) | unknown |
| A pad off 1 to 16 | `fail u_song bad-kit-move`; the same pad twice, nothing | verified |

### Undo and redo

The arrows under the phone's right column, on the songs page (Brendan, 2026-11-29: "Songs page edits only").

| | | Evidence |
|---|---|---|
| What is undone | The songs page's edits: a section's blank, copy, copy with changes, move, cycles, delete, name and reset knob positions; a song's new, name, add, delete and discard changes; an entry's move, remove and goes on, a new setlist and its name; and the section's settings bars, time, last step, tempo, swing and drunk. Not a pattern, a sound or a patch, nor a tap, a load, save or choose (`test/gate/lua/u_song_test.lua`) | verified |
| `undo`, `redo` | On `sections`, from either list. Each puts back only what its edit changed: a name, a length, the order, and a part atom by atom where its length is the same, so a pattern changed since stays (*An undo puts back only what the edit changed*, below). A section or song taken away comes back, the same one; a song with its files kept and written again, and loaded again when the edit had loaded another in its place (`test/gate/lua/u_song_test.lua`) | verified |
| `mark`, `mark-end` | A bar held and let go: what its owner puts between, `c_steps` or `u_tempo` into the section playing, or the sets of a section selected that isn't, is one edit. Another edit or an undo ends one too; one with nothing put is none. Cycles, the store's own, needs neither: dragged on one section, it is one edit | verified |
| The section playing | Taken away by an undo or a redo, the one in its place starts, as a delete starts it; brought back, the one playing plays on | verified |
| The history | 50 edits, from the load, so a reload or a power cut starts it again. An edit that changes nothing is none, and a new edit clears redo | verified |

### Where each part lives

| | Lives in | Evidence |
|---|---|---|
| The songs, the setlists, the song loaded and the one waiting, the sections, playing and queued, the window, the bars, the drafts against the saves, the files' text | `u_song.lua`: a state table and a function per rule, each returning what leaves | verified |
| Reading and writing the files, the lamps and the phone's lists sent when they change | `u_song-lua.pd_lua`, the class `u_song-lua`: three inlets (the top row and the keys; the phone; `u_song.pd`'s own `put`, `put-song`, `seed-song`, `seed-section`, `bar`, `start`, `stop`, `load`, `flush` and `init`), six outlets (to `g_grid`, the phone, the state bus, `err`, a bang on `init`, the stop bus). Before a press, a key, go, a phone command, `start` or `stop` it sends `sync` on the state bus, so a part holding its put back (`c_steps`, up to 100 ms, [sequencer.md](sequencer.md)) puts it first, into the section still playing of the song still loaded | verified |
| The cords, the state bus's section policy, the transport and the STOP a silence sends, the draft's 2 s timer armed by the load, the `no-lua` guard | `u_song.pd` | verified |

## Traps

### A part restored must land in the section starting

⛔ A part may put back what it restores (*A contributor must put back what it restores*,
[state.md](state.md)), and that put arrives during the restore, re-entrantly. Sent before the
section changed, it would land in the section before.

**Fix:** a section starting is playing before its first restore leaves; the put then lands in it,
unchanged, and leaves nothing unsaved.

### The other drum engines played a section's last step from the next section's pattern

⛔ `c_steps` said `bar` in the first engine's tick, before that tick sent the other engines their step, so
the section starting was restored into engines 2 to 4 first, and they played the old section's last step
from the new one's pattern.

**Fix:** `c_steps-lua` holds `bar` until its step has gone to `c_melody` and the other engines.

### A section starting does too much in one instant for the audio buffer

⛔ Pd runs with a 6 ms buffer on the Organelle, and a section starting did all its restores in two
logical instants: 6 ms on the old section's last step and 21 ms on step 1, measured there (2026-12-04),
heard as a glitch at the change (Brendan, 2026-12-04).

**Fix:** what isn't held for step 1 goes 2 ms apart (*Bars and lengths*); what is must land on it, so it
is kept cheap: the melody lines read on the old section's last step and only started on step 1, an engine
no patch plays a few ms after it, `c_melody` working its key out again only when the key or mode changed,
`u_patches` assigning only the lines that changed, and no phone lists sent for step 1, which can't change
them.

### The draft must never be written before it is read

⛔ The draft's timer armed by a `loadbang` would write the load's defaults over the last session's
draft before the restore read it, as `u_state`'s flush would (*`u_state` must never write a file it
has not yet read*, [state.md](state.md)).

**Fix:** the load bang loads, then arms the timer, off one trigger, right to left.

### A section's tempo held knob 1 even when it changed nothing

⛔ `u_tempo` takes a section's tempo as it takes the phone's, holding knob 1 there; the load's
section 1 restored the tempo already in force and held a knob that was live.

**Fix:** `u_tempo` drops a restore of the tempo in force with a spigot; one that changes the tempo
holds the knob, as the phone's does.

### A section with another last step went on counting the old loop

⛔ The next step after a section started was the old global loop's position plus one in the new
loop: from a loop of 8 into one of 32, step 9.

**Fix:** a drums restore starts every loop again at step 1 on the next step.

### A Pd float is not the file's number

⛔ A part's atoms arrive as 32-bit floats: 0.1 is 0.100000001490116, and the file says 0.1, so a
part read back from the file and put back from Pd would never compare equal, and every song would
be unsaved after every load.

**Fix:** the store keeps each number as the file would write it.

### A name with a space is one atom only in memory

⛔ `[oscparse]` gives the phone's "verse 2" as one symbol, and pdlua keeps it one; written through a
`[text]` and read back, it would be two atoms.

**Fix:** the Lua face reads and writes the files, a name to the end of its line; nothing in Pd
re-parses a name.

## Design

### A store keyed by part, not a part holding its sections

Each part could hold every section's copy of itself and switch on a message; then every part would
know about songs, and copying, reordering or deleting a section would be a message to each. Keyed
by part on the `state` bus, the parts keep the shape they had under `u_state` (a put on change, a
restore taken and put back), and the song's structure is one file's.

### The section policy is `u_song`'s, not a third store in `u_state`

`u_state` owns when the auto and manual stores are written; the song is not one keyed line per part
but a list of sections, written whole, with a playing section, a queue and a saved copy to compare
with. It hears the same bus for the same reason `u_state` does: so a contributor needs no cord.

### The Lua face does the file I/O

As `u_map-lua` reads the map ([map.md](map.md)). A song is a list of sections of five parts,
hundreds of atoms each, and names with spaces; Lua builds and parses the text in one place, each
part's line kept against its atoms so only what changed is formatted again, and writes it whole
with a rename. The rules stay plain Lua with no I/O, tested without Pd.

### The draft is written as it changes, like the auto store

Every change marks the draft; a 2 s timer, armed by the load, writes it when marked, and the card
keeps a write within a second more ([state.md](state.md), *The card keeps a write within a
second*). At load the
draft is what plays, so a crash or a power cut comes back to where it was, unsaved if it differed
from the save; save and revert act against the saved file. A fresh load, with no song files, saves
the song it starts with, so it starts as saved.

### Section 1 starts at load

Not the section that was playing when the power went: a loaded song starts at its top, as one the
Organelle's keys load does.

### Stopped, a press is at once

A queue waits for a bar, and a stopped transport has none coming; so a press while stopped starts
its section at once, and STOP starts one already queued, which PLAY then plays.

### The blink is the clock's

The Launchpad flashes a pad itself, but at its own ≈118 BPM whatever the clock
(`~/Sites/!reference/novation-launchpad-pro-mk3.md`, *Lighting, two ways*). `g_grid` paints a
queued section full on the even beats of the grid's own `c_clock` and dark on the odd, a repaint a
beat already makes, so the blink keeps time with the music at no cost.

### A retired part is left out as a file loads

A part nothing puts any more stays in the song files saved before it went. `u_song` leaves it out as
a file loads (`R.RETIRED`), so nothing restores it, the song reads as saved, and the next write
drops the line. One so far: `programs`, each synth's program, `c_synth`'s from 2026-11-04 until
2026-11-28 (Brendan), when a saved patch had held its synth's program for three weeks and nothing
set the section's; restored after the sounds, it would have overruled the patches' own
(`test/gate/lua/u_song_test.lua`, `song-assert`).

### The auto keys before sections are read once

`c_steps` and `c_synth` still route `restore section-1-drums`, `synth` and `velocity` from
`u_state`'s auto file and put them as the section's, the drums' line as it came
([sequencer.md](sequencer.md), *One part of a section*); `u_state` then drops the old lines at its next
flush, since nothing puts them. So the pattern and the synth a rig had before sections become
section 1's at the first load after the update.

### Each song keeps its own draft

Loading a song while the one loaded has unsaved changes keeps them as that song's draft (Brendan,
2026-11-05): every song is held whole in memory, its draft and its saved copy, and the one left is
marked to be written, so its draft file has the changes within 2 s and a reload finds them. Holding
every song costs memory, not time: a load at the bar is a change of tables, with no file read on the
downbeat.

⛔ **A song lives in one place, its record**: its draft, its saved copy, its next section id and the
files it has still to write, whether it is loaded or not (2026-11-28). The store once kept the loaded
song's beside its record and put them back by hand at a load, a save and a revert; a missed put back
is a draft a power cut loses. `u_song_test.lua` checks the state holds none of a song, and
`song-assert` boots the songs run's files again to find the song left with its change.

### Song 1 keeps the one song's file names

`cut-it-song.txt` and its draft are song 1's, as they stand, so a state directory from before
several songs needs nothing done to it: with no index, the load reads them as song 1 and writes an
index beside them. Every other song's files are named for its id, and an id is never reused.

### A song's name is what it is called

Naming a song renames its draft and its save together, at once (judgment call, 2026-11-05): a name
is chosen on the songs tab, often for a song not loaded, and a rename that waited for a save would
leave every song named before a gig unsaved until each was loaded and saved. A section's name is
still part of the draft, as the song's sections are.

### A new song is one blank section

"section 1", with every setting as Cut It starts and no patches (Brendan, 2026-11-25: "A new song should have one
blank section with default settings and no voices"). It was a copy of the section playing, name and all (judgment
call, 2026-11-05), and the new song's list then read as the old song's. **Blank is what every part put before any
song loaded**, kept at the load: the store still knows nothing of what a part's key means, so no default is written
here twice, and a part added later is in a blank section from the day it puts at load. The patches are the one part
named, as 24 `-`, since a section with no line would be given the seed's ([patches.md](patches.md)).

**It joins the setlist chosen and loads** (Brendan, 2026-11-25): made and left off the setlist the
phone had up, not loaded, it looked like a tap that did nothing, and he took the song's unsaved changes for the
cause. Loading it costs nothing, since the song left keeps its draft (*Each song keeps its own draft*, above). A
full setlist doesn't take it, and the phone then shows all songs, where it is.

### An undo puts back only what the edit changed

Patterns and sounds aren't undone, yet they live in the same parts as what is: the bars' settings are atoms of
`c_steps`' and `u_tempo`'s parts. So an edit keeps what it could change as it was before and after, and an undo
puts back only where the two differ, over what is there now: a pattern changed since the edit stays. Putting
back the snapshot whole would take that pattern back too.

### Delete asks first

On the phone, **−** in all songs asks, naming the song, and sends one `delete` at its yes (judgment
call, 2026-11-05: asked twice in three seconds on TouchOSC's layout). Its files go with it, so the
phone asks; the store deletes at every `delete` it is sent, so a phone that sent two would delete
two songs.

### Stopped, a key loads at once

Nothing is playing to start after, so every key loads at once, as a section button starts its
section at once.

## Open

- ⬜ **Not played on the rig**: the top row's lamps and presses, a queue landing at the loop, a
  length handing over, the phone's save and revert, the phone's sections and naming them,
  and a power cut mid-session. `test/checklists/sections.md`, `cut-it/songs-and-sections`.
- ⬜ **Several songs, the keys and the next arrow have not been played on the rig**: a song
  loading on the downbeat, the arrow's blink, the phone's songs page. `test/checklists/songs.md`,
  `cut-it/songs-and-sections`.
- ⬜ **A setlist cannot be deleted**: new set adds one, and nothing takes one away but editing the
  index. `cut-it/songs-and-sections`.
- ⬜ **The bottom rows' other fourteen, off the performance page,** have nothing yet.
  `cut-it/songs-and-sections`.
- ⬜ **The cost on the Organelle is unmeasured**: a pdlua call for each tempo a knob-1 sweep puts,
  and the draft's text built every 2 s while it changes. `cut-it/songs-and-sections`.
