import Foundation

/// The DX7's 32 algorithms, as Dexed's engine wires them (msfa's fm_core.cc, its table of each operator's buses):
/// which operators are heard, which modulate which, and the one that feeds back, and to where. `at` places each
/// operator for the drawing: its column, and its row up from the carriers, which sit on row 0. A modulator that
/// feeds several operators sits above them all, between them.
struct Algorithm {
    let carriers: [Int]
    /// Modulator, then the operator it modulates.
    let cords: [(Int, Int)]
    /// From, then to: the same operator for one that feeds itself.
    let feedback: (Int, Int)
    let at: [Int: (Double, Double)]

    static let all: [Algorithm] = [
        Algorithm(carriers: [1, 3], cords: [(6, 5), (5, 4), (4, 3), (2, 1)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (1, 0), 4: (1, 1), 5: (1, 2), 6: (1, 3)]),
        Algorithm(carriers: [1, 3], cords: [(6, 5), (5, 4), (4, 3), (2, 1)], feedback: (2, 2),
                  at: [1: (0, 0), 2: (0, 1), 3: (1, 0), 4: (1, 1), 5: (1, 2), 6: (1, 3)]),
        Algorithm(carriers: [1, 4], cords: [(6, 5), (5, 4), (3, 2), (2, 1)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (0, 2), 4: (1, 0), 5: (1, 1), 6: (1, 2)]),
        Algorithm(carriers: [1, 4], cords: [(6, 5), (5, 4), (3, 2), (2, 1)], feedback: (4, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (0, 2), 4: (1, 0), 5: (1, 1), 6: (1, 2)]),
        Algorithm(carriers: [1, 3, 5], cords: [(6, 5), (4, 3), (2, 1)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (1, 0), 4: (1, 1), 5: (2, 0), 6: (2, 1)]),
        Algorithm(carriers: [1, 3, 5], cords: [(6, 5), (4, 3), (2, 1)], feedback: (5, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (1, 0), 4: (1, 1), 5: (2, 0), 6: (2, 1)]),
        Algorithm(carriers: [1, 3], cords: [(6, 5), (5, 3), (4, 3), (2, 1)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (1.5, 0), 4: (1, 1), 5: (2, 1), 6: (2, 2)]),
        Algorithm(carriers: [1, 3], cords: [(6, 5), (5, 3), (4, 3), (2, 1)], feedback: (4, 4),
                  at: [1: (0, 0), 2: (0, 1), 3: (1.5, 0), 4: (1, 1), 5: (2, 1), 6: (2, 2)]),
        Algorithm(carriers: [1, 3], cords: [(6, 5), (5, 3), (4, 3), (2, 1)], feedback: (2, 2),
                  at: [1: (0, 0), 2: (0, 1), 3: (1.5, 0), 4: (1, 1), 5: (2, 1), 6: (2, 2)]),
        Algorithm(carriers: [1, 4], cords: [(6, 4), (5, 4), (3, 2), (2, 1)], feedback: (3, 3),
                  at: [1: (0, 0), 2: (0, 1), 3: (0, 2), 4: (1.5, 0), 5: (1, 1), 6: (2, 1)]),
        Algorithm(carriers: [1, 4], cords: [(6, 4), (5, 4), (3, 2), (2, 1)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (0, 2), 4: (1.5, 0), 5: (1, 1), 6: (2, 1)]),
        Algorithm(carriers: [1, 3], cords: [(6, 3), (5, 3), (4, 3), (2, 1)], feedback: (2, 2),
                  at: [1: (0, 0), 2: (0, 1), 3: (2, 0), 4: (1, 1), 5: (2, 1), 6: (3, 1)]),
        Algorithm(carriers: [1, 3], cords: [(6, 3), (5, 3), (4, 3), (2, 1)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (2, 0), 4: (1, 1), 5: (2, 1), 6: (3, 1)]),
        Algorithm(carriers: [1, 3], cords: [(6, 4), (5, 4), (4, 3), (2, 1)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (1.5, 0), 4: (1.5, 1), 5: (1, 2), 6: (2, 2)]),
        Algorithm(carriers: [1, 3], cords: [(6, 4), (5, 4), (4, 3), (2, 1)], feedback: (2, 2),
                  at: [1: (0, 0), 2: (0, 1), 3: (1.5, 0), 4: (1.5, 1), 5: (1, 2), 6: (2, 2)]),
        Algorithm(carriers: [1], cords: [(6, 5), (4, 3), (5, 1), (3, 1), (2, 1)], feedback: (6, 6),
                  at: [1: (1, 0), 2: (0, 1), 3: (1, 1), 4: (1, 2), 5: (2, 1), 6: (2, 2)]),
        Algorithm(carriers: [1], cords: [(6, 5), (4, 3), (5, 1), (3, 1), (2, 1)], feedback: (2, 2),
                  at: [1: (1, 0), 2: (0, 1), 3: (1, 1), 4: (1, 2), 5: (2, 1), 6: (2, 2)]),
        Algorithm(carriers: [1], cords: [(6, 5), (5, 4), (4, 1), (3, 1), (2, 1)], feedback: (3, 3),
                  at: [1: (1, 0), 2: (0, 1), 3: (1, 1), 4: (2, 1), 5: (2, 2), 6: (2, 3)]),
        Algorithm(carriers: [1, 4, 5], cords: [(6, 5), (6, 4), (3, 2), (2, 1)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (0, 2), 4: (1, 0), 5: (2, 0), 6: (1.5, 1)]),
        Algorithm(carriers: [1, 2, 4], cords: [(6, 4), (5, 4), (3, 2), (3, 1)], feedback: (3, 3),
                  at: [1: (0, 0), 2: (1, 0), 3: (0.5, 1), 4: (2.5, 0), 5: (2, 1), 6: (3, 1)]),
        Algorithm(carriers: [1, 2, 4, 5], cords: [(6, 5), (6, 4), (3, 2), (3, 1)], feedback: (3, 3),
                  at: [1: (0, 0), 2: (1, 0), 3: (0.5, 1), 4: (2, 0), 5: (3, 0), 6: (2.5, 1)]),
        Algorithm(carriers: [1, 3, 4, 5], cords: [(6, 5), (6, 4), (6, 3), (2, 1)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (0, 1), 3: (1, 0), 4: (2, 0), 5: (3, 0), 6: (2, 1)]),
        Algorithm(carriers: [1, 2, 4, 5], cords: [(6, 5), (6, 4), (3, 2)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (1, 0), 3: (1, 1), 4: (2, 0), 5: (3, 0), 6: (2.5, 1)]),
        Algorithm(carriers: [1, 2, 3, 4, 5], cords: [(6, 5), (6, 4), (6, 3)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (1, 0), 3: (2, 0), 4: (3, 0), 5: (4, 0), 6: (3, 1)]),
        Algorithm(carriers: [1, 2, 3, 4, 5], cords: [(6, 5), (6, 4)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (1, 0), 3: (2, 0), 4: (3, 0), 5: (4, 0), 6: (3.5, 1)]),
        Algorithm(carriers: [1, 2, 4], cords: [(6, 4), (5, 4), (3, 2)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (1, 0), 3: (1, 1), 4: (2.5, 0), 5: (2, 1), 6: (3, 1)]),
        Algorithm(carriers: [1, 2, 4], cords: [(6, 4), (5, 4), (3, 2)], feedback: (3, 3),
                  at: [1: (0, 0), 2: (1, 0), 3: (1, 1), 4: (2.5, 0), 5: (2, 1), 6: (3, 1)]),
        Algorithm(carriers: [1, 3, 6], cords: [(5, 4), (4, 3), (2, 1)], feedback: (5, 5),
                  at: [1: (0, 0), 2: (0, 1), 3: (1, 0), 4: (1, 1), 5: (1, 2), 6: (2, 0)]),
        Algorithm(carriers: [1, 2, 3, 5], cords: [(6, 5), (4, 3)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (1, 0), 3: (2, 0), 4: (2, 1), 5: (3, 0), 6: (3, 1)]),
        Algorithm(carriers: [1, 2, 3, 6], cords: [(5, 4), (4, 3)], feedback: (5, 5),
                  at: [1: (0, 0), 2: (1, 0), 3: (2, 0), 4: (2, 1), 5: (2, 2), 6: (3, 0)]),
        Algorithm(carriers: [1, 2, 3, 4, 5], cords: [(6, 5)], feedback: (6, 6),
                  at: [1: (0, 0), 2: (1, 0), 3: (2, 0), 4: (3, 0), 5: (4, 0), 6: (4, 1)]),
        Algorithm(carriers: [1, 2, 3, 4, 5, 6], cords: [], feedback: (6, 6),
                  at: [1: (0, 0), 2: (1, 0), 3: (2, 0), 4: (3, 0), 5: (4, 0), 6: (5, 0)]),
    ]
}
