<!-- schema: freeform -->
# The Organelle as a computer

**How Cut It lives on the Organelle: where it keeps its data, how it is measured and deployed.** What
the Organelle *is* as a computer — SSH, paths, the read-only filesystem, how Pd launches, the clock,
the boot hang with a Launchpad attached, wifi — is in Reference: `critter-guitari-organelle-s2`, the
Organelle S2 Cut It runs on since November 2026, and for what was learned on the Organelle 1 before
it, `critter-guitari-organelle-1`. The *boxes and cables* are on [rig.md](rig.md);
the Organelle's own **control surface** — panel, OLED, aux LED — is on
[device/organelle.md](device/organelle.md).

## Signal flow

**On [rig.md](rig.md)** — MIDI, audio and power, plus the gear list and the cabling. The ALSA wiring
and the channel blocks are on [component/boot.md](component/boot.md).

⛔ **Loading any patch drops Pd's ALSA connections** (Reference, item 228): `/loadPatch` replaces the Pd
process outright, so re-wiring is not optional (item 252). ✅ **This is why `u_init` runs `wire.sh`** —
Cut It re-wires itself every load and so never notices. ⚠️ **Any patch that is not Cut It must make its
own `aconnect` call**, or it measures silence (item 225).

`.pdsettings` — the `midiapi: 1` and 4-in/4-out configuration the whole MIDI topology depends on —
is `/home/music/.pdsettings` on the S2, backed up in [device/s2/](../device/s2/) beside the factory's
`pdsettings.orig`.

## The device itself

Cut It's own places on the device (the rest of the layout is in Reference):

| | |
|---|---|
| User patches | `/sdcard/Patches/!/` — **It holds `Cut It` and nothing else.** Anything you might reach for *instead* of playing goes in `! debug` — see [component/debug.md](component/debug.md) |
| **Instrument data** | **`/sdcard/cut-it-state/`** — what `u_state` writes. Not config, not deployed |
| Error log | `/sdcard/cut-it-err.log` (rolled) and `.cur` (running session) |
| Wifi credentials | `/sdcard/wifi.txt` — **never copy into the repo** |

**`tools/dsp.sh` sends its datagram itself**, from Python (see Reference for why it is never `nc`).
Nothing needs to be typed by hand.

### Durable device state — three things live outside the patch folder

**`/sdcard` survives a power cycle and `/tmp` does not** (Reference, *Paths and storage*). Everything the
instrument writes for itself is therefore on `/sdcard`, deliberately *outside*
`/sdcard/Patches/!/Cut It/`, so that `./tools/deploy.sh`, `./tools/deploy.sh --clean` and a power cycle cannot
touch any of it:

| | Written by | Read back with |
|---|---|---|
| `/sdcard/cut-it-state/` | `u_state`, on a flush or a commit | `tools/sync.py`, into cut-it-data ([data.md](component/data.md)); `tools/fetch-state.sh` prints it |
| `/sdcard/cut-it-err.log` / `.cur` | `u_err`, on a 2 s dirty flag | `tools/fetch-errors.sh` |
| `/sdcard/wifi.txt`, `/sdcard/ap.txt` | the System menu | — |

⚠️ **A relative `[text write]` mutates the deployed patch immediately**, because `/tmp/patch` is a
symlink to the patch folder and Pd's working directory (Reference, item 140). So `u_state` writes
absolute paths, which is also why it needs no Save at all.

### Measuring the running patch

CPU, load and UDP datagram rate, **without disturbing what is running**. Reads `/proc` rather than
using `top` (the `pgrep -ox pd` caution is in Reference):

```sh
ssh music@192.168.1.15 '
  P=$(pgrep -ox pd)
  col() { awk "/^Udp:/{ if(h==\"\"){h=1; for(i=1;i<=NF;i++) if(\$i==\"OutDatagrams\") c=i; next} print \$c }" /proc/net/snmp; }
  T1=$(awk "{print \$14+\$15}" /proc/$P/stat); C1=$(awk "/^cpu /{print \$2+\$3+\$4+\$5+\$6+\$7+\$8}" /proc/stat); U1=$(col)
  sleep 5
  T2=$(awk "{print \$14+\$15}" /proc/$P/stat); C2=$(awk "/^cpu /{print \$2+\$3+\$4+\$5+\$6+\$7+\$8}" /proc/stat); U2=$(col)
  N=$(grep -c "^cpu[0-9]" /proc/stat)
  awk -v a=$T1 -v b=$T2 -v c=$C1 -v d=$C2 -v n=$N "BEGIN{printf \"pd CPU: %.1f %% of one core\n\", 100*n*(b-a)/(d-c)}"
  echo "UDP out:  $(( (U2-U1)/5 )) datagrams/sec"
  echo "load:     $(cat /proc/loadavg)"
  aconnect -l | grep -c "Connecting To"
'
```

**The baselines to compare against**, all on the deployed and idle patch:

| | CPU | UDP out |
|---|---|---|
| Phase 3 — home frame only | 8.2 % | 110/s |
| Phase 4 — multi-parameter display | 5.3 % | 117/s |
| Phase 5 — clock on two MIDI ports | **10.2 %** | 117/s |
| Phase 6 — Launchpad grid | **11.7–12.0 %** | 120/s |
| Phase 7 — phone status link | **11.7 %** | **122–126/s** |
| Phase 8 — the data store | 10.4–10.7 % | 115–116/s | ⚠️ **not comparable** — see below |
| 2026-11-05 — drums in Pd, the synths, the phone's pages, the info bar | **15.0–15.2 %** | 60–61/s |
| 2026-11-19 — the same patch on the **S2**, 11 ALSA links (five USB devices and ttymidi) | **7.0–7.6 %**; 8.8 % playing | 97/s |

**CPU is a share of one core.** Pd's DSP runs on one, so on the S2 (four Cortex-A72 cores at
1.8 GHz) the share of the whole machine that `/proc/stat`'s total line gives is multiplied by four
(`tools/display-cpu.sh` does it); the Organelle 1 has one core, so its rows needed nothing. The
Organelle 1 played at 39–44 % of its one 996 MHz core; the S2 plays the same patch at under 9 %
of one of its four.

The datagram rate was the display alone and flat from Phase 3 to 6. **The Phase 5 CPU jump is the
clock, and it is DSP cost, not MIDI cost** — toggling DSP off drops `pd` to under 5 % while the
MIDI rate leaves it unchanged; see [component/tempo.md](component/tempo.md). Two extra `c_clock`
instances cost only 0.4 points. Items 21, 37 and 75.

⚠️ **Phase 8's row is LOWER than Phase 7's, and that is not evidence `u_state` is free.** The rig
was in a different state — **4 ALSA links rather than 5**, so a controller was unplugged, and the
phone was not up. It bounds the cost as small and nothing more. Item 156. **Compare rows only when
the rig matches**; that is the whole reason each row names its phase rather than a date.

**The 2026-11-05 row** is the full rig of that day, idle and stopped: Launchpad, nanoKONTROL,
Streichfett, nanoKEY and the Volca's interface wired (11 ALSA links), the phone connected, the drum kit
(sixteen voices, switched off while silent), `c_synth`, eight pages, and mother's info bar on. UDP out
halved because the phone no longer mirrors the OLED. The four and a half points over Phase 7 are
the whole of that day's growth, not measured piece by piece.

**Phase 7 is the first phase to move the UDP number**, and by a knowable amount: heartbeat 2/s,
repeated alert state 2/s, and the late-join repeat 1/s. ✅ **`u_net` costs about 0.2 CPU points.**
Items 118 and 134.

⛔ **The budget belongs to the newest row that matches your rig, and `tools/display-cpu.sh` holds
it: 8.6 %**, the 2026-11-19 S2 row's 7.6 % plus one point. A threshold that stays put while the patch
grows says OVER BUDGET on every run and stops carrying information — **a threshold nobody moves is a
threshold nobody reads. When this table gains a row, move that number and name the row it came from.**

✅ **10.2–10.7 % is the idle baseline — item 254.** Measured on an untouched instrument **1 h 32 m
after the last reload**, with all four devices wired (8 ALSA links) and nobody playing it:
**10.4 %, 10.2 %, 10.7 %** across three five-second readings, UDP out 111–113/s. This is what the
patch costs sitting still.

⛔ **And it is Phase 5's number, which means `g_grid` is free when nothing changes.** Phase 5
measured 10.2 % with no grid code in the patch at all; the grid arrived in Phase 6 and idle still
costs the same. That is the dirty-flag gating working on real hardware — `g_grid` repaints only when
something changed, so with the transport stopped it sends nothing and adds nothing.
`tools/display-cpu.sh`'s own budget check is exactly this test.

⚠️ **The transport state was inferred, not read.** At 120 BPM a running clock repaints the grid twice a
second and lands on Phase 6's 11.7–12.0 % row; these readings sit a point and a half below it, which
is why they are recorded as idle-and-stopped. **The 11.7 % readings are a different rig state, not a
contradiction** — which is the rule this table already states.

### What an effect may cost

⛔ **Every new effect is measured on the S2 as it is built**: `tools/display-cpu.sh` with it on and
sounding, and a row in the table above. And each one is:

- **Off while unused**: a `switch~`, off while its mix, its level or every send is 0, and on after
  that only until its tail has died ([component/sequencer.md](component/sequencer.md)).
- **Shared where it can be**: one reverb on sends, not one a track.
- **Self-contained**: audio in, audio out, its parameters on one receive. Pd's DSP runs on one core,
  and a second Pd on another (`pd~`) hears none of the named sends, so an effect built this way is
  what can move there.

**A quarter of the core stays free**, so the audio never drops out. **Spreading Cut It over the S2's
other cores is shelved** (Brendan, 2026-11-19) until one core passes about half; the whole patch
plays at 8.8 % of one.

### Deploying

`./tools/deploy.sh` does the whole loop — syntax check, copy, reload the patch list, load the patch —
with no physical interaction. Flags and the reasoning are in
[ref/workflow.md](workflow.md). Because there is **no rsync**, locally-deleted files
linger remotely: use `./tools/deploy.sh --clean` after renaming or removing an abstraction, or a stale
`.pd` will shadow the new one.

**`tools/deploy.sh` verifies the RUN rather than the file.** A successful load restarts Pd, so the
test is whether Pd is younger than the files just pushed — `/proc/<pid>`'s mtime is the process
start time, which needs one `test -nt` and no `ps` flags.
⚠️ Both sides of that comparison are **device-side**, which is the only safe way to compare
timestamps here — see *The clock* on the Organelle's Reference page (`~/Sites/!reference/critter-guitari-organelle-1.md`).

⚠️ **The check cannot be skipped by `NOLOAD=1`** — that flag skips the load itself, so there is
nothing to verify. If you use it, select the patch from the front panel and know that until you do,
the device is running whatever it was running before.

## Booting with the Launchpad attached

The boot hang — a Launchpad's write-protected onboarding drive mounted as `USER_DIR` — is in Reference,
with its chain and signature. ⛔ **It is a USB mass-storage fault, not a wifi fault; do not look for it
on [wifi.md](wifi.md).**

`tools/deploy.sh` sends **`/reloadNoRemount`** rather than running `reload.sh`, which would run
`mount.sh` on every single deploy. ✅ Verified: `/usbdrive` stays clear through a full deploy.

⛔ **The patch itself and the recovery are in [device/s2/README.md](../device/s2/README.md)**, which
is where the modified `mount.sh` and its factory original are both kept. Turning the drive off at the Launchpad was considered and declined (item 265,
[device/launchpad.md](device/launchpad.md)).

## Wifi

⛔ **The Organelle's own wifi facts are in Reference; the stage procedure is on
[wifi.md](wifi.md).** ⚠️ **The boot hang above merely looked like a wifi fault and is
a different thing.**

## Device capabilities

One page per device under [ref/device/](device/) for how Cut It uses it, and the devices themselves in
Reference. The gear list, the retired BeatStep, the cubit and the pedal jack are on [ref/rig.md](rig.md).
