# Line check

**Before a set, at the rig, from the phone**: is every device there and talking to the next, and does
sound reach the PA? It judges cables, power and settings, never code. That is the development
checklists' work, so a step that fails here points at a connection rather than a bug.

Run it from the phone's line check: tap Setup, the Launchpad's bottom-left button, then test mode, on
the phone or the Launchpad's top row's second pad. No step presses a patch's button, because choosing a
page ends test mode and takes the line check away. When it's done, tap Setup again.

8 steps. How to read one: [the checklists' README](README.md). The cables and the signal flow:
[rig](../../ref/rig.md).

- [ ] **1. The phone and the Launchpad**
  - **Need:** Everything powered and cabled as in rig.md, Cut It loaded, the Cut It app open on the phone, Setup tapped, then test mode.
  - **Pass if:** This page reads test mode on, with no red no link bar over it. The Launchpad's top row of pads has its first two lit, green and blue. Test mode put a bordered box reading warn then u_net then test-mode-on on the OLED for about two seconds. Pass flashes as you tap it.
  - **Note:** The page coming up proves that Setup reached Cut It and that Cut It's heartbeat, test mode in it, reached the phone. Pass flashing is the Organelle answering the phone, so the link works both ways.

- [ ] **2. Every device on the roster**
  - **Do:** Press the Launchpad's top left pad, the green one.
  - **Pass if:** The OLED lists m_launchpad, m_nano and m_streich as here, m_fm1 as unchecked, and m_nanokey as never or here. About eight seconds later the roster goes, and the info bar over a blank screen is left.
  - **Note:** m_fm1 always reads unchecked: it sends nothing, so nothing can tell it is there, and step 5 listens for it instead. m_streich is the Streichfett, which answers when asked. m_nanokey is never asked, and reads here only once a key has been played: steps 5 and 6 play it. gone or never on the others names the cable to look at ([display](../../ref/component/display.md)).

- [ ] **3. The drums play through the PA**
  - **Need:** The mixer's channel 1 up, and the PA on, and a pattern in the song loaded.
  - **Do:** Press PLAY on the nanoKONTROL, listen for a bar, and press STOP.
  - **Pass if:** The PA plays the drums, and on the OLED's info bar one out meter jumps with each hit, out L, while the in meters and out R stay still.
  - **Note:** The drums are Cut It's own, played on the Organelle and out its left output, alone, to the mixer's channel 1 (Brendan, 2026-11-04; alone since 2026-11-14). The info bar's out meters are what Cut It sends out, after the volume knob, and the drums never reach the in meters, which is how out L tells itself apart. A hit that moves out L and is silent in the PA is the cable or the mixer, and one that moves nothing is its sample missing from the kit playing: the Mac sends the kits from cut-it-data within a minute of a change (`./tools/sync.py` by hand). A kit missing some pads plays the rest; with no kits at all, every pad is silent and nothing is drawn.

- [ ] **4. The mic**
  - **Need:** The SM58 in the Organelle's input; the mixer's channel 2 up.
  - **Do:** Sing or talk into the SM58.
  - **Pass if:** The PA plays your voice. On the info bar in L and out R move with it, out L stays still, and out R never reaches the end of its meter. Silent, every meter sits at 0.
  - **Note:** The mic goes in on the input's tip, and Cut It passes it straight to its right output with the synths, so it comes through the mixer's channel 2 and the drums have channel 1 to themselves (Brendan, 2026-11-14). Out L moving with the voice is an older Cut It; the voice on channel 1 with out R moving is the headphone split's two plugs swapped. A meter at its end is the voice clipping. A segment lit with the mic silent and the room quiet is its hiss, which should read 0: say so ([audio](../../ref/component/audio.md)).

- [ ] **5. The nanoKEY plays the FM-1 through the PA**
  - **Need:** The FM-1 on; the mixer's channels 3 and 4 up.
  - **Do:** Tap FM on this page, then play a few keys on the nanoKEY.
  - **Pass if:** FM lights on this page. The PA plays the FM-1 for each key, and not the Streichfett.
  - **Note:** FM and STRINGS choose what the nanoKEY plays, as a patch's page on fm or strings does, and take it off a Pd instrument the last page left it on, so the line check plays either synth without leaving test mode ([synths](../../ref/component/synths.md)). This hears the nanoKEY, the FM-1's USB link and its audio. A silent FM-1 can be its MIDI channel, on its GLO page, moved off ALL or 1 ([fm1](../../ref/device/fm1.md)).

- [ ] **6. The nanoKEY plays the Streichfett through the PA**
  - **Need:** The Streichfett on; the mixer's channels 5 and 6 up.
  - **Do:** Tap STRINGS on this page, then play a few keys on the nanoKEY.
  - **Pass if:** STRINGS lights on this page. The PA plays the Streichfett for each key, and not the FM-1.
  - **Note:** The choice stays where this step leaves it until FM or STRINGS is tapped again, or a patch's page on fm or strings is shown ([synths](../../ref/component/synths.md)).

- [ ] **7. PLAY and STOP**
  - **Do:** Press PLAY on the nanoKONTROL. After a bar, press STOP.
  - **Pass if:** On PLAY the aux LED goes green and the Launchpad stays on its two pads; on STOP the aux LED goes dark blue.

- [ ] **8. The phone where it sits for the set**
  - **Do:** Put the phone where it will be during the set and leave it there for a minute.
  - **Pass if:** This page still reads test mode on, and never shows the red no link bar.
  - **Note:** The link is UDP over WiFi; two seconds without a heartbeat reads no link ([phone](../../ref/device/phone.md)).
