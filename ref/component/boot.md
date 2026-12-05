<!-- schema: component -->
# Boot and wiring

**Files:** `Cut It/u_init.pd`, `Cut It/wire.sh`, `Cut It/recover.sh`, `Cut It/main.pd`, `Cut It/main-dev.pd`, `Cut It/u_root.pd`, `Cut It/u_mother-stub.pd` · **Gate:** `test/gate/init-assert.sh`, `test/gate/recover-assert.sh` · **Checklist:** `test/checklists/display.md`, `test/checklists/recover.md`

## What it is

**`u_init` owns the ordered startup, and it owns it because `loadbang` fires before the ALSA
connections exist.** Everything here is one timed sequence in one file rather than a pile of `[del]`
objects scattered through the patch — **`u_init` decides WHEN, and the file at the other end of the
wire decides WHAT.** That is why the two things it triggers are cords rather than sends: the seam is
worth being able to see, and a send would make it invisible.

Two entry points instantiate `u_root` and nothing else. `main.pd` is what `mother.pd` loads by name
on the device; `main-dev.pd` is the Mac's, and adds `u_mother-stub`. **Six creation arguments are
the only thing they are allowed to disagree about**, and only two of them actually do.

`wire.sh` is the ALSA half — every `aconnect` in the rig, run once per load through `[shell]`. It
also **undoes mother's own autoconnect**, which is not ours and is actively wrong.

## Facts

### The stage sequence

| ~Time | Stage | What happens | Evidence | Item |
|-------|-------|--------------|----------|------|
| 0 ms | `modal booting` | `midiInGate 0` and `midiOutGate 0` — mother's MIDI mapping off | verified | — |
| 1500 ms | `modal wiring` | **then** `wire.sh` runs through `[shell]` — the screen says what is about to be attempted | verified | — |
| 2000 ms | | `midiInGate 0` and `midiOutGate 0` **again** — the second send is the one that works | verified | — |
| 3000 ms | `modal launchpad` | **Outlet 1** bangs `m_launchpad`, which enters Programmer Mode | verified | — |
| 3500 ms | | **Outlet 2** bangs `u_state` — restore the saved state, and it fires FIRST of the three at this stage | verified | — |
| 3500 ms | | … and, through a trigger in `u_root`, `u_song` after it: the song's files read and section 1 started, after `u_state`'s restore so the auto keys from before sections are read first ([songs.md](songs.md)) | unknown | — |
| 3500 ms | `modal-off` | home comes back, the info bar over a blank screen: nothing at rest says the boot is done but the modal going (2026-11-04, [display.md](display.md)) | verified | — |
| 4000 ms | | `u_present`'s settle expires — the presence tick starts and every registered device is polled from here on | verified | 271 |

⚠️ **Both gates go out twice, not just `midiInGate`.** One message box feeds both sends and is
banged at `loadbang` and again at 2000 ms, so the second copy of each is what survives mother's own
push. Asserted by [test/gate/init-assert.sh](../../test/gate/init-assert.sh).

**Each stage reports to `disp` as it is REACHED.** Nothing here is acknowledged by any device, so a
stage name on screen means the sequence got that far — not that the hardware answered. **A boot stuck
on one name still tells you where to look.**

⚠️ **The stage timings are guesses with evidence, not measurements.** `loadbang` fires before ALSA
is up and init SysEx sent on `loadbang` goes nowhere, so every stage sits behind a delay chosen to
clear that — **1500 ms is enough** (item 266). **If the Launchpad ever comes up unlit, lengthen the
second delay before suspecting the SysEx.**

⛔ **One number outside this file is coupled to this sequence** — `u_present`'s 4000 settle.
Change a stage timing and it changes with it. `u_tempo`'s 4000 was the other, the footer's hand-over
from the ready line to the BPM, and went with the footer (2026-11-04).

⚠️ **`u_present`'s settle exists because of a GATE, not because of the hardware.** Started at
`loadbang` its first re-wire lands inside `init-assert.sh`'s 8.6 s window, and that gate requires
**exactly one** `wire.sh` — so it would go red for a reason with nothing to do with what it tests.
Past the last stage is also simply correct: nothing should be declared missing while the boot
sequence is still bringing it up. See [presence.md](presence.md).

### The ALSA wiring

<!-- check: sh-aconnect "Cut It/wire.sh" connect -->

| From | To | Carries | Evidence | Item |
|------|----|---------|----------|------|
| `Launchpad Pro MK3:0` | `Pure Data:0` | Pads and CCs in, Pd channels 1–16 | verified | — |
| `Launchpad Pro MK3:2` | `Pure Data:0` | The layout announcement a tap on Setup makes, beside port 0 on Midi-In 1 ([launchpad.md](../device/launchpad.md)) | unknown | — |
| `Pure Data:4` | `Launchpad Pro MK3:0` | LEDs and SysEx out | verified | — |
| `nanoKONTROL:0` | `Pure Data:1` | Faders, knobs, transport, Pd channels 17–32 | verified | — |
| `Pure Data:5` | `nanoKONTROL:0` | The device inquiry, and nothing else | verified | 274 |
| `Streichfett:0` | `Pure Data:2` | Its replies and its panel, Pd channels 33–48: `m_streich`'s `c_devid 62` reads its identity reply, and nothing reads its panel | unknown | — |
| `Pure Data:6` | `Streichfett:0` | `m_streich`'s notes, panic's All Notes Off and the identity request, out to the Streichfett | unknown | — |
| `Pure Data:7` | `FM-1:0` | Notes, program changes and its effects' CCs out to the FM-1, Pd channels 49 and 50 ([fm1.md](../device/fm1.md)) | verified | — |
| `nanoKEY:0` | `Pure Data:3` | Its keys, Pd channels 49–64, to `m_nanokey`: Midi-In 4 is the nanoKEY's alone, the FM-1's own keys left unwired | verified | — |

**The port map, from `/home/music/.pdsettings` — four in, four out:**

| Pd ALSA port | Is | Pd channels | Evidence | Item |
|--------------|-----|-------------|----------|------|
| `Pure Data:0`–`:3` | Midi-In 1–4 | 1–16, 17–32, 33–48, 49–64 | verified | — |
| `Pure Data:4`–`:7` | Midi-Out 1–4 | — | verified | — |

**Slot *n* gets channels (n−1)×16+1 upward.** That is where every `m_` layer's channel-block argument
comes from.

⚠️ **Pd's port 3 is the Waldorf Streichfett's** — `Pure Data:2` in, channels 33–48, and `Pure Data:6`
out — since 2026-11-04; it was the SP-404's until the 404 left the rig (Brendan, 2026-11-04). The
nanoKEY came in with it and shares Midi-In 4. **`m_streich` is the one file that sends there**: the
nanoKEY's keys through `c_synth`, panic's All Notes Off and the identity request
([streichfett.md](../device/streichfett.md)). `tempo-assert` holds the clock and the STOPs off its
port, `debug-assert` the debug patch's keys, and `nano-assert` and `synths-assert` that nothing
plays from channel 33.

### Undoing mother's autoconnect

<!-- check: sh-aconnect "Cut It/wire.sh" disconnect -->

| From | To | Evidence | Item |
|------|----|----------|------|
| `nanoKONTROL:0` | `Pure Data:0` | verified | — |
| `Streichfett:0` | `Pure Data:0` | ✅ needed: after the reboot of 2026-11-04 the Streichfett was the lowest client and sat on Midi-In 1, the Launchpad's channel block | — |
| `nanoKEY:0` | `Pure Data:0` | unknown | — |
| `FM-1:0` | `Pure Data:0` | unknown | — |
| `Arturia BeatStep:0` | `Pure Data:0` | unknown: on the hub since 2026-11-28, in no role yet | — |

mother's autoconnect wires whichever device enumerates lowest to Pd's Midi-In 1
(`~/Sites/!reference/critter-guitari-organelle-1.md`, *mother's autoconnect*), so this list undoes it
for every device that is not the Launchpad. See *Traps*.

### The creation arguments

`u_root` takes six, and `main.pd` passes `17 1 /sdcard/cut-it-state 33 49 9001`:

| # | Is | Device | Mac | Evidence | Item |
|---|----|--------|-----|----------|------|
| 1 | The Pd channel the nanoKONTROL's own channel 1 lands on | `17` | whatever slot it fills | verified | — |
| 2 | The same for the Launchpad | `1` | `1` | verified | — |
| 3 | `u_state`'s **data directory**, absolute, no trailing slash | `/sdcard/cut-it-state` | `/tmp` | verified | — |
| 4 | The same for the Streichfett, the SP-404's until it left the rig (2026-11-04) | `33` | `33` | unknown | — |
| 5 | The same for the FM-1, and the first channel of the nanoKEY's port, the same number | `49` | `49` | verified | — |
| 6 | `u_net`'s inbound UDP port | `9001` | `9002` | verified | 307 |

⚠️ **Argument 3 is a real platform difference** — there is no `/sdcard` on a Mac. **Argument 6
differs for contention, not platform** — `main-dev.pd` is open in Pd while a gate loads it again,
and one machine can hold a UDP port once; see [phone.md](../device/phone.md). Set the Mac's MIDI
inputs in the same order (Launchpad first, nano second) and the other four are identical, which is
the point of numbering them that way round.

### `u_mother-stub`

| | Evidence | Item |
|---|----------|------|
| Impersonates `mother.pd` off-device **and** is the dev panel — screen, knobs, encoder, volume and keys, laid out like the device and rendered inline on `main-dev.pd` by graph-on-parent | verified | — |
| Supplies `knob1`–`knob4`, `vol`, `notes`, `aux`, `enc`, `encbut`, and previews `screenLine1`–`5` and `oscOut` | verified | — |
| **No cords** — every control binds by its iemgui send name | verified | — |
| Shows *what* is drawn, not *where*. Pixel-accurate OLED rendering is out of scope | verified | — |
| Mac only. The device never loads `main-dev.pd` | verified | — |

## Traps

Each is a claim and its fix. How any of them was found is in the git history.

### mother's autoconnect puts the wrong device on the Launchpad's channel block

⛔ mother wires the lowest-numbered MIDI client to Pd's Midi-In 1, and which device that is moves
from boot to boot (Reference, *mother's autoconnect, and ALSA numbers that move*). When the
nanoKONTROL lands there, it is on `m_launchpad`'s channel block: one fader move publishes **both
`slider-1` and a phantom `lp-cc-1`** to `param`, and both draw a row. `m_launchpad`'s channel test is
correct and powerless, since both devices really are channel 1.

**Fix:** `aconnect -d` at the ALSA level, in `wire.sh`, for **every device that is not the
Launchpad** — undoing only the ones seen so far would leave a hole the next reboot could walk
through. It costs no extra fork: `wire.sh` already runs once per load.

⚠️ **Invisible on the Mac**, which has explicit device slots and no mother.

### Shutting mother's own MIDI off is the FIRST thing, and it takes two sends

⛔ mother's OMNI CC mapping collides head-on with the nanoKONTROL, and mother's MIDI **out** echoes
the Organelle's keys and knobs to every port, the Launchpad's included. Both are in
Reference (`~/Sites/!reference/critter-guitari-organelle-1.md`) — what belongs here is only the **when**: `midiInGate 0` and
`midiOutGate 0` at `loadbang`, then `midiInGate 0` **again at 2 s**, because the mother binary pushes
its own `1` over OSC about half a second in and silently overwrites the first send.

**Fix:** both stages, and do not remove the `loadbang` copy — it costs nothing and closes the window
in between.

### `u_init`'s restore outlet sits right of the Launchpad's

An abstraction's outlets are numbered by x position, not creation order (`~/Sites/!reference/pure-data.md`).
Placing the restore outlet left of x=900 would silently have made it outlet 1 and sent the Launchpad
init to `u_state`.

**Fix:** place a new outlet by where it must appear in the order, not by where there is room.

### Positional creation arguments cannot be skipped, and Pd does not warn

⛔ Every position has to be passed, even one a device has left: omitting argument 4 would silently
deliver the FM-1's channel as arg 4. **Pd does not warn about a missing or extra creation argument at all**, 0.49 or
0.57, so a clean syntax check proves nothing about arity.

**Fix:** pass every position, even the unused ones, and say in the comment that it is unused.

### `[shell]` exists only on the Organelle

⚠️ `mac-stubs/shell.pd` stands in during the local syntax check and is **never deployed**. Nothing
`wire.sh` or `state-dir.sh` does happens on the Mac.

⛔ **A file named `shell.pd` reaching the patch folder SHADOWS the real external**, and every
`aconnect` silently stops happening. `[shell]` is an external rather than a built-in class, so unlike
`ctlin` it resolves from the search path and any file of that name simply wins.
`test/gate/init-assert.sh` exploits that deliberately — it copies `test/stubs/t_shell.pd` over
`shell.pd` **inside its scratch copy** — and the stub keeps the `t_` name in the repo precisely so no
plausible accident deploys it.

### The `.sh` scripts: invoked once on the Mac, checked on the device

**Five of the six run once per patch load through `[shell]`, never per event**, and that much is
asserted: `test/gate/init-assert.sh` swaps in a counting stub and requires exactly one invocation of
each. What they **do** can only happen on the device, where all but two cases were checked by hand
on 2026-11-02; the open cases are in `Open` below.

| Script | Asserted on the Mac | On the device |
|--------|---------------------|---------------|
| `wire.sh` | Invoked once, **inside** the `modal wiring` stage. Its `aconnect` lines are also statically parsed against the two tables above | `wire.sh: 9 connections`: all four devices wired in and out, plus ALSA's own announce link — the SP-404 among them, two links that went with it on 2026-11-04 |
| `state-dir.sh` | Invoked once. The gates work around it by hand-creating the files — see [state.md](state.md) | Run against a real save, all three files byte for byte unchanged; at load it touched them and left their contents. The card read back `commit=1` after a load (2026-11-24, [state.md](state.md)) |
| `logroll.sh` | Invoked once | At load it stamped the session's `BOOT` line and carried the previous session's six lines into the durable log |
| `phone-ip.sh` | Invoked once, with the fallback address as its argument | On house wifi it printed the fallback. On the Organelle's own access point: not yet checked |
| `codec-gain.sh` | Invoked once, at `u_root`'s `loadbang` | From the factory's values (170/127/12) set by hand, a Cut It load left the chip at `PCM` 192 and `Headphone` 105 (2026-11-03): the order a power-on gives. What it sets: [audio.md](audio.md) |
| `recover.sh` | ⛔ **Not at load, and that is the point.** Never invoked during a boot, which is what keeps `init-assert`'s one-of-each check green. Item 300 | — |

⛔ **`recover.sh` is the one that forks on an EVENT**, and it bends Phase 4's rule deliberately — the
same terms as `u_present`'s trailing fork. It is rare, user-initiated, bounded at exactly one per
gesture by `u_map`'s `[del 2000]`, and it **ends the patch**: nothing can cascade behind a command
whose effect is to kill the process that ran it. It is the second tier of `panic` —
[map.md](map.md) has the control, [launchpad.md](../device/launchpad.md) has the button.

⚠️ **Each of them echoes exactly one summary line, and that is why** — a silent run is
indistinguishable from a missing script, and the echo is the only thing a checklist step could judge.

### Every `aconnect` is allowed to fail

⚠️ Each line carries `2>/dev/null || true`. A device that is not plugged in must not stop the ones
that are, and **must not stop the boot** — `u_init` reports progress either way and cannot tell from
here which devices answered.

⚠️ **A patch load also DROPS Pd's aconnect links**, so anything launched from the Organelle menu that
needs MIDI out must re-wire its own output.

## Design

### `u_init` owns WHEN; the other file owns WHAT

The Launchpad init and the state restore are **cords out of `u_init`**, not sends. Programmer Mode
and the safe exit live in `m_launchpad`; what lives here is the order. Putting a
`[del]` inside `u_state` instead would mean two files owning the same sequence and neither one saying
so.

⚠️ **The stage timings are already coupled to `u_present`'s 4000 settle.** Duplicating one of them
into a second file is exactly how that coupling gets broken silently.

### The restore fires at the last stage, and first among the three

~3.5 s is **the earliest moment every `m_` layer and `u_map` exist to receive what comes back** —
earlier and a restore would publish into nothing. It fires before `modal-off`, so the screen settles
*after* the state does rather than during it.

### Connect by NAME, never by client number

ALSA client numbers move across boots and replugs — see [presence.md](presence.md), item 287. Every
line in `wire.sh` names the device.

### The two entry points share everything but six arguments

`main.pd` and `main-dev.pd` both instantiate `u_root` and nothing else, **which is what stops them
drifting**. `main.pd` stays thin on purpose: it is the file `mother.pd` loads by name, and it is the
one nobody opens.

### Off-device development is the default

Open `main-dev.pd` in Pd 0.57 and the whole instrument is there. **Reach for the hardware when the
thing you are testing is the hardware** — a gate can pass on the Mac twice and still ship bugs the
device finds in minutes.

### `wire.sh` reports what connected

The last line counts the live connections and echoes them, for the run-it-by-hand console. It is the
only way to know from the patch side whether anything answered.

## Open

**Detecting a device that failed to wire, and recovering a replug, are both
[presence.md](presence.md)'s** — every detectable device is polled from 4 s onward and reports on
`err` when it goes missing, and one bounded `wire.sh` recovery serves the whole rig. Re-running it
also undoes the phantom-control case, where a device enumerating late lands on another device's
channel block. What is still unverified about that lives on its own page rather than here.

- ⬜ **`phone-ip.sh` on the Organelle's own access point is unchecked**: the case where it reads the
  phone's address from the AP's lease file. The other load-time scripts were checked on the device on
  2026-11-02 and 2026-11-03 (the table above). Filed as a loosie, `cut-it/inbox`.
  ⚠️ **`recover.sh` is the exception and is covered**: its two OSC commands are statically linted,
  and holding CC 90 on the rig is [the recover checklist](../../test/checklists/recover.md)'s step 3.
