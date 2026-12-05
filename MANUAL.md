# Cut It manual

<!-- Written by manual/build.py from manual/ and the instrument's own tables in Cut It/. Edit those, then run it. -->

- [The rig](#the-rig)
- [Songs and sections](#songs-and-sections)
- [Patches and their sound](#patches-and-their-sound)
- [Writing parts](#writing-parts)
- [In play](#in-play)
- [When something's wrong](#when-somethings-wrong)
- [Every control](#every-control)

## The rig

Five surfaces, each with one job. The same control does the same thing on every page, unless a page says otherwise.

| Surface | Its job |
|---|---|
| **Phone** | See and edit: lists, names, patches, detail. You need it to play a set. |
| **Launchpad** | Move and hit: color only, no words. |
| **nanoKONTROL** | What's in play in this section. The same on every page. |
| **Organelle** | The master: tempo, last step, track last step and rush on its knobs. Its keys load songs. Its screen says what just moved. An on/off foot pedal in its pedal jack is heard, but has no job yet. |
| **nanoKEY** | Notes, on whichever patch is on show. |

### A row is a patch

A section has up to eight patches, one a row, each with its own color on the Launchpad and another on the phone.

- The button on the **right** is the patch's setup: what instrument it plays, its name, and its sound.
- The button across from it on the **left** is what the patch does: a drum page, chords, a melody, or the nanoKEY.
- The phone has the same two columns down its sides: the left says what each patch does, the right its name. Pressing either device's button moves both.
- A dark row has no patch yet. Its right button starts one.
- On the phone either button opens the patch's screen, with three tabs, behavior, patch and instrument, and both stay
  lit while it's open (*The patch's screen*, in *Patches and their sound*).
- Pressing the lit button again goes back to the performance page; on the phone, the one for the tab on show.

### The pages

| Page | How you get there |
|---|---|
| Performance | PLAY brings it up, or the lit button again |
| A patch's behavior | Its left button |
| A patch's setup | Its right button |
| Songs and sections | Songs, under the phone's left column; again closes it |
| Diagnostics | Setup, on the Launchpad; Setup again closes it |

Save and discard changes are on the phone, in the sections' **…** menu on the songs and sections page. They cover the
whole song.

## Songs and sections

A song is any number of sections. A section holds its patches and their sounds, its patterns, its tempo, and what's in
play. The song holds its saved patches and each sampler's sound, which every section shares.

### Moving through a song

The Launchpad's top row is always the song's sections: back, forward, then six buttons that scroll with the one playing.

- Pressed while playing, a section starts when the pattern comes round. It blinks until then.
- Pressed while stopped, it starts at once.
- A section with cycles hands over to the next by itself. One without loops until you move on.

The nanoKONTROL's **REW** and **FF** are back and forward too.

### Moving on to the next song

On a song's last section, the forward arrow turns **blue**. Pressing it queues the setlist's next song for the next bar, and
the arrow blinks until it starts. Back takes it back.

- To blend, let the last section play and press blue when you're ready.
- To start from silence: STOP, press blue, which loads at once, then PLAY.

On the setlist's last song, or one that isn't in the setlist, the arrow is dark. The Organelle's keys do the same for any
song: key N is the Nth song of the setlist, next bar while playing and at once while stopped.

Or let it go on by itself: each song in a setlist but the last has an icon at its right edge on the phone. An arrow
down goes on to the next song when its last section's cycles are done; two bars wait for you. Tap it to flip it. A
last section that loops always waits.

### The songs and sections page

Songs, under the phone's left column, opens it, and lights up while it's open. **PLAY** and **STOP** are in the middle
of its top row. Three columns:

- **Songs:** the setlist's, numbered by Organelle key. The dropdown chooses another setlist, or all songs.
- **Sections:** the loaded song's. Green is playing, cyan is queued.
- **The section:** its time signature, last step, cycles, tempo, swing and drunkenness, and **reset knob positions**. Cycles is how
  many times it plays from its first step to its last before the next section starts; none loops. Drag a bar sideways,
  anywhere along it, to change its setting. The bars are the selected section's, so you can set one while another
  plays; it starts with what you set.

A song or section in italics has changes that aren't saved.

The arrows under the right column undo and redo what you've done on this page: names, order, adding and deleting
songs and sections, the setlists, and the section's bars. Patterns and sounds aren't undone. They go back as far as
the last time Cut It started.

Tap a song to load it. While playing, it's queued for the next bar, and loads there. The song lit is always the one loaded. Tap a
section to play it the same way. Tap the song loaded, or the section playing, to take back what's queued. The arrows
over the songs and over the sections step back and forward one at a time. Hold a song or a section, then drag it by
its grip to move it; a song takes its Organelle key with it.

Under the songs, **+** in a setlist offers a new song, then the songs that aren't in it; **−** takes the lit one
off. In all songs, **+** makes a new song and **−** deletes the lit one, after asking. **Rename** names it.

Under the sections, **+** adds one after the selected section: **blank**, with nothing in it; **copy**, the section as
it was saved; or **copy with changes**, the section as it stands, and it goes back to how it was saved; the new one
plays on if it was playing. Play around with a section until you like it, then copy it with changes. **Rename** names
the section. The **…** deletes it, and has **save**, which keeps the whole song as it is right now, every sound
included, and **discard changes**.

**Reset knob positions** is what happens to the knobs you've turned when a section starts, for each patch in each
section: a grid of the song's sections by its patches. Lit, that patch goes back to the sound that section saved for it.
Dark, its knobs stay where you left them. **All** sets every patch in every section; it shows a dash when they differ. A
new blank section resets every patch.

A new song has one blank section, section 1: no patches yet, and every setting as Cut It
starts. It joins the setlist and loads, at the next bar while playing.

## Patches and their sound

### Starting a patch

Press an unused row's right button, or its + on the phone. The phone asks what the patch does, its **behavior**, and what
it plays on, its **instrument**, in two columns: draw a cord from one to the other, as in Pd, or tap one of each, then
**add patch**. Nothing is made until then, and what's dim can't be chosen. The patch's screen opens, and its middle tab is
where it can be named: until then it's named for its instrument, and keeps up with it when the instrument changes.
Patches are the section's: each section has its own, and a new section starts with a copy of the one it was made from.

| Behavior | Plays on | Instances |
|---|---|---|
| sequencer (samples) | The sampler | Four, each its own pattern |
| sequencer (notes) | FM, strings, sine, saw or square | As many as there are rows |
| harmony | FM, strings, sine, saw or square | As many as there are rows |
| melody | FM, strings, sine, saw or square | As many as there are rows |
| keys | FM, strings, sine, saw or square | As many as there are rows |

A behavior and an instrument are each a **module**, and a patch uses an instance of each. An instance plays for one
patch at a time, so a module has room for as many patches as it has instances: the sampler four, each its own kit and
sound; FM and strings one, the synth itself; sine, saw and square as many as there are rows.

The **sampler** plays a **kit**, sixteen samples, one a pad, chosen on its patch's instrument tab and kept with the song; a
new song plays the first kit there is. Each sequencer (samples) patch has its own pattern, page and sampler, playing the same kit or another, and they all keep the
first one's time: its time signature, swing, drunkenness and last step, set on any of their pages. Choosing another changes each pad at its next hit, with no gap. Kits are folders of samples on the
Mac, in cut-it-data, sent to the Organelle over WiFi by the Mac within a minute of a change; the phone's list follows at once. A folder on the Mac's Desktop named `kit - <name>`, of up to sixteen samples, becomes a kit, laid out by type.

A section with no sequencer (samples) patch plays no samples. Removing a sequencer (samples) patch, or giving it another behavior, clears its
pattern in the section, so a sequencer (samples) patch added back starts from an empty one; discard changes brings the pattern back until you save.

Each harmony and melody patch has a place of its own, and a melody follows the chords of the harmony in the same place. A
new patch takes the first free place, so the first melody follows the first harmony, the second the second. A sequencer
(notes) patch has a place to itself, shared with no harmony or melody. Choosing a synth
another patch has asks first, since it can only play one part.

### Moving a patch

Hold a patch's button in either column on the phone, then drag it up or down: the rows between close up, as sections do in
their list. Its sound, its color, its place, what it has in play and whether its knobs reset in this section all go with it.

### Presets

Each tab of a patch's screen starts from a **preset** of its own kind, in its name's dropdown:

- An **instrument preset** is an instrument's sound; the sampler's is which kit it plays and its sound.
- A **behavior preset** is how the behavior plays: a harmony's chord lock, smooth, tension, home, style and bass; a
  melody's lock, fit, leap, notes, length, echo, range, arrive and octave; a sequencer (samples) patch's last steps, randomness, rnd
  pitch, mutes and solos. Keys and sequencer (notes) have none.
- A **patch preset** is both, a copy of its own.

None holds what the patch wrote (its chords, notes or pattern), nor swing, drunk or the time signature, which are the
song's.

- **Every song shares the same presets.** The factory's sounds are there from the start, as instrument presets.
- **A preset can have presets under it**, one level deep. Each is its own copy: changing one changes nothing above or
  below it. Delete one with presets under it and they move up, named after it: `606` and its `dry` become `606-dry`.
- **Save** makes what you hear what the preset holds. **Save as new** makes another, and asks whether it goes under the
  preset's own or on its own.
- **A patch and its patch preset share one name.** Saving uses the patch's name, renaming the patch renames its preset,
  and choosing a preset names the patch after it. A name another preset has gets a `-2`. The patch's dropdown lists
  its own behavior's first, then those of other behaviors on the same instrument, which bring their sound alone.
- **The patch tab's trash** asks whether to remove the patch from its row or delete its preset from every song.

A synth is only told what you've actually set, so the FM-1, taken up by a patch, keeps whatever sound it has until you
change something. Its own knobs still work, but Cut It can't see them, so they can't be saved.

### DX7 voices on the FM-1

An FM patch's instrument tab is its DX7 voice, in four tabs, laid out the DX7's way:

- **Voices**: the library, 36 banks of 32, in families down the left: the FM-1's own 128 first, numbered as its screen
  numbers them, then your saved instrument presets, then piano, electric piano and the rest, by their names. Tap a voice
  to play it. It lands in the FM-1's voice 128, which Cut It keeps for this, so the other 127 stay as they are.
- **Operators**: the algorithm, its carriers lit, and each operator's level, ratio, detune and envelope. Tap an operator
  for all of it, and drag its envelope by its points.
- **LFO & pitch**: the LFO and the pitch envelope.
- **Effects**: the FM-1's six, each one's name turning it on and off.

The header names the voice, its bank beside it and a * once you've changed it; its end opens the voices. What you change
is the patch's, and saved with it. An FM patch plays its program or a DX7 voice, whichever you chose last, and a preset
keeps whichever it is; change a setting while it's on a program and it plays that program's voice from then on.

### Effects on a Pd instrument

A patch on sine, saw or square can hold **distortion** (drive and its type), **echo** (level, time and feedback) and
**reverb** (level and room). Each is off until you turn it up. Distortion and echo cost almost nothing. A reverb costs about
6% of the Organelle's CPU for as long as its level is up, even while stopped. A hardware synth's effects are its own.

### The patch's screen

Either of a patch's buttons on the phone opens its screen, and both stay lit while it's open. It has three tabs:

- **Behavior**, on the left: the behavior's page, as the left button opens it.
- **Patch**, in the middle: its header alone.
- **Instrument**, on the right: every parameter as a knob, and **learn**; on the sampler, its pads
  (*Writing parts*); on an FM patch, its voice (*DX7 voices on the FM-1*).

Each tab's header is its preset's name, with its presets in a dropdown at its end, and on the right **save** (the disk),
**save as new** (the disk with a +) and **delete** (the trash can, which asks first).

Each tab's **i**, beside its name, shows what the Launchpad does on that tab's page, in place of the tab, until you tap it
again. The patch tab and the instrument tab share the sound page.

The behavior's tab and the instrument's, while you're on them, are dropdowns that change it: the behaviors that play on
the instrument and have room for another patch, and the instruments the behavior plays on (on the sampler, the kits it
can play). A patch keeps what it had on each one it leaves, so changing fm to sine and back again finds fm as you left it, and
a harmony or melody patch back on its old behavior finds its knobs as they were. That lasts as long as the patch, until
the Organelle starts again.

On the Launchpad, a patch's right button opens its sound: the first eight parameters as columns to tap; below, the
instrument's song patches; on the bottom row, eight notes to hear it with.

The sampler's sound (each pad's volume, pitch and effects) is on the phone's drum page. Save to patch on a sequencer (samples) patch makes that
what it resets to, and what its saved patch brings back. Saving the song makes every sampler's sound as it is what it resets to.

### Each instrument's parameters

| Instrument | Parameters |
|---|---|
| FM (FM-1) | program, filter, cutoff, resonance, reverb, delay, drive, chorus, phaser, filter-type, reverb-type, reverb-decay, delay-time, delay-feedback, drive-tone, drive-level, chorus-rate, chorus-depth, phaser-rate, phaser-depth, dx7-bank, dx7-voice |
| strings (Streichfett) | program, registration, octaves, release, crescendo, ensemble-type, ensemble, solo-tone, tremolo, split, solo-sustain, solo-attack, solo-decay, balance, fx-type, animate, phaser, reverb |
| sine | attack, release, bright, level, drive, echo, echo-time, reverb, echo-fb, room, drive-type |
| saw | attack, release, bright, level, drive, echo, echo-time, reverb, echo-fb, room, drive-type |
| square | attack, release, bright, level, drive, echo, echo-time, reverb, echo-fb, room, drive-type |

### Factory patches

| Instrument | Patches |
|---|---|
| sine | soft, bell |
| saw | pluck, pad, brass |
| square | hollow, reed |
| strings (Streichfett) | wide, thin, solo |
| FM (FM-1) | dry, wide, echo, dark |

## Writing parts

### Sequencer (samples)

The Launchpad's drum page: steps above, velocity and pads below. Press a pad to select its track and hear it.

**Phone**

Both tabs show the kit's sixteen pads, named after their samples, and the selected pad's settings on the right. While you
drag one, every pad shows its own value of it under its name.

- **The sampler's tab**, the instrument: tap a pad to hear it and select it. How it plays, volume, pitch, distortion, delay and
  reverb. **Trigger** plays the sample start to finish; **drag** holds it for as long as its steps run on, at the first
  one's velocity, or as long as you hold its pad; **staccato** cuts it partway through its step, at the length its
  slider sets, 90% at first.
- **The sequencer's tab**, the behavior: tap a pad to select it, silently. **M** and **S** under each pad mute and solo it. Last
  step or randomness, one at a time, and rnd pitch, for the selected pad. **Sync** sends every pad back to its step 1 when
  the loop next comes round to its own; **snap** does the same and makes every pad follow the loop's last step.

### Harmony

**Launchpad**

- **Top row:** the chords, in playing order. Hold one to hear it. While holding, play the nanoKEY to write it, or press roll
  to reroll just that one.
- **The seven rows below:** the rhythm, each chord lit where it starts. Hold a chord and tap a step to move it there. Longer
  rhythms show the part that's playing.
- **Upper bottom row, the small buttons under the pads:** on, roll chords, roll rhythm, bass only, modal or functional.

**Phone**

- **Chords tab:** key, mode, each chord's name, spelling and role, and the knobs. Hold a chord to hear it, and play the
  nanoKEY to write it; keep holding for a moment to pin or unpin it. Lock is how much the chords stay put from
  one loop to the next. Smooth favors chords near the last. Tension reaches for sourer ones. Home pulls toward the tonic.
- **Rhythm tab:** the same grid to drag on, with how many times through the last step it spans.

### Melody

**Launchpad**

- **Top four rows:** 32 steps. Tap one to turn it on or off.
- **Bottom four rows:** the mode's notes, low to high, with the tonic marked. The pad for the note playing lights up.
- **To set a pitch:** hold a step and press a note.
- **Upper bottom row, the small buttons under the pads:** on, roll, clear pins.

**Phone**

- **Notes tab:** the melody on a grid, to drag notes around.
- **Shape tab:** the on, roll and clear pins buttons, and the knobs. Leap is how far it jumps. Arrive is how often phrases
  land on a tension. Octave is how often a note jumps an octave.

A note or chord you edit by hand is **pinned**: rolls and drift leave it alone until you clear it.

### Sequencer (notes)

Notes written by hand on a piano roll, played as written: none of the melody's rolls or drift.

**Phone**

- **Behavior tab:** the piano roll, the keys down its left and each C named for its octave, a column a step.
- **To write a note:** tap an empty place. It's as long as the last note written.
- **To take one away:** tap it.
- **To move one:** drag it. **To make one longer or shorter:** drag its end.
- **To look around:** two fingers scroll either way and pinch to zoom either way; one finger on the keys scrolls up and
  down.
- **Bottom row:** clear, undo, redo, and last, how many steps the roll loops.

The roll is the section's: each section has its own.

### Keys

The nanoKEY plays the patch on show. A patch that does keys has nothing else: choose its instrument and play.

## In play

The performance page comes up when you press PLAY. It's where the nanoKONTROL lives. Its faders, knobs and buttons move
whatever this section has taken into play, on every page.

### Taking a control into play

1. Press **REC** on the nanoKONTROL, or **learn** on the phone's performance page.
2. Move the control you want, on the phone or the Launchpad.
3. Move the fader, knob or button that should move it.

That lasts for this section, and a new section copies the list. Tempo, rush, a drum track's volume, pitch and effects, and
any parameter on a patch's instrument tab work the same way. To take one back out, tap
its name on the phone's performance page. A button's name is on the button: hold it.

### What you see

**Launchpad:** each of the first eight columns is that group of the nanoKONTROL. It shows one control, a green-to-red bar
for its fader or a blue bar for its knob. With both in play, it shows whichever moved last.

**A control that's waiting** shows dimmer. When a section starts, each control holds the value it has, and ignores its
physical control until you've turned that to the value or through it. So nothing jumps.

Tapping a column sets its fader to that height, and the physical fader then has to catch up.

**The two bottom rows,** the small buttons under the pads, are the nanoKONTROL's sixteen buttons, which can't light themselves: dim off, bright on, in their
patches' colors. Pressing one does the same as its button.

**Phone:** the same eight groups, each naming its knob, fader and two buttons, and whose they are.

The nanoKONTROL's ninth group isn't used.

### What can be taken into play

Besides these, every parameter of a patch's instrument.

| Control | Part | Kind |
|---|---|---|
| tempo | master | value |
| rush | master | value |
| last-step | sequencer (samples) | value |
| track-last | sequencer (samples) | value |
| lock | harmony | value |
| smooth | harmony | value |
| tension | harmony | value |
| home | harmony | value |
| span | harmony | value |
| chords | harmony | value |
| on | harmony | toggle |
| bass | harmony | toggle |
| modal | harmony | toggle |
| roll | harmony | hit |
| rhythm | harmony | hit |
| lock | melody | value |
| fit | melody | value |
| leap | melody | value |
| notes | melody | value |
| length | melody | value |
| echo | melody | value |
| loop | melody | value |
| range | melody | value |
| arrive | melody | value |
| octave | melody | value |
| on | melody | toggle |
| roll | melody | hit |
| clear | melody | hit |
| room | sampler | value |
| damping | sampler | value |
| drunk | sequencer (samples) | value |
| swing | sequencer (samples) | value |
| vol | sampler | value |
| pitch | sampler | value |
| random | sequencer (samples) | value |
| drive | sampler | value |
| tone | sampler | value |
| dist | sampler | value |
| feedback | sampler | value |
| delay | sampler | value |
| send | sampler | value |

## When something's wrong

- **Launchpad's top-left corner button** is recover: a press stops everything. Pressed again quickly, it restarts Pd.
- **Setup, on the Launchpad,** opens the diagnostics: its top-left pad shows the diagnostic screen on the Organelle, and the
  one beside it, or test mode on the phone, turns test mode on, which puts the line check on the phone: a step at a time,
  Pass or Fail logging each on the Organelle, and FM and STRINGS choosing the synth the nanoKEY plays. Setup again, or
  any page, ends it.
- **A press on the phone** is sent again until the Organelle answers, so a dropped WiFi packet doesn't lose it, and it's
  only acted on once.
- **The phone says "no link"** when the Organelle's heartbeat stops. The instrument keeps playing without it. Coming back to
  the app reconnects it.
- **The phone says "not heard"** when a press got no answer from the Organelle, though its heartbeat still arrives. If
  it stays, the phone is blocking what the app sends: in the phone's Settings, Privacy & Security, Local Network, switch
  Cut It off and on, then quit the app and open it.
- **The aux LED** is green while running and blue while stopped, so a stopped instrument can't look like a dead one.
- **A warning or failure** draws on the Organelle's screen, on every page.

### Trying a whole voice on the FM-1

The diagnostics page has two amber pads, and the phone has two buttons, that each send the FM-1 a whole DX7 voice: a glassy
bell and a growling bass. Play the nanoKEY on an FM patch after each. Each lands in the FM-1's voice 128, the one Cut It
keeps for DX7 voices, and the FM-1 switches to it.

## Every control

Generated from the tables the instrument reads, so nothing can go unlisted.

### On every page

| Control | Does |
|---|---|
| Organelle knob 1 | tempo |
| Organelle knob 2 | the global last step |
| Organelle knob 3 | the selected track's last step |
| Organelle knob 4 | rush |
| nanoKONTROL PLAY | PLAY |
| nanoKONTROL STOP | STOP |
| nanoKONTROL LOOP | tap tempo |
| nanoKONTROL REC | arm: take a control into play |
| nanoKONTROL REW, Launchpad top row 1 | back a section |
| nanoKONTROL FF, Launchpad top row 2 | forward a section, or the next song |
| Launchpad top-left corner | recover |
| Launchpad Setup | the diagnostics page |
| Launchpad top row 3 to Launchpad top row 8 | the section it shows |
| Organelle key 1 to Organelle key 25 | that song of the setlist |
| Launchpad left column, row 1 to Launchpad left column, row 8 | that row's behavior |
| Launchpad right column, row 1 to Launchpad right column, row 8 | that row's setup |
| nanoKONTROL fader 1 to nanoKONTROL lower button 8 | whatever this section has in play |

### On the performance page

| Control | Does |
|---|---|
| Launchpad's pads | tap a column to set its fader |
| Launchpad upper bottom row 1 to Launchpad lower bottom row 8 | whatever this section has in play |

### On the drum page

| Control | Does |
|---|---|
| Launchpad pad, row 8, column 1 to Launchpad pad, row 1, column 8 | the drum page |

### On the harmony page

| Control | Does |
|---|---|
| Launchpad's pads | chords on the top row, the rhythm below |
| Launchpad upper bottom row 1 | on |
| Launchpad upper bottom row 2 | roll chords |
| Launchpad upper bottom row 3 | roll the rhythm |
| Launchpad upper bottom row 4 | bass only |
| Launchpad upper bottom row 5 | modal or functional |

### On the melody page

| Control | Does |
|---|---|
| Launchpad's pads | 32 steps above, the mode's notes below |
| Launchpad upper bottom row 1 | on |
| Launchpad upper bottom row 2 | roll the melody |
| Launchpad upper bottom row 3 | clear pins |

### On a patch's setup page

| Control | Does |
|---|---|
| Launchpad's pads | parameters above, saved patches on row 2, notes on row 1 |

### On the diagnostics page

| Control | Does |
|---|---|
| Launchpad pad, row 8, column 1 | the diagnostic screen |
| Launchpad pad, row 8, column 2 | test mode |
| Launchpad pad, row 8, column 3 | instrument vox1 |
| Launchpad pad, row 8, column 4 | instrument vox2 |
