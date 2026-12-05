import SwiftUI
import UIKit

/// One note of the piano roll: the step it starts on, 1 the first, its MIDI pitch, how many steps it lasts and how
/// hard it plays (c_melody.lua's notes line).
struct RollNote: Equatable {
    var step: Int
    var pitch: Int
    var length: Int
    var velocity: Int
}

/// sequencer (notes) (Brendan, 2026-12-04): a piano roll, a row a key with the keys down its left and each octave's C
/// named, a column a step, played as written by c_melody's notes line. One finger writes: a tap on an empty place puts
/// a note there as long as the last one written, a tap on a note takes it away, a note dragged moves, and its end
/// dragged stretches it. Two fingers scroll either way and pinch to zoom either way, and a finger on the keys scrolls
/// up and down.
struct RollView: View {
    @Environment(Cut.self) private var cut
    @State private var view = Viewport()
    @State private var size: CGSize = .zero
    @State private var edit: Edit?
    @State private var nav: Nav?
    /// The length a new note takes: the last one written.
    @State private var length = 1
    @State private var hearing: Int?
    @State private var hearSoon: Task<Void, Never>?

    static let keys: CGFloat = 44
    private static let steps = Lists.rollLast.upperBound
    private static let blackRow = Color(red: 9 / 255, green: 9 / 255, blue: 13 / 255)
    private static let whiteKey = Color(red: 216 / 255, green: 216 / 255, blue: 226 / 255)
    private static let blackKey = Color(red: 22 / 255, green: 22 / 255, blue: 28 / 255)
    private static let beatLine = Color(red: 58 / 255, green: 58 / 255, blue: 74 / 255)
    private static let octaveLine = Color(red: 74 / 255, green: 74 / 255, blue: 96 / 255)

    /// What the roll shows: the pitch at its bottom edge, the steps scrolled past, and a row's and a column's size.
    private struct Viewport: Equatable {
        var bottom = 36.0
        var left = 0.0
        var row: CGFloat = 0
        var column: CGFloat = 0
    }

    /// A note under a finger: the one it touched, nil for a new one, where it is now, the step within it held, and
    /// whether its end is being stretched.
    private struct Edit {
        let from: RollNote?
        var note: RollNote
        let grab: Int
        let stretch: Bool
        var moved = false
    }

    /// A scroll or a zoom: what showed as it started, where its fingers were, and how far apart.
    private struct Nav {
        let from: Viewport
        let at: CGPoint
        let span: CGSize
    }

    var body: some View {
        // Read here, where SwiftUI tracks them, so a change redraws the roll.
        let roll = cut.roll, now = cut.rollStep, last = cut.rollLast, every = max(1, cut.every)
        let _ = (view, edit)
        VStack(spacing: 6) {
            GeometryReader { geo in
                let s = geo.size
                Canvas { ctx, _ in draw(&ctx, s, roll: roll, now: now, last: last, every: every) }
                    .overlay {
                        Touches(one: { one($0, $1, s) }, two: { two($0, $1, $2, s) })
                    }
                    .onAppear { size = s; fit() }
                    .onChange(of: s) { _, to in size = to; fit() }
            }
            .clipShape(.rect(cornerRadius: 4))
            HStack(spacing: 8) {
                Pad(title: "clear", width: 60) {
                    cut.roll = []
                    cut.rollPress("melody", "roll-clear", 1)
                }
                Spacer()
                // Undo and redo, the roll's edits (Brendan, 2026-12-04), as the songs page draws them.
                arrow("arrow.uturn.backward", "undo", cut.rollUndos > 0) { cut.rollPress("melody", "roll-undo", 1) }
                arrow("arrow.uturn.forward", "redo", cut.rollRedos > 0) { cut.rollPress("melody", "roll-redo", 1) }
                Bar(label: "last", value: cut.rollLast, range: Lists.rollLast, per: 7) { now, _ in
                    cut.rollLast = Lists.rollLast.clamp(now)
                    cut.rollPress("melody", "last-n", Lists.rollLast.clamp(now))
                }
                .frame(width: 150)
            }
        }
        .onChange(of: cut.pageRow) { _, _ in cancel(); fit() }
    }

    private func arrow(_ icon: String, _ label: String, _ on: Bool, _ action: @escaping () -> Void) -> some View {
        Button { Tick.down(); action() } label: {
            Image(systemName: icon).font(.system(size: 15, weight: .semibold))
                .frame(width: 44, height: 40)
                .foregroundStyle(on ? Theme.text : Theme.scale)
                .background(Theme.field, in: .rect(cornerRadius: 6))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!on)
        .accessibilityLabel(label)
    }

    // MARK: where things are

    /// The roll fitted to its loop across and two octaves up, from C2 or around its notes.
    private func fit() {
        guard size.width > Self.keys, size.height > 0 else { return }
        var v = Viewport()
        v.column = (size.width - Self.keys) / CGFloat(max(4, cut.rollLast))
        v.row = size.height / 25
        let pitches = cut.roll.map(\.pitch)
        if let lo = pitches.min(), let hi = pitches.max() {
            v.bottom = Double(lo + hi) / 2 - Double(size.height / v.row) / 2 + 0.5
        }
        view = clamped(v)
    }

    /// Zoomed no further than a row a key across the whole keyboard or two steps across, nor out past every key or
    /// every step, and scrolled no further than the ends.
    private func clamped(_ v: Viewport) -> Viewport {
        var v = v
        let w = size.width - Self.keys, h = size.height
        v.row = min(48, max(max(6, h / 128), v.row))
        v.column = min(w / 2, max(w / CGFloat(Self.steps), v.column))
        v.bottom = min(max(0, 128 - Double(h / v.row)), max(0, v.bottom))
        v.left = min(max(0, Double(Self.steps) - Double(w / v.column)), max(0, v.left))
        return v
    }

    private func x(_ step: Int, _ v: Viewport) -> CGFloat {
        Self.keys + CGFloat(Double(step - 1) - v.left) * v.column
    }

    /// The top of a pitch's row.
    private func y(_ pitch: Int, _ v: Viewport) -> CGFloat {
        size.height - CGFloat(Double(pitch + 1) - v.bottom) * v.row
    }

    private func cell(_ p: CGPoint) -> (step: Int, pitch: Int) {
        let s = Int(floor(view.left + Double((p.x - Self.keys) / view.column))) + 1
        let n = Int(floor(view.bottom + Double((size.height - p.y) / view.row)))
        return (min(Self.steps, max(1, s)), min(127, max(0, n)))
    }

    private static func black(_ p: Int) -> Bool { [1, 3, 6, 8, 10].contains(p % 12) }

    // MARK: drawing

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, roll: [RollNote], now: Int, last: Int, every: Int) {
        let v = view
        guard v.row > 0, v.column > 0 else { return }
        let k = Self.keys, w = size.width, h = size.height
        let lo = max(0, Int(floor(v.bottom))), hi = min(127, Int(ceil(v.bottom + Double(h / v.row))))
        let first = max(1, Int(floor(v.left)) + 1)
        let end = min(Self.steps, Int(ceil(v.left + Double((w - k) / v.column))))
        guard lo <= hi, first <= end else { return }
        let column = { (s: Int) in CGRect(x: x(s, v), y: 0, width: v.column, height: h) }

        var grid = ctx
        grid.clip(to: Path(CGRect(x: k, y: 0, width: w - k, height: h)))
        // The ground, a black key's row darker; every beat tinted; past the loop darker still; the playhead.
        for p in lo...hi {
            grid.fill(Path(CGRect(x: k, y: y(p, v), width: w - k, height: v.row)),
                      with: .color(Self.black(p) ? Self.blackRow : Theme.alt))
        }
        for s in stride(from: 1, through: end, by: every) where s + every > first {
            grid.fill(Path(column(s)), with: .color(Theme.blue.opacity(0.16)))
        }
        if last < end {
            grid.fill(Path(CGRect(x: x(last + 1, v), y: 0, width: w, height: h)), with: .color(Theme.back.opacity(0.6)))
        }
        if now >= 1, now <= last {
            grid.fill(Path(column(now)), with: .color(Theme.accent.opacity(0.16)))
        }
        // The lines: thin, a beat's brighter, and under each C an octave's.
        for s in first...(end + 1) {
            var line = Path()
            line.move(to: CGPoint(x: x(s, v), y: 0))
            line.addLine(to: CGPoint(x: x(s, v), y: h))
            grid.stroke(line, with: .color((s - 1) % every == 0 ? Self.beatLine : Theme.line), lineWidth: 0.5)
        }
        for p in lo...hi {
            let under = y(p, v) + v.row
            var line = Path()
            line.move(to: CGPoint(x: k, y: under))
            line.addLine(to: CGPoint(x: w, y: under))
            let c = p % 12 == 0
            grid.stroke(line, with: .color(c ? Self.octaveLine : Theme.line), lineWidth: c ? 1 : 0.5)
        }
        // The notes, the one under a finger on top; those sounding bright.
        for n in roll where n != edit?.from && n.pitch >= lo && n.pitch <= hi {
            note(&grid, n, v, lit: now >= n.step && now < n.step + n.length)
        }
        if let e = edit { note(&grid, e.note, v, lit: true) }

        // The keys: white ones full width, black ones shorter over them, the one under a finger lit, each C named.
        var keys = ctx
        keys.clip(to: Path(CGRect(x: 0, y: 0, width: k, height: h)))
        keys.fill(Path(CGRect(x: 0, y: 0, width: k, height: h)), with: .color(Theme.back))
        for p in lo...hi where !Self.black(p) {
            keys.fill(Path(CGRect(x: 0, y: y(p, v) + 0.5, width: k - 1, height: v.row - 1)), with: .color(Self.whiteKey))
        }
        for p in lo...hi where Self.black(p) {
            keys.fill(Path(CGRect(x: 0, y: y(p, v), width: k * 0.6, height: v.row)), with: .color(Self.blackKey))
        }
        if let e = edit, e.note.pitch >= lo, e.note.pitch <= hi {
            let p = e.note.pitch
            keys.fill(Path(CGRect(x: 0, y: y(p, v) + 0.5, width: Self.black(p) ? k * 0.6 : k - 1, height: v.row - 1)),
                      with: .color(Theme.accent))
        }
        let size = min(11, max(7, v.row * 0.85))
        for p in lo...hi where p % 12 == 0 {
            let label = Text("C\(p / 12 - 1)").font(.system(size: size, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.ink)
            keys.draw(label, at: CGPoint(x: k - 4, y: y(p, v) + v.row / 2), anchor: .trailing)
        }
    }

    /// A note as a bar as long as it lasts, with a mark at its end to stretch it by.
    private func note(_ ctx: inout GraphicsContext, _ n: RollNote, _ v: Viewport, lit: Bool) {
        let r = CGRect(x: x(n.step, v) + 1, y: y(n.pitch, v) + 0.75, width: CGFloat(n.length) * v.column - 2,
                       height: v.row - 1.5)
        let shape = Path(roundedRect: r, cornerRadius: 2)
        ctx.fill(shape, with: .color(Theme.accent.opacity(lit ? 1 : 0.5)))
        ctx.stroke(shape, with: .color(Theme.accent), lineWidth: 1)
        if r.width >= 14, r.height >= 6 {
            ctx.fill(Path(CGRect(x: r.maxX - 5, y: r.minY + r.height * 0.3, width: 1.5, height: r.height * 0.4)),
                     with: .color(Theme.ink.opacity(lit ? 0.55 : 0.4)))
        }
    }

    // MARK: touches

    private func one(_ phase: Touches.Phase, _ p: CGPoint, _ s: CGSize) {
        switch phase {
        case .began:
            if p.x < Self.keys { nav = Nav(from: view, at: p, span: .zero) } else { begin(p) }
        case .moved:
            if let n = nav {
                var v = n.from
                v.bottom = n.from.bottom + Double((p.y - n.at.y) / v.row)
                view = clamped(v)
            } else {
                move(p)
            }
        case .ended:
            if nav != nil { nav = nil } else { release() }
        case .cancelled:
            nav = nil
            cancel()
        }
    }

    /// Two fingers: the place under them stays under them as they move, and as they spread or close the roll zooms
    /// along each way they spread, so a pinch across zooms the steps, one up and down the keys, a slant both.
    private func two(_ phase: Touches.Phase, _ c: CGPoint, _ span: CGSize, _ s: CGSize) {
        switch phase {
        case .began:
            nav = Nav(from: view, at: c, span: span)
        case .moved:
            guard let n = nav else { return }
            var v = n.from
            if n.span.width > 40 { v.column = n.from.column * span.width / n.span.width }
            if n.span.height > 40 { v.row = n.from.row * span.height / n.span.height }
            v = clamped(v)
            let step = n.from.left + Double((n.at.x - Self.keys) / n.from.column)
            v.left = step - Double((c.x - Self.keys) / v.column)
            let pitch = n.from.bottom + Double((size.height - n.at.y) / n.from.row)
            v.bottom = pitch - Double((size.height - c.y) / v.row)
            view = clamped(v)
        case .ended, .cancelled:
            nav = nil
        }
    }

    /// A finger down on the roll: a note it lands on, by its body or its end, or a new one there.
    private func begin(_ p: CGPoint) {
        guard view.row > 0 else { return }
        let (s, n) = cell(p)
        cut.rollHolding = true
        let under = cut.roll.filter { $0.pitch == n && $0.step <= s && s < $0.step + $0.length }
        if let hit = under.max(by: { $0.step < $1.step }) {
            let end = x(hit.step + hit.length, view)
            let stretch = p.x >= end - min(20, max(6, view.column * 0.35))
            edit = Edit(from: hit, note: hit, grab: s - hit.step, stretch: stretch)
        } else {
            edit = Edit(from: nil, note: RollNote(step: s, pitch: n, length: length, velocity: 100), grab: 0, stretch: false)
        }
        hear(n, soon: true)
        Tick.down()
    }

    private func move(_ p: CGPoint) {
        guard var e = edit else { return }
        let (s, n) = cell(p)
        var to = e.note
        if e.stretch {
            to.length = max(1, s - to.step + 1)
        } else {
            to.step = min(Self.steps, max(1, s - e.grab))
            to.pitch = n
        }
        guard to != e.note else { return }
        if to.pitch != e.note.pitch { hear(to.pitch) }
        e.note = to
        e.moved = true
        edit = e
        Tick.cell()
    }

    /// The finger up: a new note written, one moved or stretched, or one tapped taken away; shown at once, and the
    /// Organelle follows.
    private func release() {
        guard let e = edit else { return }
        edit = nil
        silence()
        defer { cut.rollHolding = false }
        var roll = cut.roll
        let at = { (n: RollNote) in { (o: RollNote) in o.step == n.step && o.pitch == n.pitch } }
        if let from = e.from {
            if !e.moved {
                roll.removeAll(where: at(from))
                cut.rollPress("melody", "roll-del", from.step, from.pitch)
            } else if e.note != from {
                roll.removeAll(where: at(from))
                roll.removeAll(where: at(e.note))
                roll.append(e.note)
                length = e.note.length
                cut.rollPress("melody", "roll-edit", from.step, from.pitch, e.note.step, e.note.pitch, e.note.length)
            }
        } else {
            roll.removeAll(where: at(e.note))
            roll.append(e.note)
            cut.rollPress("melody", "roll-add", e.note.step, e.note.pitch, e.note.length)
        }
        cut.roll = roll
    }

    /// A touch iOS took away, or a second finger down: the note goes back, and nothing changes.
    private func cancel() {
        edit = nil
        silence()
        cut.rollHolding = false
    }

    // MARK: hearing

    /// A note under a finger sounds on the line's instrument; one just landed waits a moment, so a second finger
    /// landing to scroll sounds nothing.
    private func hear(_ n: Int, soon: Bool = false) {
        hearSoon?.cancel()
        guard soon else { return sound(n) }
        hearSoon = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled, edit != nil else { return }
            sound(n)
        }
    }

    private func sound(_ n: Int) {
        if let h = hearing { cut.press("melody", "roll-hear", h, 0) }
        hearing = n
        cut.press("melody", "roll-hear", n, 1)
    }

    private func silence() {
        hearSoon?.cancel()
        hearSoon = nil
        if let h = hearing { cut.press("melody", "roll-hear", h, 0) }
        hearing = nil
    }
}

/// The roll's touches, counted as UIKit counts them, which SwiftUI's gestures don't: one finger, or two, whose middle
/// and spread go to `two`. A second finger landing takes the first one's touch away; a third is ignored, and fingers
/// left after two lift do nothing until all are up.
private struct Touches: UIViewRepresentable {
    enum Phase { case began, moved, ended, cancelled }
    var one: (Phase, CGPoint) -> Void
    var two: (Phase, CGPoint, CGSize) -> Void

    func makeUIView(context: Context) -> TouchView { TouchView() }

    func updateUIView(_ v: TouchView, context: Context) {
        v.one = one
        v.two = two
    }

    final class TouchView: UIView {
        var one: ((Phase, CGPoint) -> Void)?
        var two: ((Phase, CGPoint, CGSize) -> Void)?
        private var touches: [UITouch] = []
        private enum Mode { case none, one, two, done }
        private var mode = Mode.none

        override init(frame: CGRect) {
            super.init(frame: frame)
            isMultipleTouchEnabled = true
            backgroundColor = .clear
        }

        required init?(coder: NSCoder) { fatalError() }

        private func pair() -> (CGPoint, CGSize) {
            let a = touches[0].location(in: self), b = touches[1].location(in: self)
            return (CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), CGSize(width: abs(a.x - b.x), height: abs(a.y - b.y)))
        }

        override func touchesBegan(_ t: Set<UITouch>, with event: UIEvent?) {
            touches.append(contentsOf: t)
            switch mode {
            case .none where touches.count == 1:
                mode = .one
                one?(.began, touches[0].location(in: self))
            case .none, .one:
                if mode == .one { one?(.cancelled, touches[0].location(in: self)) }
                mode = .two
                let (c, s) = pair()
                two?(.began, c, s)
            case .two, .done:
                break
            }
        }

        override func touchesMoved(_ t: Set<UITouch>, with event: UIEvent?) {
            switch mode {
            case .one: one?(.moved, touches[0].location(in: self))
            case .two:
                let (c, s) = pair()
                two?(.moved, c, s)
            case .none, .done: break
            }
        }

        override func touchesEnded(_ t: Set<UITouch>, with event: UIEvent?) { lift(t, cancelled: false) }
        override func touchesCancelled(_ t: Set<UITouch>, with event: UIEvent?) { lift(t, cancelled: true) }

        private func lift(_ t: Set<UITouch>, cancelled: Bool) {
            let p = touches.first?.location(in: self) ?? .zero
            let pair = touches.count >= 2 ? self.pair() : nil
            touches.removeAll { t.contains($0) }
            switch mode {
            case .one:
                one?(cancelled ? .cancelled : .ended, p)
            case .two where touches.count < 2:
                if let (c, s) = pair { two?(cancelled ? .cancelled : .ended, c, s) }
            default:
                break
            }
            if mode != .none && !(mode == .two && touches.count >= 2) { mode = touches.isEmpty ? .none : .done }
        }
    }
}
