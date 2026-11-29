import SwiftUI

@main
struct CutItApp: App {
    @State private var cut = Cut()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(cut)
                .preferredColorScheme(.dark)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .onAppear {
                    UIApplication.shared.isIdleTimerDisabled = true
                    cut.start()
                }
                .onChange(of: phase) { _, now in
                    if now == .active { cut.cameBack() }
                }
        }
    }
}

/// Cut It's colors: neons on black, to be read at a glance in a dark, loud room (Brendan, 2026-11-29: "higher
/// contrast, mostly neons. This will need to be read in low lighting, high-energy environments"; Crwth's built-in
/// theme before, "for now", 2026-11-28).
enum Theme {
    /// The background, behind everything.
    static let back = hex(0x000000)
    /// Every other row: a shade off the background, a grid's ground.
    static let alt = hex(0x121218)
    /// The highlighted row: a field, a chooser, a row or button not lit, a grid's lines.
    static let field = hex(0x24242E)
    /// A panel: what opens over the page.
    static let panel = hex(0x2E2E3A)
    /// An edge: an outline.
    static let edge = hex(0x7A7A99)
    /// Text, and numbers and other secondary values.
    static let text = hex(0x00F0FF)
    static let dim = hex(0xE6E6F0)
    /// A label: a column's or a control's name.
    static let label = hex(0xFF2BD6)
    /// The accent: what stands out, a note or a step.
    static let accent = hex(0x00F0FF)
    /// The selection, and the text on it and on anything lit.
    static let selection = hex(0xFF2BD6)
    static let ink = hex(0x000000)
    /// A button, and a button pressed.
    static let button = hex(0x6E6BFF)
    static let buttonOn = hex(0xC9A8FF)
    /// A slider: a knob's or a bar's value.
    static let slider = hex(0xFF2BD6)
    /// What's playing: the playing row's text and the bar at its edge.
    static let playing = hex(0x39FF14)
    /// The scale: a grid's bar lines.
    static let scale = hex(0x66667A)
    /// Settled, failed, a caution, and another instrument's notes: green, red, amber and blue.
    static let green = hex(0x39FF14)
    static let red = hex(0xFF3355)
    static let amber = hex(0xFF9500)
    static let blue = button
    /// A grid's lines between steps.
    static let line = field

    /// The patches' colors: eight neons.
    static let patches: [Color] = [
        hex(0xFF2BD6), hex(0x00F0FF), hex(0xFF9500), hex(0x39FF14),
        hex(0x8F6BFF), hex(0xFFF200), hex(0xFF3355), hex(0x4DA6FF),
    ]
    /// One of the eight patch colors, 1 to 8; a row's is `cut.color(row)`, its patch's own.
    static func patch(_ c: Int) -> Color { (1...8).contains(c) ? patches[c - 1] : text }

    private static func hex(_ v: UInt32) -> Color {
        Color(.sRGB, red: Double(v >> 16 & 0xFF) / 255, green: Double(v >> 8 & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

extension ClosedRange where Bound == Int {
    /// Where v sits in the range, 0 its lowest and 1 its highest, held to it: what the patch takes for a value it
    /// scales to the range.
    func fraction(_ v: Double) -> Double {
        let lo = Double(lowerBound), hi = Double(upperBound)
        return (Swift.max(lo, Swift.min(hi, v)) - lo) / (hi - lo)
    }

    /// v held to the range.
    func clamp(_ v: Int) -> Int { Swift.max(lowerBound, Swift.min(upperBound, v)) }
}

extension Cut {
    /// A row's color: its patch's own, kept through a move (Brendan, 2026-11-29).
    func color(_ row: Int) -> Color { Theme.patch(hue(row)) }
}

/// A list of choices the patch takes as a place in a list of its own, which Lists.swift copies: the first goes out
/// as `first`, the next as one more. The app sends a choice's place only through `value`.
struct Choices {
    let first: Int
    let names: [String]

    /// What the choice at i, 0 the first on screen, goes out as.
    func value(_ i: Int) -> Int { first + i }
    /// Where a place the patch sent is on screen, 0 the first: outside the list for one that isn't a choice yet.
    func index(_ v: Int) -> Int { v - first }
    /// The name of a place the patch sent, the nearest choice's for one outside the list.
    func name(_ v: Int) -> String { names[Swift.max(0, Swift.min(names.count - 1, index(v)))] }
}

extension Lists {
    /// Where a generator control's value sits, 0 to 1, as c_melody scales it: its range in R.SCALED, else 0 to 100.
    static func fraction(_ control: String, _ v: Int) -> Double {
        (scaled[control] ?? 0...100).fraction(Double(v))
    }

    /// A generator control's value held to its range in R.SCALED, else to 0 to 100: what `melody set` takes it as.
    static func clamp(_ control: String, _ v: Int) -> Int {
        (scaled[control] ?? 0...100).clamp(v)
    }
}

/// One haptic tick per cell a finger crosses.
@MainActor
enum Tick {
    private static let select = UISelectionFeedbackGenerator()
    private static let press = UIImpactFeedbackGenerator(style: .light)
    static func cell() { select.selectionChanged() }
    static func down() { press.impactOccurred() }
}

/// The Launchpad's two columns down each side, the page between them, or the line check in its place while test
/// mode is on. Choosing a page turns test mode off, which brings the page back.
struct RootView: View {
    @Environment(Cut.self) private var cut

    var body: some View {
        HStack(spacing: 6) {
            Rail(side: .left)
            VStack(spacing: 4) {
                // Nothing heard from the instrument, or the instrument not hearing the phone.
                if !cut.linked || cut.unheard {
                    Text(cut.linked ? "not heard" : "no link").font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 22)
                        .foregroundStyle(Theme.ink)
                        .background(Theme.red, in: .rect(cornerRadius: 4))
                }
                Group {
                    if cut.testMode { LineCheckView() } else { page }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            // The page outlined, apart from the columns either side (Brendan, 2026-11-28, from three drafts).
            .padding(6)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.edge, lineWidth: 1))
            Rail(side: .right)
        }
        .padding(.vertical, 4)
        .background(Theme.back)
        // Text in Crwth's color, wherever a view doesn't say another.
        .foregroundStyle(Theme.text)
        .tint(Theme.accent)
        // The reset knob positions grid, over everything while it's open, from the songs page alone.
        .overlay {
            if cut.resetsOpen && cut.pageName == "songs" && !cut.testMode {
                ZStack {
                    Color.black.opacity(0.62).ignoresSafeArea().onTapGesture { cut.resetsOpen = false }
                    ResetsGrid()
                }
            }
        }
        .onChange(of: cut.pageName) { cut.resetsOpen = false }
    }

    @ViewBuilder private var page: some View {
        switch cut.pageKind {
        // A patch's behavior page or its setup: its one screen, on the behavior's tab or the instrument's (Brendan,
        // 2026-11-29).
        case "behavior", "setup":
            if cut.pagePatch != nil {
                PatchScreen()
            } else if cut.pageKind == "setup" {
                AddPatchView()
            } else {
                PerformView()
            }
        case "songs": SongsView()
        case "diag": DiagView()
        default: PerformView()
        }
    }
}

/// A column: eight buttons, in each patch's color; dark for a row with none, but for the row being given one, whose
/// right button is lit as a patch's setup is. Over each, what its buttons are for; under the left one, songs.
struct Rail: View {
    enum Side { case left, right }
    let side: Side
    @Environment(Cut.self) private var cut

    var body: some View {
        VStack(spacing: 3) {
            head
            rows
            foot.padding(.top, 3)
        }
    }

    /// What the column's buttons are for: a patch's behavior on the left, its instrument on the right
    /// (Brendan, 2026-11-24: "the left and right columns are easy to forget about the functionality of. Can they
    /// have small labels on top?"; short, white and larger, 2026-11-28; each as wide as its column, the same day).
    /// Both heads the same height, so each row stays across from its own.
    private var head: some View {
        let word = side == .left ? "BHVR" : "INST"
        return Text(word)
            .font(.system(size: Self.filling(word, 57), weight: .semibold)).foregroundStyle(Theme.label)
            .lineLimit(1).minimumScaleFactor(0.9)
            .frame(width: 58, height: 32)
    }

    /// The largest size at which a word in the heads' face fits `width`, measured at each size tried, as the system
    /// face's letters space differently at text sizes and display sizes.
    private static func filling(_ word: String, _ width: CGFloat) -> CGFloat {
        var size: CGFloat = 40
        while size > 8, (word as NSString).size(withAttributes:
            [.font: UIFont.systemFont(ofSize: size, weight: .semibold)]).width > width { size -= 0.5 }
        return size
    }

    /// The songs page, opened and closed, and lit as a selection while it's open (Brendan, 2026-11-24; the Organelle's aux
    /// did the same until 2026-11-28). Under the right column the same room, so each row stays across from its own.
    @ViewBuilder private var foot: some View {
        if side == .left {
            let open = cut.pageKind == "songs"
            Button {
                Tick.down()
                cut.press("patches", "aux")
            } label: {
                Text("songs").font(.system(size: 12, weight: open ? .semibold : .regular))
                    .frame(width: 58, height: 34)
                    .foregroundStyle(open ? Theme.ink : Theme.text)
                    .background(open ? Theme.selection : Theme.field, in: .rect(cornerRadius: 5))
            }
            .buttonStyle(.plain)
        } else if cut.pageKind == "songs" {
            // Undo and redo, the songs page's edits (Brendan, 2026-11-29: "both icons, to save horizontal space").
            HStack(spacing: 3) {
                Button { Tick.down(); cut.press("sections", "undo") } label: {
                    arrow("arrow.uturn.backward", cut.canUndo)
                }
                .disabled(!cut.canUndo).accessibilityLabel("undo")
                Button { Tick.down(); cut.press("sections", "redo") } label: {
                    arrow("arrow.uturn.forward", cut.canRedo)
                }
                .disabled(!cut.canRedo).accessibilityLabel("redo")
            }
            .buttonStyle(.plain)
            .frame(width: 58, height: 34)
        } else {
            Color.clear.frame(width: 58, height: 34)
        }
    }

    private func arrow(_ icon: String, _ on: Bool) -> some View {
        Image(systemName: icon).font(.system(size: 14, weight: .semibold))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(on ? Theme.text : Theme.scale)
            .background(Theme.field, in: .rect(cornerRadius: 5))
            .contentShape(.rect)
    }

    /// The rows' pitch, top to top, measured: they share the rail's height.
    @State private var pitch: CGFloat = 60

    private var rows: some View {
        VStack(spacing: 3) {
            ForEach(1...8, id: \.self) { row in RailRow(side: side, row: row, pitch: pitch) }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { pitch = ($0 + 3) / 8 }
    }
}

/// A rail's row: tapped, the patch's behavior page (left) or its setup (right); held and dragged, the patch moves to
/// another row, the rows between closing up, as a section or a song does in its list (Brendan, 2026-11-28). Both rails
/// show a drag on either, so a patch's two buttons move as one, and both are lit while its screen is open, on any of
/// its tabs (Brendan, 2026-11-29).
struct RailRow: View {
    let side: Rail.Side
    let row: Int
    let pitch: CGFloat
    @Environment(Cut.self) private var cut
    /// How far the finger has gone since the hold took, while it's held here.
    @GestureState private var held: CGFloat?

    var body: some View {
        let v = cut.patches[row - 1]
        let screen = cut.pageKind == "behavior" || cut.pageKind == "setup"
        let lit = cut.pageRow == row && (v != nil ? screen : side == .right && cut.pageKind == "setup")
        let adding = v == nil && cut.pageRow == row && cut.pageKind == "setup"
        let lifted = cut.railDrag?.from == row
        // An empty row's + larger and brighter (Brendan, 2026-11-28).
        let face = Text(title(v, adding))
            .font(.system(size: v == nil && side == .right ? 22 : 12, weight: lit ? .semibold : .regular))
            .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
            .padding(.horizontal, 3).frame(width: 58).frame(maxHeight: .infinity)
            .foregroundStyle(lit ? Theme.ink : (v == nil ? Theme.text.opacity(adding ? 1 : 0.8) : cut.color(row)))
            .background(fill(v, lit, adding), in: .rect(cornerRadius: 5))
            .contentShape(.rect)
            .scaleEffect(lifted ? 1.06 : 1)
            .shadow(color: .black.opacity(lifted ? 0.5 : 0), radius: 6, y: 3)
            .offset(y: offset)
            .zIndex(lifted ? 1 : 0)
            .animation(lifted ? nil : .easeOut(duration: 0.15), value: offset)
        Group {
            if v == nil {
                face.onTapGesture { tap() }
            } else {
                // Side by side: a tap waiting on the hold to fail never fires (tried, 2026-11-28). A drag of half a
                // row is too far for a tap, and a hold let go where it took moves nothing.
                face.onTapGesture { tap() }.simultaneousGesture(drag)
            }
        }
        .onChange(of: held) { was, now in
            if let now {
                if was == nil { Tick.down() }
                let d = Cut.RailDrag(from: row, offset: now, pitch: pitch)
                if was != nil, d.to != cut.railDrag?.to { Tick.cell() }
                cut.railDrag = d
            } else if cut.railDrag?.from == row {
                cut.railDrag = nil
            }
        }
    }

    private func tap() {
        Tick.down()
        // The patch's screen opens on the tab for the button: its behavior's, or its instrument's.
        cut.patchTab = false
        cut.press("patches", side == .left ? "left" : "right", row)
    }

    /// Held a moment, then dragged up or down, kept to the rows.
    private var drag: some Gesture {
        LongPressGesture(minimumDuration: 0.35)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .updating($held) { value, state, _ in
                guard case .second(true, let d) = value else { return }
                let y = d?.translation.height ?? 0
                state = min(CGFloat(8 - row) * pitch, max(CGFloat(1 - row) * pitch, y))
            }
            .onEnded { value in
                guard case .second(true, let d?) = value else { return }
                let to = Cut.RailDrag(from: row, offset: d.translation.height, pitch: pitch).to
                cut.railDrag = nil
                cut.movePatch(from: row, to: to)
            }
    }

    /// Where the row sits while a patch is dragged: the one held under the finger, the rows it has passed a row
    /// over, closing up behind it.
    private var offset: CGFloat {
        guard let d = cut.railDrag else { return 0 }
        if d.from == row { return d.offset }
        let to = d.to
        if d.from < to && row > d.from && row <= to { return -d.pitch }
        if d.from > to && row >= to && row < d.from { return d.pitch }
        return 0
    }

    private func title(_ v: Cut.Patch?, _ adding: Bool) -> String {
        guard let v else { return side == .right ? "+" : (adding ? "new" : "") }
        // Both columns show the patch's name (Brendan, 2026-11-29: "The row in INST currently displays
        // the name of the patch. The row in BHVR should do the same.").
        return v.shown
    }

    private func fill(_ v: Cut.Patch?, _ lit: Bool, _ adding: Bool) -> Color {
        // An empty row stands off the background (Brendan, 2026-11-28).
        guard v != nil || adding else { return Theme.field }
        return lit ? cut.color(row) : cut.color(row).opacity(0.14)
    }
}

/// A button lit from Cut It's state, or just a press: Crwth's button, pressed while it's on, or a color of its own
/// (a patch's), dim until it's on.
struct Pad: View {
    let title: String
    var on = false
    /// nil: as wide as there's room for.
    var width: CGFloat? = 96
    var color: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: { Tick.down(); action() }) {
            Text(title).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: width, height: 40)
                .frame(maxWidth: width == nil ? .infinity : nil)
                .foregroundStyle(color == nil || on ? Theme.ink : Theme.text)
                .background(face, in: .rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }

    private var face: Color {
        guard let color else { return on ? Theme.buttonOn : Theme.button }
        return on ? color : color.opacity(0.26)
    }
}

/// A pad with a drawing in place of its word: square, as tall as a pad.
struct IconPad<Face: View>: View {
    let label: String
    /// 32 beside a field, as tall as it.
    var size: CGFloat = 40
    /// The button's color for the icon, on the background, outlined: a removal, apart from the saves beside it.
    var inverted = false
    let action: () -> Void
    @ViewBuilder let face: () -> Face

    var body: some View {
        Button(action: { Tick.down(); action() }) {
            face().iconPad(size: size, inverted: inverted)
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }
}

extension View {
    /// An IconPad's face, for a menu's label as well as its button.
    func iconPad(size: CGFloat, inverted: Bool = false) -> some View {
        frame(width: size, height: size)
            .foregroundStyle(inverted ? Theme.button : Theme.ink)
            .background(inverted ? Theme.back : Theme.button, in: .rect(cornerRadius: 6))
            .overlay { if inverted { RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.button, lineWidth: 1.5) } }
            .contentShape(.rect)
    }
}

/// A floppy disk, a save; with a + at its corner, a save as new (Brendan, 2026-11-29). Drawn, since SF Symbols has no
/// disk, at the weight of the symbols beside it.
struct Disk: View {
    var plus = false
    var size: CGFloat = 20
    private var line: CGFloat { size * 0.09 }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Floppy()
                .stroke(style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
                .padding(line / 2)
                .mask {
                    // The + stands clear of the disk, in a gap a line wide.
                    Rectangle().overlay(alignment: .bottomTrailing) {
                        if plus {
                            Circle().frame(width: size * 0.62, height: size * 0.62)
                                .offset(x: size * 0.14, y: size * 0.14).blendMode(.destinationOut)
                        }
                    }
                    .compositingGroup()
                }
            if plus {
                Cross()
                    .stroke(style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .frame(width: size * 0.34, height: size * 0.34)
            }
        }
        .frame(width: size, height: size)
    }

    private struct Floppy: Shape {
        func path(in r: CGRect) -> Path {
            let w = r.width, h = r.height
            func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + w * x, y: r.minY + h * y) }
            var p = Path()
            // The body, its top right corner cut.
            p.move(to: at(0.14, 0))
            p.addLine(to: at(0.76, 0))
            p.addLine(to: at(1, 0.24))
            p.addArc(tangent1End: at(1, 1), tangent2End: at(0, 1), radius: w * 0.14)
            p.addArc(tangent1End: at(0, 1), tangent2End: at(0, 0), radius: w * 0.14)
            p.addArc(tangent1End: at(0, 0), tangent2End: at(1, 0), radius: w * 0.14)
            p.closeSubpath()
            // The shutter, from the top edge.
            p.move(to: at(0.28, 0))
            p.addLine(to: at(0.28, 0.3))
            p.addLine(to: at(0.64, 0.3))
            p.addLine(to: at(0.64, 0))
            // The label, on the bottom edge.
            p.move(to: at(0.22, 1))
            p.addLine(to: at(0.22, 0.58))
            p.addLine(to: at(0.78, 0.58))
            p.addLine(to: at(0.78, 1))
            return p
        }
    }

    private struct Cross: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
            p.move(to: CGPoint(x: r.minX, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
            return p
        }
    }
}

/// A knob, dragged up and down. Its value is what Cut It last said, 0 to 1, unless a finger is on it.
struct Knob: View {
    let label: String
    let value: Double
    var text: String? = nil
    var color: Color = Theme.slider
    var size: CGFloat = 44
    let send: (Double) -> Void

    @State private var held: Double?
    @State private var from = 0.0
    @State private var sent = -1.0

    var body: some View {
        let v = held ?? value
        VStack(spacing: 2) {
            ZStack {
                Circle().trim(from: 0, to: 0.8).rotation(.degrees(126))
                    .stroke(Theme.field, style: .init(lineWidth: 4, lineCap: .round))
                Circle().trim(from: 0, to: 0.8 * max(0.001, min(1, v))).rotation(.degrees(126))
                    .stroke(color, style: .init(lineWidth: 4, lineCap: .round))
                Text(text ?? String(Int((v * 100).rounded()))).font(.system(size: 13, design: .monospaced))
            }
            .frame(width: size, height: size)
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.label).lineLimit(1).minimumScaleFactor(0.7)
        }
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { d in
                if held == nil { from = value; held = value; Tick.down() }
                let now = max(0, min(1, from - d.translation.height / 180))
                held = now
                if abs(now - sent) >= 0.004 { sent = now; send(now) }
            }
            .onEnded { _ in held = nil; sent = -1 })
    }
}

/// A setting as a bar filled to its value, dragged sideways anywhere along it, a step every `per` points, with a tick
/// at each (Brendan, 2026-11-28: bars in place of the songs page's - and +, their ranges and feel to be tuned). Its
/// value is what Cut It last said, unless a finger is on it. `range` holds what it sends; `fill`, when given, is the
/// stretch the bar shows, for a range too wide to drag across.
struct Bar: View {
    let label: String
    let value: Int
    let range: ClosedRange<Int>
    var fill: ClosedRange<Int>? = nil
    var per: CGFloat = 6
    var text: ((Int) -> String)? = nil
    /// A drag starting and ending, which the songs page's bars send so the drag is one edit to undo.
    var began: (() -> Void)? = nil
    var ended: (() -> Void)? = nil
    var height: CGFloat = 40
    /// Outlined while a finger is on it: the drum tabs', whose pads then show every pad's value of it.
    var ring = false
    /// In a scroll view (the drums tab's): taken only by a drag that starts sideways, so one up or down scrolls.
    var inScroll = false
    /// The new value, and the one before it.
    let send: (Int, Int) -> Void

    @State private var held: Int?
    @State private var from = 0
    /// How far the finger had gone when the bar took it, which a sideways pan's start leaves behind.
    @State private var lead: CGFloat = 0

    var body: some View {
        if inScroll {
            face.gesture(SidewaysPan(moved: moved, ended: end))
        } else {
            face.gesture(DragGesture(minimumDistance: 0).onChanged { moved($0.translation.width) }.onEnded { _ in end() })
        }
    }

    private var face: some View {
        let v = held ?? value
        return ZStack(alignment: .leading) {
            Theme.field
            GeometryReader { g in
                Theme.slider.opacity(0.42).frame(width: g.size.width * (fill ?? range).fraction(Double(v)))
            }
            HStack {
                Text(label).font(.system(size: 13))
                Spacer(minLength: 4)
                Text(text?(v) ?? String(v)).font(.system(size: 15, design: .monospaced))
            }
            .foregroundStyle(Theme.text).padding(.horizontal, 10)
        }
        .frame(height: height)
        .clipShape(.rect(cornerRadius: 6))
        .overlay { if ring && held != nil { RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.text, lineWidth: 2) } }
        .contentShape(.rect)
    }

    /// The finger's way across since it landed.
    private func moved(_ x: CGFloat) {
        if held == nil { from = value; held = value; lead = x; Tick.down(); began?() }
        let now = range.clamp(from + Int(((x - lead) / per).rounded()))
        if let was = held, now != was { held = now; Tick.cell(); send(now, was) }
    }

    private func end() {
        if held != nil { ended?() }
        held = nil
    }
}

/// A drag that only starts sideways, leaving one up or down to the scroll view it's in (Bar's inScroll): SwiftUI's own
/// drag, on a view in a scroll view, takes every drag that starts on it, so the drums tab's bars kept it from scrolling.
struct SidewaysPan: UIGestureRecognizerRepresentable {
    /// The finger's way across since it landed, as it moves.
    let moved: (CGFloat) -> Void
    let ended: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        switch pan.state {
        case .began, .changed: moved(pan.translation(in: pan.view).x)
        case .ended, .cancelled, .failed: ended()
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: pan.view)
            return abs(v.x) > abs(v.y)
        }
    }
}

/// A short list of choices, on a menu.
struct Choice: View {
    let label: String
    let value: String
    let options: [String]
    var width: CGFloat = 110
    let pick: (Int, String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.label)
            Menu {
                ForEach(Array(options.enumerated()), id: \.offset) { i, o in
                    Button(o) { pick(i, o) }
                }
            } label: {
                HStack {
                    Text(value).font(.system(size: 15)).lineLimit(1)
                    Spacer(minLength: 2)
                    Image(systemName: "chevron.down").font(.system(size: 10))
                }
                .padding(.horizontal, 8)
                .frame(width: width, height: 32)
                .foregroundStyle(Theme.text)
                .background(Theme.field, in: .rect(cornerRadius: 5))
            }
        }
    }
}
