// Written by phone/led-colors.py from Cut It/g_grid.pd's RGB table and g_grid.lua's names: don't
// edit it.

/// A Launchpad light as g_grid paints it: a palette index below 128, and 128 + k for entry k of
/// g_grid.pd's RGB table, each part 0 to 127.
enum Led {
    static let rgb: [(Int, Int, Int)] = [
        (127, 127, 127), (127, 109, 109), (127, 91, 91), (127, 73, 73),
        (127, 54, 54), (127, 36, 36), (127, 18, 18), (127, 0, 0),
        (32, 32, 32), (32, 27, 27), (32, 23, 23), (32, 18, 18),
        (32, 14, 14), (32, 9, 9), (32, 4, 4), (32, 0, 0),
        (127, 20, 72), (16, 40, 127), (127, 0, 127), (127, 80, 127),
        (127, 0, 0), (0, 32, 8), (0, 127, 32), (40, 40, 40),
        (32, 5, 18), (32, 0, 0), (8, 20, 64), (40, 100, 127),
        (127, 20, 72), (31, 5, 18), (0, 96, 127), (0, 24, 31),
        (127, 56, 0), (31, 14, 0), (0, 127, 32), (0, 31, 8),
        (64, 20, 127), (16, 5, 31), (127, 110, 0), (31, 27, 0),
        (127, 24, 8), (31, 6, 2), (90, 90, 90), (22, 22, 22),
        (0, 127, 32), (0, 127, 32), (0, 127, 32), (64, 127, 16),
        (127, 110, 0), (127, 56, 0), (127, 24, 8), (127, 0, 0),
        (0, 31, 8), (0, 31, 8), (0, 31, 8), (16, 31, 4),
        (31, 27, 0), (31, 14, 0), (31, 6, 2), (31, 0, 0),
        (16, 40, 127), (4, 10, 32),
    ]
    static let dark = 0
    static let dim = 1
    static let playhead = 21
    static let white = 128
    static let level = 128
    static let quarter = 136
    static let pad = 144
    static let padOn = 148
    static let blue = 145
    static let rep = 146
    static let repHeld = 147
    static let recall = 154
    static let recallHeld = 155
    static let patch = 156
}
