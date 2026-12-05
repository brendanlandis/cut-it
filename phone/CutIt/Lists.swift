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
    static let noteNames = Choices(first: 1, names: ["1/2", "1/4", "1/8", "1/16", "1/32", "5/2", "5/4", "5/8", "5/16", "5/32"])
    /// A drum track's delay feel. c_steps.lua's R.FEEL_NAMES.
    static let feelNames = Choices(first: 1, names: ["straight", "triplet", "dotted"])
    /// The sampler's reverb types. c_steps.lua's R.VERB_TYPES.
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
    static let instruments = ["sampler", "fm", "strings", "sine", "saw", "square"]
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
        "sequencer": ["sampler"],
    ]
    /// The instruments that are one patch's: the app asks before a second patch takes one. u_patches.lua's R.HARDWARE.
    static let hardware = ["fm", "strings"]
    /// A section's cycles, each one pass from its first step to its last, 0 a loop. u_song.lua's 0 to R.MAX_LENGTH.
    static let sectionLength = 0...64
    /// How many songs a setlist holds: one an Organelle key. u_song.lua's R.KEYS.
    static let setlistSize = 25
    /// The families the DX7 library's voices are listed in, each voice's sent as its place, 1 the first. u_sound.lua's R.FAMILIES.
    static let families = [
        "fm-1", "piano", "electric piano", "organ", "keys", "mallets & bells", "guitar & plucked", "bass", "strings",
        "brass", "winds", "voices", "synth", "drums & percussion", "effects", "other",
    ]
    /// A DX7 voice's settings, in the DX7's order: the voice's state sends them so, and a control names one. u_sound.lua's R.VOICE_NAMES.
    static let voiceParams = [
        "op6-rate1", "op6-rate2", "op6-rate3", "op6-rate4", "op6-level1", "op6-level2", "op6-level3", "op6-level4",
        "op6-break", "op6-left-depth", "op6-right-depth", "op6-left-curve", "op6-right-curve", "op6-rate-scale",
        "op6-amp-mod", "op6-velocity", "op6-level", "op6-fixed", "op6-coarse", "op6-fine", "op6-detune", "op5-rate1",
        "op5-rate2", "op5-rate3", "op5-rate4", "op5-level1", "op5-level2", "op5-level3", "op5-level4", "op5-break",
        "op5-left-depth", "op5-right-depth", "op5-left-curve", "op5-right-curve", "op5-rate-scale", "op5-amp-mod",
        "op5-velocity", "op5-level", "op5-fixed", "op5-coarse", "op5-fine", "op5-detune", "op4-rate1", "op4-rate2",
        "op4-rate3", "op4-rate4", "op4-level1", "op4-level2", "op4-level3", "op4-level4", "op4-break",
        "op4-left-depth", "op4-right-depth", "op4-left-curve", "op4-right-curve", "op4-rate-scale", "op4-amp-mod",
        "op4-velocity", "op4-level", "op4-fixed", "op4-coarse", "op4-fine", "op4-detune", "op3-rate1", "op3-rate2",
        "op3-rate3", "op3-rate4", "op3-level1", "op3-level2", "op3-level3", "op3-level4", "op3-break",
        "op3-left-depth", "op3-right-depth", "op3-left-curve", "op3-right-curve", "op3-rate-scale", "op3-amp-mod",
        "op3-velocity", "op3-level", "op3-fixed", "op3-coarse", "op3-fine", "op3-detune", "op2-rate1", "op2-rate2",
        "op2-rate3", "op2-rate4", "op2-level1", "op2-level2", "op2-level3", "op2-level4", "op2-break",
        "op2-left-depth", "op2-right-depth", "op2-left-curve", "op2-right-curve", "op2-rate-scale", "op2-amp-mod",
        "op2-velocity", "op2-level", "op2-fixed", "op2-coarse", "op2-fine", "op2-detune", "op1-rate1", "op1-rate2",
        "op1-rate3", "op1-rate4", "op1-level1", "op1-level2", "op1-level3", "op1-level4", "op1-break",
        "op1-left-depth", "op1-right-depth", "op1-left-curve", "op1-right-curve", "op1-rate-scale", "op1-amp-mod",
        "op1-velocity", "op1-level", "op1-fixed", "op1-coarse", "op1-fine", "op1-detune", "pitch-rate1",
        "pitch-rate2", "pitch-rate3", "pitch-rate4", "pitch-level1", "pitch-level2", "pitch-level3", "pitch-level4",
        "algorithm", "feedback", "osc-sync", "lfo-speed", "lfo-delay", "lfo-pitch", "lfo-amp", "lfo-sync",
        "lfo-wave", "pitch-sens", "transpose",
    ]
    /// Each of those settings' highest, from 0. u_sound.lua's R.VOICE_TOPS.
    static let voiceTops: [Int] = [
        99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 3, 3, 7, 3, 7, 99, 1, 31, 99, 14, 99, 99, 99, 99, 99, 99, 99, 99,
        99, 99, 99, 3, 3, 7, 3, 7, 99, 1, 31, 99, 14, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 3, 3, 7, 3, 7, 99,
        1, 31, 99, 14, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 3, 3, 7, 3, 7, 99, 1, 31, 99, 14, 99, 99, 99, 99,
        99, 99, 99, 99, 99, 99, 99, 3, 3, 7, 3, 7, 99, 1, 31, 99, 14, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 3,
        3, 7, 3, 7, 99, 1, 31, 99, 14, 99, 99, 99, 99, 99, 99, 99, 99, 31, 7, 1, 99, 99, 99, 99, 1, 5, 7, 48,
    ]
    /// A DX7 voice's LFO waves, by their values from 0. u_sound.lua's R.LFO_WAVES.
    static let lfoWaves = ["triangle", "saw down", "saw up", "square", "sine", "s&h"]
    /// A DX7 operator's keyboard scaling curves, by their values from 0. u_sound.lua's R.CURVES.
    static let curves = ["-lin", "-exp", "+exp", "+lin"]
}
