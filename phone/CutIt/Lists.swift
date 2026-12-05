// Written by phone/lists.py from the Lua that takes each choice: don't edit it.
// The choices the app offers, in the Lua's own order, and the ranges it scales to. A list of
// Choices goes out as a place: its first as `first`, the next one more (App.swift's Choices).

enum Lists {
    /// A song's key, and a note's pitch class, C first. c_melody.lua's R.KEYS.
    static let keys = Choices(first: 1, names: ["C", "Db", "D", "Eb", "E", "F", "Gb", "G", "Ab", "A", "Bb", "B"])
    /// A song's mode. c_melody.lua's R.MODES.
    static let modes = Choices(first: 1, names: ["ionian", "dorian", "phrygian", "lydian", "mixolydian", "aeolian", "locrian", "harm minor", "mel minor"])
    /// The notes line's loop, in steps: as many as the piano roll has columns. c_melody.lua's 1 to R.STEPS.
    static let rollLast = 1...32
    /// The generator's controls with a scale of their own, lowest and highest; the rest are 0 to 100. c_melody.lua's R.SCALED.
    static let scaled: [String: ClosedRange<Int>] = ["chords": 1...8, "loop": 1...32, "range": 5...48, "span": 1...8]
    /// A drum track's distortion character. c_steps.lua's R.CHARS.
    static let chars = Choices(first: 1, names: ["soft", "hard", "fold", "crush"])
    /// A drum track's delay time as a note value. c_steps.lua's R.NOTE_NAMES.
    static let noteNames = Choices(first: 1, names: ["1/2", "1/4", "1/8", "1/16", "1/32", "5/16"])
    /// A drum track's delay feel. c_steps.lua's R.FEEL_NAMES.
    static let feelNames = Choices(first: 1, names: ["straight", "triplet", "dotted"])
    /// The kit's reverb engine. c_steps.lua's R.VERB_TYPES.
    static let verbTypes = Choices(first: 0, names: ["plate", "gigaverb", "freeverb"])
    /// How a drum track's sample plays: trigger, drag or staccato. c_steps.lua's R.MODES.
    static let padModes = Choices(first: 1, names: ["trigger", "drag", "staccato"])
    /// How much of its step a drum track's staccato hit sounds for, in percent. c_steps.lua's R.STACCATO_MIN to R.STACCATO_MAX.
    static let staccato = 1...100
    /// A drum track's volume, in dB. c_steps.lua's R.VOL_MIN to R.VOL_MAX.
    static let vol = -30...6
    /// A drum track's pitch, in semitones. c_steps.lua's R.PITCH_MIN to R.PITCH_MAX.
    static let pitch = -12...12
    /// A drum track's own last step. c_steps.lua's 1 to R.STEPS.
    static let trackLast = 1...32
    /// The swing, in percent. c_steps.lua's R.SWING_MIN to R.SWING_MAX.
    static let swing = 50...75
    /// The time signature's top number. c_steps.lua's 1 to R.MAX_NUM.
    static let timeTop = 1...32
    /// The tempo, in BPM, as u_tempo holds it. u_tempo.lua's R.MIN to R.MAX.
    static let tempo = 5...1000
    /// What a patch does. u_patches.lua's R.BEHAVIORS.
    static let behaviors = ["sequencer", "notes", "harmony", "melody", "keys"]
    /// A behavior's name on screen, where it isn't its own. u_patches.lua's R.SHOWN.
    static let shown: [String: String] = ["notes": "sequencer (notes)", "sequencer": "sequencer (samples)"]
    /// What a patch plays on. u_patches.lua's R.INSTRUMENTS.
    static let instruments = ["kit", "fm", "strings", "sine", "saw", "square"]
    /// The behaviors with no presets of their own. u_sound.lua's R.NO_PRESETS.
    static let noPresets = ["keys", "notes"]
    /// How many patches a behavior takes; one not here takes any number. u_patches.lua's R.ROOM.
    static let room: [String: Int] = ["harmony": 8, "melody": 8, "notes": 8, "sequencer": 4]
    /// What each behavior plays on, in the order a new patch starts on them: the first no other patch has. u_patches.lua's R.PLAYS.
    static let plays: [String: [String]] = [
        "harmony": ["strings", "fm", "sine", "saw", "square"],
        "keys": ["fm", "strings", "sine", "saw", "square"],
        "melody": ["fm", "strings", "saw", "square", "sine"],
        "notes": ["fm", "strings", "saw", "square", "sine"],
        "sequencer": ["kit"],
    ]
    /// The instruments that are one patch's: the app asks before a second patch takes one. u_patches.lua's R.HARDWARE.
    static let hardware = ["fm", "strings"]
    /// A section's cycles, each one pass from its first step to its last, 0 a loop. u_song.lua's 0 to R.MAX_LENGTH.
    static let sectionLength = 0...64
    /// How many songs a setlist holds: one an Organelle key. u_song.lua's R.KEYS.
    static let setlistSize = 25
}
