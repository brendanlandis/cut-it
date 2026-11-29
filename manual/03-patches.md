# Patches and their sound

## Starting a patch

Press an unused row's right button, or its + on the phone. The phone asks what the patch does, its **behavior**, and what
it plays on, its **instrument**, in two columns: draw a cord from one to the other, as in Pd, or tap one of each, then
**add patch**. Nothing is made until then, and what's dim can't be chosen. The patch's screen opens, and its middle tab is
where it can be named: until then it's named for its instrument, and keeps up with it when the instrument changes.
Patches are the section's: each section has its own, and a new section starts with a copy of the one it was made from.

| Behavior | Plays on | There can be |
|---|---|---|
| sequencer | A kit | Four, each its own pattern and kit |
| harmony | FM, strings, sine, saw or square | As many as there are rows |
| melody | FM, strings, sine, saw or square | As many as there are rows |
| keys | FM, strings, sine, saw or square | As many as there are rows |

The drums play a **kit**, sixteen samples, one a pad, chosen on the sequencer patch's instrument tab and kept with the song; a
new song plays `drums`. Each sequencer patch has its own pattern, page and kit, the same kit or another, and they all keep the
first one's time: its time signature, swing, drunkenness and last step, set on any of their pages. Choosing another changes each pad at its next hit, with no gap. Kits are folders of samples on the
Mac, sent to the Organelle over WiFi with `./tools/kits.py` (`samples/README.md`); the phone's list follows at once.

A section with no sequencer patch plays no drums. Removing a sequencer patch, or giving it another behavior, clears its
pattern in the section, so a sequencer patch added back starts from an empty one; discard changes brings the pattern back until you save.

Each harmony and melody patch has a place of its own, and a melody follows the chords of the harmony in the same place. A
new patch takes the first free place, so the first melody follows the first harmony, the second the second. Choosing a synth
another patch has asks first, since it can only play one part.

## Moving a patch

Hold a patch's button in either column on the phone, then drag it up or down: the rows between close up, as sections do in
their list. Its sound, its color, its place, what it has in play and whether its knobs reset in this section all go with it.

## Saved patches

A saved patch is a behavior on an instrument: the instrument's sound and how the behavior plays. Saved from a harmony
patch, it holds its chord lock, smooth, tension, home, style and bass; from a melody patch, its lock, fit, leap, notes,
length, echo, range, arrive and octave; from a sequencer patch, its kit and the kit's sound; from a keys patch, the sound
alone. None holds what the patch wrote (its chords, notes or pattern), nor swing, drunk or the time signature, which are
the song's.

- **Factory patches** are starting points, outside any song, a sound alone. Choosing one copies it into the song, with your
  behavior's knobs as they are, and the song depends on nothing after that. They're under **factory** in the name's
  dropdown.
- **Song patches** live with the song. The name's dropdown lists those on the patch's own instrument: its behavior's
  first, then other behaviors', each named under it. Choosing another behavior's brings its sound alone, as a new saved
  patch with your behavior's knobs as they are, as a factory patch does: its knobs are another behavior's.
- **Save to patch** makes what you hear what the saved patch holds. **Save as new** makes another.
- **A patch and its saved patch share one name.** Saving uses the patch's name, renaming the patch renames its saved
  patch, and tapping a saved patch names the patch after it. A name another saved patch has gets a `-2`.

A synth is only told what you've actually set, so the FM-1, taken up by a patch, keeps whatever sound it has until you
change something. Its own knobs still work, but Cut It can't see them, so they can't be saved.

## DX7 voices on the FM-1

An FM patch has two knobs past its effects, **dx7-bank** and **dx7-voice**: 32 banks of 32, the DX7's factory voices and
Yamaha's cartridges. Turn either and that voice is sent to the FM-1, whose screen shows its name. It lands in the FM-1's
voice 128, which Cut It keeps for this, so the other 127 stay as they are. An FM patch plays its program or a DX7 voice,
whichever you chose last, and a saved patch keeps whichever it is.

## Effects on a Pd instrument

A patch on sine, saw or square can hold **distortion** (drive and its type), **echo** (level, time and feedback) and
**reverb** (level and room). Each is off until you turn it up. Distortion and echo cost almost nothing. A reverb costs about
6% of the Organelle's CPU for as long as its level is up, even while stopped. A hardware synth's effects are its own.

## The patch's screen

Either of a patch's buttons on the phone opens its screen, and both stay lit while it's open. It has three tabs:

- **Behavior**, on the left: the behavior's page, as the left button opens it.
- **Patch**, in the middle: the patch's name, with the saved patches in a dropdown at its end, and on the right **save to
  patch** (the disk), **save as new** (the disk with a +) and **remove patch** (the trash can, which asks first).
- **Instrument**, on the right, titled with its name (on a sequencer patch, its kit's): every parameter as a knob, and
  **learn**.

Each tab's **i**, beside its name, shows what the Launchpad does on that tab's page, in place of the tab, until you tap it
again. The patch tab and the instrument tab share the sound page.

The behavior's tab and the instrument's, while you're on them, are dropdowns that change it: the behaviors that play on
the instrument and have room for another patch, and the instruments the behavior plays on (on a sequencer patch, the
kits). A patch keeps what it had on each one it leaves, so changing fm to sine and back again finds fm as you left it, and
a harmony or melody patch back on its old behavior finds its knobs as they were. That lasts as long as the patch, until
the Organelle starts again.

On the Launchpad, a patch's right button opens its sound: the first eight parameters as columns to tap; below, the
instrument's song patches; on the bottom row, eight notes to hear it with.

The kit's sound (each pad's volume, pitch and effects) is on the phone's drum page. Save to patch on a sequencer patch makes that
what it resets to, and what its saved patch brings back.

{{instruments}}

{{factory}}
