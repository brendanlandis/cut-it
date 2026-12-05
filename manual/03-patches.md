# Patches and their sound

## Starting a patch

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

## Moving a patch

Hold a patch's button in either column on the phone, then drag it up or down: the rows between close up, as sections do in
their list. Its sound, its color, its place, what it has in play and whether its knobs reset in this section all go with it.

## Presets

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

## DX7 voices on the FM-1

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

## Effects on a Pd instrument

A patch on sine, saw or square can hold **distortion** (drive and its type), **echo** (level, time and feedback) and
**reverb** (level and room). Each is off until you turn it up. Distortion and echo cost almost nothing. A reverb costs about
6% of the Organelle's CPU for as long as its level is up, even while stopped. A hardware synth's effects are its own.

## The patch's screen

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

{{instruments}}

{{factory}}
