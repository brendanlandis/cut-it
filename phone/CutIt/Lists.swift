// Written by phone/lists.py from the Lua that takes each choice: don't edit it.
// The choices the app offers, in the Lua's own order, and the ranges it scales to.

enum Lists {
    /// A song's key, sent as its place, 1 the first. c_melody.lua's R.KEYS.
    static let keys = ["C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B"]
    /// A song's mode, sent as its place, 1 the first. c_melody.lua's R.MODES.
    static let modes = ["ionian", "dorian", "phrygian", "lydian", "mixolydian", "aeolian", "locrian", "harm minor", "mel minor"]
    /// The generator's controls with a scale of their own, lowest and highest; the rest are 0 to 100. c_melody.lua's R.SCALED.
    static let scaled: [String: ClosedRange<Int>] = ["chords": 1...8, "loop": 1...32, "range": 5...48, "span": 1...8]
    /// A drum track's distortion character, sent as its place, 1 the first. c_steps.lua's R.CHARS.
    static let chars = ["soft", "hard", "fold", "crush"]
    /// A drum track's delay time as a note value, sent as its place, 1 the first. c_steps.lua's R.NOTE_NAMES.
    static let noteNames = ["1/2", "1/4", "1/8", "1/16", "1/32"]
    /// A drum track's delay feel, sent as its place, 1 the first. c_steps.lua's R.FEEL_NAMES.
    static let feelNames = ["straight", "triplet", "dotted"]
    /// The kit's reverb engine, sent as its place, 0 the first. c_steps.lua's R.VERB_TYPES.
    static let verbTypes = ["plate", "gigaverb", "freeverb"]
    /// A drum track's volume, in dB. c_steps.lua's R.VOL_MIN to R.VOL_MAX.
    static let vol = -30...6
    /// A drum track's pitch, in semitones. c_steps.lua's R.PITCH_MIN to R.PITCH_MAX.
    static let pitch = -12...12
    /// What a voice does. u_voices.lua's R.BEHAVIORS.
    static let behaviors = ["drums", "harmony", "melody", "keys"]
    /// What a voice plays on. u_voices.lua's R.INSTRUMENTS.
    static let instruments = ["kit", "fm", "strings", "sine", "saw", "square"]
    /// How many voices a behavior takes; one not here takes any number. u_voices.lua's R.ROOM.
    static let room: [String: Int] = ["drums": 1, "harmony": 2, "melody": 2]
    /// What each behavior plays on, in the order a new voice starts on them: the first no other voice has. u_voices.lua's R.PLAYS.
    static let plays: [String: [String]] = [
        "drums": ["kit"],
        "harmony": ["strings", "fm", "sine", "saw", "square"],
        "keys": ["fm", "strings", "sine", "saw", "square"],
        "melody": ["fm", "strings", "saw", "square", "sine"],
    ]
    /// The instruments that are one voice's: the app asks before a second voice takes one. u_voices.lua's R.HARDWARE.
    static let hardware = ["fm", "strings"]
    /// How many songs a setlist holds: one an Organelle key. u_song.lua's R.KEYS.
    static let setlistSize = 25
}
