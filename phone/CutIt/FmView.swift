import SwiftUI

/// The fm screen's tabs.
enum FmTab: String, CaseIterable {
    case voices, operators, lfo = "lfo & pitch", effects
}

/// The fm patch's instrument (Brendan, 2026-12-04: "control the whole voice ... effects and aspects of the voice,
/// both"), as the DX7 lays a voice out: the library of voices, the operators, the LFO and pitch envelope, and the
/// FM-1's effects. Each move goes into the voice the FM-1 is playing, and a preset saved keeps it (u_sound.lua's
/// R.VOICE_PARAMS). The voices are the DX7 library's and the FM-1's own, by family, and the instrument presets saved.
struct FmView: View {
    @Environment(Cut.self) private var cut

    var body: some View {
        VStack(spacing: 6) {
            // The operators tab again, from one operator, is all six.
            Tabs(tab: Binding(get: { cut.fmTab }, set: { t in
                if t == .operators && cut.fmTab == .operators { cut.fmOperator = nil }
                cut.fmTab = t
            }))
            Group {
                switch cut.fmTab {
                case .voices: FmVoices()
                case .operators:
                    if let op = cut.fmOperator { FmOperator(op: op) } else { FmOperators() }
                case .lfo: FmLfo()
                case .effects: FmEffects()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
}

// MARK: - the voices

/// The library: its families down the left, the FM-1's own first and the presets saved next, and a family's voices
/// beside them, tapped to play. The family on show starts as the voice's.
struct FmVoices: View {
    @Environment(Cut.self) private var cut

    private static let saved = "saved"
    private var families: [String] { [Lists.families[0], Self.saved] + Lists.families.dropFirst() }

    private var family: String {
        if let f = cut.fmFamily { return f }
        if cut.inst != nil { return Self.saved }
        if let v = cut.voice, let n = cut.banks[v.bank]?.voices[safe: v.number - 1],
           Lists.families.indices.contains(n.family - 1) {
            return Lists.families[n.family - 1]
        }
        return Lists.families[0]
    }

    /// One voice in a family's list: its bank and voice, 1 the first.
    private struct Entry: Identifiable {
        var id: Int { bank * 100 + number }
        let bank: Int, number: Int, name: String, tag: String
    }

    /// The first of the FM-1's own banks: its voices are numbered as its screen numbers them, 001 to 128.
    private var fm1: Int? {
        cut.banks.keys.sorted().first { cut.banks[$0]?.voices.first?.family == 1 }
    }

    private var entries: [Entry] {
        guard let f = Lists.families.firstIndex(of: family) else { return [] }
        let first = fm1
        return cut.banks.keys.sorted().flatMap { b -> [Entry] in
            guard let bank = cut.banks[b] else { return [] }
            return bank.voices.enumerated().compactMap { i, v in
                guard v.family == f + 1 else { return nil }
                let tag = f == 0 && first != nil ? String(format: "%03d", (b - first!) * 32 + i + 1) : bank.tag
                return Entry(bank: b, number: i + 1, name: v.name, tag: tag)
            }
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(families, id: \.self) { f in
                        Button { Tick.down(); cut.fmFamily = f } label: {
                            Text(f).font(.system(size: 12, weight: f == family ? .semibold : .regular))
                                .frame(maxWidth: .infinity, minHeight: 16, alignment: .leading).padding(.leading, 8)
                                .foregroundStyle(f == family ? Theme.ink : Theme.dim)
                                .background(f == family ? Theme.amber : .clear, in: .rect(cornerRadius: 4))
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(width: 136)
            .scrollIndicators(.visible)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 4), spacing: 4) {
                        if family == Self.saved { savedCells } else { voiceCells }
                    }
                }
                .frame(maxWidth: .infinity)
                .scrollIndicators(.visible)
                .onAppear { if let v = cut.voice { proxy.scrollTo(v.bank * 100 + v.number, anchor: .center) } }
                // Another family starts at its top.
                .id(family)
            }
        }
        .padding(6)
        .background(Theme.alt, in: .rect(cornerRadius: 7))
    }

    @ViewBuilder private var voiceCells: some View {
        ForEach(entries) { e in
            let on = cut.inst == nil && cut.voice?.bank == e.bank && cut.voice?.number == e.number
            cell(e.name, e.tag, on: on) { cut.press("sound", "voice", e.bank, e.number) }
                .id(e.id)
        }
    }

    @ViewBuilder private var savedCells: some View {
        ForEach(cut.insts) { p in
            cell((p.parent == nil ? "" : "\u{2003}") + p.shown, "", on: cut.inst == p.name) {
                cut.press("sound", "inst", p.name)
            }
        }
    }

    private func cell(_ name: String, _ tag: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button { Tick.down(); action() } label: {
            HStack(spacing: 4) {
                Text(name).font(.system(size: 13, weight: on ? .semibold : .regular)).lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Text(tag).font(.system(size: 9)).foregroundStyle(on ? Theme.ink : Theme.scale)
            }
            .padding(.horizontal, 7)
            .frame(maxWidth: .infinity, minHeight: 28)
            .foregroundStyle(on ? Theme.ink : Theme.text)
            .background(on ? Theme.amber : Theme.field, in: .rect(cornerRadius: 5))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: - a voice's settings

/// A setting of the voice, by its name in Lists.voiceParams: its place, its value and its top.
struct Setting {
    let i: Int
    init(_ name: String) { i = Lists.voiceParams.firstIndex(of: name) ?? 0 }
    init(op: Int, _ name: String) { self.init("op\(op)-\(name)") }
    var top: Int { Lists.voiceTops[i] }
}

/// A knob on one setting of the voice: its value, 0 to its top, shown as `text` says or as the number itself.
struct VoiceKnob: View {
    @Environment(Cut.self) private var cut
    let label: String
    let setting: Setting
    var size: CGFloat = 40
    var text: ((Int) -> String)? = nil

    var body: some View {
        let v = cut.voice?.value(setting.i) ?? 0
        let top = Double(setting.top)
        Knob(label: label, value: Double(v) / top, text: text?(v) ?? String(v), color: Theme.amber, size: size) {
            cut.edit(setting.i, Int(($0 * top).rounded()))
        }
    }
}

/// A switch on a setting of the voice that is 0 or 1, or a choice of one of its values.
struct VoiceButton: View {
    @Environment(Cut.self) private var cut
    let title: String
    let setting: Setting
    /// The value it chooses; nil for an on-off.
    var value: Int? = nil
    var width: CGFloat? = 80

    var body: some View {
        let v = cut.voice?.value(setting.i) ?? 0
        let on = value.map { v == $0 } ?? (v == 1)
        Button {
            Tick.down()
            cut.edit(setting.i, value ?? (on ? 0 : 1))
        } label: {
            Text(title).font(.system(size: 12, weight: on ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: width, height: 24).frame(maxWidth: width == nil ? .infinity : nil)
                .foregroundStyle(on ? Theme.ink : Theme.text)
                .background(on ? Theme.selection : Theme.field, in: .rect(cornerRadius: 5))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// A block of the screen, its title at its top left.
struct FmBlock<Content: View>: View {
    var title: String? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title { Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.dim) }
            content()
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.alt, in: .rect(cornerRadius: 7))
    }
}

enum Fm {
    /// An operator's frequency: a ratio to the note, 0.50 for coarse 0, or in fixed mode a frequency in Hz,
    /// 1, 10, 100 or 1000 by coarse, times 10 to the fine / 100 (Dexed's).
    static func frequency(fixed: Bool, coarse: Int, fine: Int) -> String {
        if fixed {
            let hz = pow(10, Double(coarse % 4) + Double(fine) / 100)
            return hz >= 1000 ? String(format: "%.1fk", hz / 1000) : String(format: hz >= 100 ? "%.0f" : "%.1f", hz)
        }
        let r = (coarse == 0 ? 0.5 : Double(coarse)) * (1 + Double(fine) / 100)
        return String(format: "%.2f", r)
    }

    /// A note as Yamaha names it, middle C (60) C3.
    static func note(_ midi: Int) -> String { Lists.keys.names[((midi % 12) + 12) % 12] + String(midi / 12 - 2) }
}

// MARK: - the operators

/// The algorithm, its feedback and key sync, and each operator's level, frequency, detune and envelope. An
/// operator's number or envelope tapped opens all of it.
struct FmOperators: View {
    @Environment(Cut.self) private var cut

    private var algorithm: Int { (cut.voice?.value(Setting("algorithm").i) ?? 0) + 1 }

    var body: some View {
        HStack(spacing: 8) {
            VStack(spacing: 8) {
                AlgorithmView(n: algorithm).frame(height: 104)
                HStack(spacing: 4) {
                    step("chevron.left", -1)
                    Text("algorithm \(algorithm)").font(.system(size: 13)).foregroundStyle(Theme.dim)
                        .monospacedDigit().frame(minWidth: 82)
                    step("chevron.right", 1)
                }
                VoiceKnob(label: "feedback", setting: Setting("feedback"))
                VoiceButton(title: "key sync", setting: Setting("osc-sync"))
                Spacer(minLength: 0)
            }
            .padding(6)
            .frame(width: 136)
            .frame(maxHeight: .infinity)
            .background(Theme.alt, in: .rect(cornerRadius: 7))
            HStack(spacing: 2) {
                ForEach(1...6, id: \.self) { op in column(op) }
            }
        }
    }

    private func step(_ icon: String, _ by: Int) -> some View {
        Button {
            Tick.down()
            cut.edit(Setting("algorithm").i, (algorithm - 1 + by + 32) % 32)
        } label: {
            Image(systemName: icon).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.text)
                .frame(width: 22, height: 26).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func column(_ op: Int) -> some View {
        let v = cut.voice
        let fixed = v?.value(Setting(op: op, "fixed").i) == 1
        let coarse = v?.value(Setting(op: op, "coarse").i) ?? 0
        let fine = v?.value(Setting(op: op, "fine").i) ?? 0
        return VStack(spacing: 6) {
            OperatorButton(op: op, algorithm: algorithm, lit: false) { cut.fmOperator = op }
            VoiceKnob(label: "level", setting: Setting(op: op, "level"))
            VoiceKnob(label: fixed ? "Hz" : "ratio", setting: Setting(op: op, "coarse")) { _ in
                Fm.frequency(fixed: fixed, coarse: coarse, fine: fine)
            }
            VoiceKnob(label: "detune", setting: Setting(op: op, "detune")) { String(format: "%+d", $0 - 7) }
            Envelope(op: op).frame(maxWidth: .infinity).frame(height: 44)
                .contentShape(.rect).onTapGesture { Tick.down(); cut.fmOperator = op }
            Text("envelope").font(.system(size: 11)).foregroundStyle(Theme.label)
        }
        .frame(maxWidth: .infinity)
    }
}

/// An operator's number: filled for one that is heard (a carrier), outlined for a modulator; pink while its own
/// settings are on show.
struct OperatorButton: View {
    let op: Int
    let algorithm: Int
    let lit: Bool
    let action: () -> Void

    var body: some View {
        let carrier = Algorithm.all[safe: algorithm - 1]?.carriers.contains(op) ?? false
        Button { Tick.down(); action() } label: {
            Text("\(op)").font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 22)
                .foregroundStyle(lit || carrier ? Theme.ink : Theme.text)
                .background(lit ? Theme.selection : (carrier ? Theme.amber : Theme.field), in: .rect(cornerRadius: 5))
                .overlay {
                    if !lit && !carrier { RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.text, lineWidth: 1.5) }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// An algorithm drawn: each operator a box, the carriers along the bottom, each modulator over what it modulates,
/// its feedback a loop.
struct AlgorithmView: View {
    let n: Int

    var body: some View {
        Canvas { ctx, size in
            guard let a = Algorithm.all[safe: n - 1] else { return }
            let cols = CGFloat((a.at.values.map { $0.0 }.max() ?? 0) + 1)
            let rows = CGFloat((a.at.values.map { $0.1 }.max() ?? 0) + 1)
            let bw: CGFloat = 20, bh: CGFloat = 15
            let gx = min(26, (size.width - bw) / max(1, cols - 1))
            let gy = min(26, (size.height - bh - 10) / max(1, rows - 1))
            let w = (cols - 1) * gx + bw
            let x0 = (size.width - w) / 2
            let bottom = size.height - bh - 8
            func box(_ op: Int) -> CGRect {
                let p = a.at[op] ?? (0, 0)
                return CGRect(x: x0 + CGFloat(p.0) * gx, y: bottom - CGFloat(p.1) * gy, width: bw, height: bh)
            }
            var cords = Path()
            for (m, t) in a.cords {
                let from = box(m), to = box(t)
                cords.move(to: CGPoint(x: from.midX, y: from.maxY))
                cords.addLine(to: CGPoint(x: to.midX, y: to.minY))
            }
            // The carriers into one line under them.
            let cs = a.carriers.map(box)
            for c in cs {
                cords.move(to: CGPoint(x: c.midX, y: c.maxY))
                cords.addLine(to: CGPoint(x: c.midX, y: c.maxY + 6))
            }
            if let l = cs.map(\.midX).min(), let r = cs.map(\.midX).max(), l < r {
                cords.move(to: CGPoint(x: l, y: cs[0].maxY + 6))
                cords.addLine(to: CGPoint(x: r, y: cs[0].maxY + 6))
            }
            // Feedback: out of the top of one, round its right side, into the top of the other.
            let (ff, ft) = a.feedback
            let f = box(ff), t = box(ft)
            let top = min(f.minY, t.minY) - 5
            let side = max(f.maxX, t.maxX) + 4
            cords.move(to: CGPoint(x: f.maxX, y: f.midY))
            cords.addLine(to: CGPoint(x: side, y: f.midY))
            cords.addLine(to: CGPoint(x: side, y: top))
            cords.addLine(to: CGPoint(x: t.midX, y: top))
            cords.addLine(to: CGPoint(x: t.midX, y: t.minY))
            ctx.stroke(cords, with: .color(Theme.dim), lineWidth: 1.2)
            for op in 1...6 {
                let r = box(op)
                let carrier = a.carriers.contains(op)
                let shape = Path(roundedRect: r, cornerRadius: 3)
                ctx.fill(shape, with: .color(carrier ? Theme.amber : Theme.field))
                if !carrier { ctx.stroke(shape, with: .color(Theme.text), lineWidth: 1.2) }
                ctx.draw(Text("\(op)").font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(carrier ? Theme.ink : Theme.text), at: CGPoint(x: r.midX, y: r.midY))
            }
        }
    }
}

/// An envelope, a DX7's four rates and levels: from level 4 up to 1, 2 and 3, held there while the note is, then
/// back to 4. Its points dragged move them: across, a segment's rate, faster to the left; up and down, its level.
struct Envelope: View {
    @Environment(Cut.self) private var cut
    /// The operator's, or nil for the pitch envelope's.
    let op: Int?
    var big = false
    var color: Color = Theme.amber
    @State private var dragging: Int?

    private func setting(_ name: String, _ k: Int) -> Setting {
        op.map { Setting(op: $0, "\(name)\(k)") } ?? Setting("pitch-\(name)\(k)")
    }

    private func values() -> (rates: [Int], levels: [Int]) {
        let v = cut.voice
        return ((1...4).map { v?.value(setting("rate", $0).i) ?? 0 }, (1...4).map { v?.value(setting("level", $0).i) ?? 0 })
    }

    /// Each segment's share of the width at most, the hold a little less. The rates crowd near 99, so a
    /// segment's width is the root of how slow it is.
    private static let hold: CGFloat = 0.4
    private static func span(_ rate: Int) -> CGFloat { max(0.04, (CGFloat(99 - rate) / 99).squareRoot()) }

    /// The six points, start to end: level 4, 1, 2, 3, 3 held, 4.
    private func points(_ size: CGSize) -> [CGPoint] {
        let (r, l) = values()
        let s = size.width / (4 + Self.hold)
        func y(_ level: Int) -> CGFloat { size.height - CGFloat(level) / 99 * size.height }
        var x: CGFloat = 0
        var p = [CGPoint(x: 0, y: y(l[3]))]
        for k in 0..<3 {
            x += s * Self.span(r[k])
            p.append(CGPoint(x: x, y: y(l[k])))
        }
        x += s * Self.hold
        p.append(CGPoint(x: x, y: y(l[2])))
        x += s * Self.span(r[3])
        p.append(CGPoint(x: x, y: y(l[3])))
        return p
    }

    /// The points that move, and the rate and level of the segment each one ends: 1 to 3, and 4 at the end.
    private struct Moving {
        let point: Int, k: Int
    }
    private static let moving = [Moving(point: 1, k: 1), Moving(point: 2, k: 2), Moving(point: 3, k: 3),
                                 Moving(point: 5, k: 4)]

    var body: some View {
        GeometryReader { g in
            let inset: CGFloat = big ? 8 : 3
            let area = CGSize(width: g.size.width - inset * 2, height: g.size.height - inset * 2)
            let p = points(area).map { CGPoint(x: $0.x + inset, y: $0.y + inset) }
            ZStack {
                RoundedRectangle(cornerRadius: 4).fill(Theme.alt)
                Path { path in path.addLines(p) }.stroke(color, lineWidth: big ? 2 : 1.5)
                ForEach(Self.moving, id: \.point) { m in
                    Circle().fill(dragging == m.k ? Theme.selection : color)
                        .frame(width: big ? 12 : 5, height: big ? 12 : 5).position(p[m.point])
                }
            }
            .contentShape(.rect)
            .gesture(big ? drag(p, area: area, inset: inset) : nil)
        }
    }

    private func drag(_ p: [CGPoint], area: CGSize, inset: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { d in
                if dragging == nil {
                    let near = Self.moving.min { hypot(p[$0.point].x - d.startLocation.x, p[$0.point].y - d.startLocation.y)
                        < hypot(p[$1.point].x - d.startLocation.x, p[$1.point].y - d.startLocation.y) }
                    guard let near, hypot(p[near.point].x - d.startLocation.x, p[near.point].y - d.startLocation.y) < 44
                    else { return }
                    Tick.down()
                    dragging = near.k
                }
                guard let k = dragging, let m = Self.moving.first(where: { $0.k == k }) else { return }
                let s = area.width / (4 + Self.hold)
                let before = p[m.point - 1].x - inset
                let span = (d.location.x - inset - before) / s
                let rate = Int((99 - 99 * pow(min(1, max(0, span)), 2)).rounded())
                let level = Int((99 * (1 - (d.location.y - inset) / area.height)).rounded())
                cut.edit(setting("rate", k).i, rate)
                cut.edit(setting("level", k).i, max(0, min(99, level)))
            }
            .onEnded { _ in dragging = nil }
    }
}

// MARK: - one operator

/// One operator, all of it: its envelope, dragged by its points or set by its knobs, its frequency, how it answers
/// velocity and the LFO, and its keyboard scaling.
struct FmOperator: View {
    @Environment(Cut.self) private var cut
    let op: Int

    private var algorithm: Int { (cut.voice?.value(Setting("algorithm").i) ?? 0) + 1 }
    private func s(_ name: String) -> Setting { Setting(op: op, name) }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                ForEach(1...6, id: \.self) { o in
                    OperatorButton(op: o, algorithm: algorithm, lit: o == op) {
                        cut.fmOperator = o == op ? nil : o
                    }
                }
            }
            HStack(alignment: .top, spacing: 10) {
                VStack(spacing: 8) {
                    Envelope(op: op, big: true).frame(maxHeight: .infinity)
                    HStack(spacing: 0) {
                        ForEach(1...4, id: \.self) { k in
                            VoiceKnob(label: "rate \(k)", setting: s("rate\(k)"), size: 34).frame(width: 48)
                        }
                        ForEach(1...4, id: \.self) { k in
                            VoiceKnob(label: "level \(k)", setting: s("level\(k)"), size: 34).frame(width: 48)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                right.frame(width: 290)
            }
        }
    }

    private var right: some View {
        let v = cut.voice
        let fixed = v?.value(s("fixed").i) == 1
        let coarse = v?.value(s("coarse").i) ?? 0
        let fine = v?.value(s("fine").i) ?? 0
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                VoiceButton(title: "ratio", setting: s("fixed"), value: 0, width: 62)
                VoiceButton(title: "fixed", setting: s("fixed"), value: 1, width: 62)
                Spacer(minLength: 0)
                VoiceKnob(label: "coarse", setting: s("coarse"), size: 34) { _ in
                    Fm.frequency(fixed: fixed, coarse: coarse, fine: fine)
                }
                .frame(width: 64)
                VoiceKnob(label: "fine", setting: s("fine"), size: 34).frame(width: 64)
            }
            HStack(spacing: 0) {
                VoiceKnob(label: "velocity", setting: s("velocity"), size: 34).frame(width: 64)
                VoiceKnob(label: "amp mod", setting: s("amp-mod"), size: 34).frame(width: 64)
                VoiceKnob(label: "rate scale", setting: s("rate-scale"), size: 34).frame(width: 64)
                VoiceKnob(label: "detune", setting: s("detune"), size: 34) { String(format: "%+d", $0 - 7) }
                    .frame(width: 64)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            Text("keyboard scaling").font(.system(size: 12)).foregroundStyle(Theme.dim)
            Scaling(op: op).frame(height: 40)
            HStack(spacing: 0) {
                VoiceKnob(label: "left depth", setting: s("left-depth"), size: 34).frame(width: 64)
                CurveButton(setting: s("left-curve")).frame(width: 49)
                VoiceKnob(label: "break", setting: s("break"), size: 34) { Fm.note($0 + 21) }.frame(width: 64)
                CurveButton(setting: s("right-curve")).frame(width: 49)
                VoiceKnob(label: "right depth", setting: s("right-depth"), size: 34).frame(width: 64)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

/// A keyboard scaling curve, tapped to the next of its four.
struct CurveButton: View {
    @Environment(Cut.self) private var cut
    let setting: Setting

    var body: some View {
        let v = cut.voice?.value(setting.i) ?? 0
        Button { Tick.down(); cut.edit(setting.i, (v + 1) % 4) } label: {
            Text(Lists.curves[safe: v] ?? "").font(.system(size: 12))
                .frame(width: 46, height: 24).foregroundStyle(Theme.text)
                .background(Theme.field, in: .rect(cornerRadius: 5)).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// An operator's keyboard scaling drawn: its level across the keys, from its depth at each end, by its curves, to
/// none at its break point.
struct Scaling: View {
    @Environment(Cut.self) private var cut
    let op: Int

    var body: some View {
        let v = cut.voice
        func s(_ n: String) -> Int { v?.value(Setting(op: op, n).i) ?? 0 }
        let brk = CGFloat(s("break")) / 99
        let sides = [(s("left-depth"), s("left-curve")), (s("right-depth"), s("right-curve"))]
        return Canvas { ctx, size in
            ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 4), with: .color(Theme.alt))
            let mid = size.height / 2, bx = brk * size.width
            var p = Path()
            for (side, (depth, curve)) in sides.enumerated() {
                let steps = 24
                for i in 0...steps {
                    let t = CGFloat(i) / CGFloat(steps)           // 0 at the break point, 1 at the end
                    let x = side == 0 ? bx - t * bx : bx + t * (size.width - bx)
                    let shape = curve == 1 || curve == 2 ? (exp(3 * t) - 1) / (exp(3) - 1) : t
                    let sign: CGFloat = curve >= 2 ? 1 : -1
                    let y = mid - sign * shape * CGFloat(depth) / 99 * (mid - 3)
                    if i == 0 && side == 0 { p.move(to: CGPoint(x: x, y: y)) }
                    else if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                }
            }
            ctx.stroke(p, with: .color(Theme.amber), lineWidth: 1.5)
            var b = Path()
            b.move(to: CGPoint(x: bx, y: 2))
            b.addLine(to: CGPoint(x: bx, y: size.height - 2))
            ctx.stroke(b, with: .color(Theme.scale), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
        }
    }
}

// MARK: - the LFO and pitch

/// The voice's LFO, its wave and speeds and how deep it goes, and its pitch envelope and transpose.
struct FmLfo: View {
    @Environment(Cut.self) private var cut

    var body: some View {
        HStack(spacing: 8) {
            FmBlock(title: "lfo") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                    ForEach(Lists.lfoWaves.indices, id: \.self) { w in
                        VoiceButton(title: Lists.lfoWaves[w], setting: Setting("lfo-wave"), value: w, width: nil)
                    }
                }
                HStack(spacing: 0) {
                    VoiceKnob(label: "speed", setting: Setting("lfo-speed")).frame(width: 78)
                    VoiceKnob(label: "delay", setting: Setting("lfo-delay")).frame(width: 78)
                    VoiceKnob(label: "pitch depth", setting: Setting("lfo-pitch")).frame(width: 78)
                    VoiceKnob(label: "amp depth", setting: Setting("lfo-amp")).frame(width: 78)
                }
                .frame(maxWidth: .infinity).padding(.top, 8)
                HStack(spacing: 0) {
                    VoiceKnob(label: "pitch sens", setting: Setting("pitch-sens")).frame(width: 78)
                    VoiceButton(title: "key sync", setting: Setting("lfo-sync"))
                    Spacer(minLength: 0)
                }
                .padding(.leading, 6).padding(.top, 8)
            }
            .frame(width: 336)
            FmBlock(title: "pitch") {
                Envelope(op: nil, big: true, color: Theme.text).frame(maxHeight: .infinity)
                HStack(alignment: .bottom, spacing: 2) {
                    VStack(spacing: 6) {
                        HStack(spacing: 0) {
                            ForEach(1...4, id: \.self) { k in
                                VoiceKnob(label: "rate \(k)", setting: Setting("pitch-rate\(k)"), size: 34).frame(width: 52)
                            }
                        }
                        HStack(spacing: 0) {
                            ForEach(1...4, id: \.self) { k in
                                VoiceKnob(label: "level \(k)", setting: Setting("pitch-level\(k)"), size: 34).frame(width: 52)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    VoiceKnob(label: "transpose", setting: Setting("transpose")) { Fm.note($0 + 36) }
                        .padding(.trailing, 12)
                }
            }
        }
    }
}

// MARK: - the effects

/// The FM-1's six effects, a block each: its name the on-off, its type where it has one, and its knobs. They are
/// the instrument's parameters (cut-it-instruments.txt), not the voice's.
struct FmEffects: View {
    @Environment(Cut.self) private var cut
    /// What an effect's amount was when its name turned it off, to turn it back on at.
    @State private var was: [String: Double] = [:]

    private func value(_ name: String) -> Double { cut.params.first { $0.name == name }?.value ?? 0 }

    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 4) {
            GridRow {
                block("filter", on: "filter", switches: true, types: ("filter-type", ["LPF", "BPF", "HPF"]),
                      knobs: [("cutoff", "cutoff", 107), ("resonance", "resonance", 10)])
                block("reverb", on: "reverb", types: ("reverb-type", ["room", "hall", "plate"]),
                      knobs: [("mix", "reverb", 100), ("decay", "reverb-decay", 100)])
            }
            GridRow {
                block("delay", on: "delay",
                      knobs: [("mix", "delay", 100), ("time", "delay-time", 100), ("feedback", "delay-feedback", 100)])
                block("drive", on: "drive",
                      knobs: [("amount", "drive", 100), ("tone", "drive-tone", 100), ("level", "drive-level", 100)])
            }
            GridRow {
                block("chorus", on: "chorus",
                      knobs: [("mix", "chorus", 100), ("rate", "chorus-rate", 100), ("depth", "chorus-depth", 100)])
                block("phaser", on: "phaser",
                      knobs: [("mix", "phaser", 100), ("rate", "phaser-rate", 100), ("depth", "phaser-depth", 100)])
            }
        }
    }

    /// on: the parameter that is its on-off, a switch of its own, or else its amount, on above 0.
    private func block(_ title: String, on: String, switches: Bool = false, types: (String, [String])? = nil,
                       knobs: [(String, String, Int)]) -> some View {
        let lit = value(on) > 0
        return HStack(alignment: .top, spacing: 6) {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    Tick.down()
                    if switches {
                        cut.control("instrument", on, lit ? 0 : 1)
                    } else if lit {
                        was[on] = value(on)
                        cut.control("instrument", on, 0)
                    } else {
                        cut.control("instrument", on, was[on] ?? 0.5)
                    }
                } label: {
                    Text(title).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 9).frame(height: 24)
                        .foregroundStyle(lit ? Theme.ink : Theme.text)
                        .background(lit ? Theme.amber : Theme.field, in: .rect(cornerRadius: 5)).contentShape(.rect)
                }
                .buttonStyle(.plain)
                if let types {
                    let (param, names) = types
                    let at = Int((value(param) * Double(names.count - 1)).rounded())
                    HStack(spacing: 3) {
                        ForEach(names.indices, id: \.self) { i in
                            Button {
                                Tick.down()
                                cut.control("instrument", param, Double(i) / Double(names.count - 1))
                            } label: {
                                Text(names[i]).font(.system(size: 11, weight: i == at ? .semibold : .regular))
                                    .frame(width: 41, height: 24)
                                    .foregroundStyle(i == at ? Theme.ink : Theme.text)
                                    .background(i == at ? Theme.selection : Theme.field, in: .rect(cornerRadius: 5))
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            ForEach(knobs.indices, id: \.self) { i in
                let k = knobs[i]
                let v = value(k.1)
                Knob(label: k.0, value: v, text: String(Int((v * Double(k.2)).rounded())), color: Theme.amber, size: 40) {
                    cut.control("instrument", k.1, $0)
                }
                .frame(width: 60)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.alt, in: .rect(cornerRadius: 7))
    }
}
