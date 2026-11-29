# Samples

Each folder here is a drum kit, as many as you like: `drums/` is one. The folder's name is the kit's,
as the phone lists it (`808 Classic` shows as `808_classic`); a name of digits alone that a song
would save as another number, `0808`, is skipped.

In a kit, one file per pad, 16 at most. A file's name starts with its pad's number, two digits,
`01` to `16`; anything after is the pad's name on the phone, so `01 kick.wav` is pad 1, named kick. Pad 1 is bottom-left on the drum
page, four a row upward, so 13 to 16 are the top row. A pad with no file is silent in that kit.

WAV, AIFF, MP3 or FLAC, any rate, mono or stereo, 6 seconds at most (longer is cut).

    ./tools/kits.py

converts them and sends every kit to the Organelle over WiFi, and to the Mac's `main-dev.pd`; the
phone's list follows at once. `tools/deploy.sh` runs it too.

Not in git: this repo is public. Back them up some other way.
