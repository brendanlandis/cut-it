#!/bin/sh
# Wire the rig's MIDI devices to Pd's ALSA ports. Run through [shell] from
# /tmp/patch: by u_init at load, and again by any re-wire.
#
# By NAME, never by client number, because the numbers move between boots
# (Reference, critter-guitari-organelle-1, mother's autoconnect).
#
# Pd port map (matches /home/music/.pdsettings, 4 in / 4 out):
#   Pure Data:0..3  = Midi-In  1..4   -> Pd channels 1-16, 17-32, 33-48, 49-64
#   Pure Data:4..7  = Midi-Out 1..4
#
# Every line may fail: a device that is not plugged in must not stop the others
# or the boot.

# The nanoKONTROL output carries only the device inquiry, which is how m_nano
# tells an unplugged nano from an untouched one. Without it m_nano is declared
# lost a few seconds into every boot (item 274, ref/component/boot.md).
#
# The Launchpad's third port carries one thing in Programmer Mode: the layout
# announcement a tap on Setup makes, which m_launchpad reads as lp-setup
# (ref/device/launchpad.md). It shares Midi-In 1 with the first.
aconnect "Launchpad Pro MK3":0 "Pure Data":0 2>/dev/null || true  # -> Pd ch 1-16
aconnect "Launchpad Pro MK3":2 "Pure Data":0 2>/dev/null || true  # Setup's announcement
aconnect "Pure Data":4 "Launchpad Pro MK3":0 2>/dev/null || true  # LEDs + SysEx out
aconnect "nanoKONTROL":0 "Pure Data":1       2>/dev/null || true  # -> Pd ch 17-32
aconnect "Pure Data":5 "nanoKONTROL":0       2>/dev/null || true  # device inquiry out

# Pd's port 3 is the Waldorf Streichfett's (2026-11-04; the SP-404's until it
# left the rig): its replies and panel come in, notes and SysEx go out.
aconnect "Streichfett":0 "Pure Data":2       2>/dev/null || true  # -> Pd ch 33-48
aconnect "Pure Data":6 "Streichfett":0       2>/dev/null || true  # notes, CC, SysEx out

# Pd's port 4 goes out to the M-VAVE FM-1 (2026-11-24; the Volca FM's, through
# a USB->DIN interface, until then): notes, program changes and its effects'
# CCs. Nothing comes back from it: the FM-1 sends its own keys, and on Midi-In 4
# they would read as the nanoKEY's (ref/device/fm1.md).
aconnect "Pure Data":7 "FM-1":0              2>/dev/null || true  # notes, PC, CC out
# The nanoKEY has Midi-In 4 to itself: its keys arrive on Pd ch 49-64. Address
# it by client name and port number: its port's name ends in two spaces
# (Reference, korg-nanokey).
aconnect "nanoKEY":0 "Pure Data":3           2>/dev/null || true  # -> Pd ch 49-64

# Undo mother's own autoconnect, which puts the lowest-numbered client on Pd's
# Midi-In 1, m_launchpad's channel block, whichever device that is. Every device
# that is not the Launchpad, because the order moves between boots
# (ref/component/boot.md, Traps).
aconnect -d "nanoKONTROL":0 "Pure Data":0    2>/dev/null || true
aconnect -d "Streichfett":0 "Pure Data":0    2>/dev/null || true
aconnect -d "nanoKEY":0 "Pure Data":0        2>/dev/null || true
aconnect -d "FM-1":0 "Pure Data":0           2>/dev/null || true
# The BeatStep is on the hub but in no role (2026-11-28): its pads and knobs
# must not reach the Launchpad's block (Reference, arturia-beatstep).
aconnect -d "Arturia BeatStep":0 "Pure Data":0 2>/dev/null || true

# Report what actually connected, for the run-it-by-hand console.
echo "wire.sh: $(aconnect -l | grep -c "Connecting To") connections"
