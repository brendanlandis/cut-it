# Sections checklist

The current song's sections: the Launchpad's top row, which plays them, and the phone's songs page,
whose middle and right columns make, order, name and set them, and save and discard the song. `song-assert` proves
what a press restores, the queue at the loop, a length handing over, the lamps' colors, the program
changes and the files across a reload; `phone-assert` the phone's side. What
is left is music you can hear change on the downbeat, lamps you can see blink, and the SD card
across a real power cut.

**Before you start:**

- The drums audible through the PA, the FM-1 and the Streichfett on, and the phone showing Cut It.
- A song of at least two sections that sound different: on the phone's songs page, songs on the phone, tap **+**
  under the middle column, the sections, and **copy**; then on the drum page change the drum pattern while the new section plays
  (step 3 says how to play it), and on the songs page its tempo, with the plus or minus beside tempo.

14 steps. How to read one, and how to send a **Send** line: [the checklists' README](README.md). Why
each thing behaves as it does: [songs](../../ref/component/songs.md).

- [ ] **1. The top row at rest**
  - **Need:** Cut It loaded, the transport stopped, a song of two or three sections.
  - **Do:** Look at the Launchpad's top row.
  - **Pass if:** The third button from the left is bright green: section 1, playing. One button to its right per further section is dim green, and the buttons past the last section are dark. The second button, the right arrow, is dim white; the first, the left arrow, is dark. The small buttons under the pads are dark.

- [ ] **2. Stopped, a section starts at once**
  - **Need:** The transport stopped, section 1 playing.
  - **Do:** Press the fourth button of the top row, then press PLAY.
  - **Pass if:** The fourth button goes bright and the third dim at the press, and both arrows are lit. The phone's tempo changes to section 2's at once. PLAY plays section 2's drum pattern from its first step.

- [ ] **3. Playing, a press waits for the pattern to come round**
  - **Need:** Playing, section 2 playing, its global last step 16 or more.
  - **Do:** Press the third button mid-pattern, and listen.
  - **Pass if:** The third button blinks on the beat, full and dark, while section 2 plays on to the end of its pattern. On the pattern's step 1 section 1 takes over, its first step on that downbeat, and the third button goes solid and the fourth dim.

- [ ] **4. The arrows**
  - **Need:** Playing, section 1 playing, two sections or more.
  - **Do:** Press the second button, the right arrow, then wait for the pattern to come round; then press the first, the left arrow, and wait again.
  - **Pass if:** The right arrow queues section 2, blinking until the pattern comes round; the left arrow queues section 1 back the same way. Each arrow is dark when there is no section its way.

- [ ] **5. A length hands over by itself**
  - **Need:** Playing, two sections. On the phone's songs page, tap section 1 in the middle column and tap the plus beside length twice, to 2.
  - **Do:** Press the third button to queue section 1, and count its patterns.
  - **Pass if:** Section 1 plays its pattern twice and section 2 starts on the next step 1 by itself, with nothing pressed. Section 2, a loop, plays on until a button is pressed.

- [ ] **6. A change is unsaved**
  - **Need:** The phone on the songs page, nothing changed since the last save: no name in italics.
  - **Do:** On the drum page, turn on one step of the playing section's drum pattern. Then tap the **…** under the sections.
  - **Pass if:** The section's name goes into italics, and the song's in the left column, at once, and the menu's **save** and **discard changes** can be tapped. Turning the step off again sets both upright, and both menu items are gray.

- [ ] **7. Discard changes**
  - **Need:** A step turned on since the last save, its section's name in italics.
  - **Do:** Tap the **…** under the sections, then **discard changes**.
  - **Pass if:** The step goes off on the drum page and the drums play the saved pattern, at once; the italics go.

- [ ] **8. Save, and a reload**
  - **Need:** A change made, its section's name in italics.
  - **Do:** Tap the **…** under the sections, then **save**. Then load Cut It again from the Organelle menu.
  - **Pass if:** The italics go at the tap. After the reload the change is still there, its name upright.

- [ ] **9. A power cut keeps the draft**
  - **Need:** A change made since the last save, its section's name in italics.
  - **Do:** Wait five seconds, then pull the Organelle's power. Power it on and load Cut It.
  - **Pass if:** The change is there, section 1 playing, and its section's name in italics: it is still unsaved. Discard changes takes it back to the save.

- [ ] **10. The phone's sections**
  - **Need:** The songs page, songs on the phone, the phone showing it.
  - **Do:** In the middle column tap the second row, then **+** under the list and **copy**; hold the new row and drag it by its grip a row up; then the plus beside length, in the right column, twice. Then the **…** and **delete section**.
  - **Pass if:** The middle and right columns have no heading. Each row shows its number, its name and, flush right in gray, its length, loop or a number of bars; the section playing is named in green, with a green bar at its left. A tapped row lights. **copy** adds a copy after it, named after it, "section 2" giving "section 3", and selected; the drag moves it a row up, still selected; length reads loop, then 1, then 2, in the right column and on the row; **delete section** takes it away. The top row follows each change: as many lit buttons as sections.

- [ ] **11. Eight sections, and the top row scrolling**
  - **Need:** The songs page, the transport stopped.
  - **Do:** Tap **+** under the middle column, then **copy**, until there are eight sections. Scroll the list to its end and back. Then press the top row's right arrow seven times, a second apart.
  - **Pass if:** The list scrolls, and its last row comes clear of the buttons under it. On the top row each press starts the next section at once, and from the seventh the six buttons scroll one section at a time, the playing one always lit on the row, and on the phone its row named in green.

- [ ] **12. Naming a section**
  - **Need:** The songs page, a section selected in the middle column.
  - **Do:** Tap the **…** under the middle column, then **name**. Delete the name, type a new one with a capital, a space and a digit, and tap **Done**. Then do it again and tap **Cancel**.
  - **Pass if:** An alert reads section's name over a field holding the selected section's name. **Done** closes it, and the row and the right column's heading read the new name in lowercase. **Cancel** leaves the name as it was.

- [ ] **13. A section with no sequencer patch**
  - **Need:** Playing, two sections, each with a sequencer patch and a drum pattern, section 2 playing, nothing unsaved.
  - **Do:** Open the sequencer patch's setup page, its row's right button, and tap **remove patch** on the phone. On the songs page, tap **discard changes** in the sections' **…**. Tap **remove patch** again, then queue section 1 with its top-row button, and once it has come in, section 2. Last, on section 2, add a sequencer patch on an unused row and open its drum page.
  - **Pass if:** The drums stop at the removal, and the song is unsaved; discard changes brings the patch and the drums back, playing. After the second removal section 1 comes in with its drums on its first step, the downbeat played, and section 2 comes back with none, its first step silent too. The sequencer patch added back plays nothing and its drum page is empty, while the arrangement page's time signature, swing, drunk and last step are as they were.

- [ ] **14. Blank, copy and copy with changes**
  - **Need:** Playing, a section with a sequencer patch and a drum pattern, saved, playing and selected; then one more step turned on in its pattern, its name in italics.
  - **Do:** Tap **+** under the middle column, and **copy**; start the copy from the top row, then the first section again. Tap the first section's row, then **+** and **copy with changes**. Last, **+** and **blank**, and start it from the top row.
  - **Pass if:** The menu reads blank, copy and copy with changes. The copy, after the first and in italics, plays the saved pattern, without the step. Copy with changes adds a section after the first, playing, the extra step still on and nothing heard changing, while the first's name goes upright: back to its save. Blank adds one with no patches on either rail and no drums: it plays nothing, and loops.
