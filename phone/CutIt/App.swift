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

enum Theme {
    static let red = Color(red: 1, green: 0.12, blue: 0.25)
    static let teal = Color(red: 0.2, green: 0.78, blue: 0.75)
    static let amber = Color(red: 1, green: 0.66, blue: 0.12)
    static let blue = Color(red: 0.16, green: 0.35, blue: 1)
    static let green = Color(red: 0.18, green: 0.82, blue: 0.42)
    static let line = Color.white.opacity(0.09)
    static let barLine = Color.white.opacity(0.32)
    static let dim = Color.white.opacity(0.55)
    static let field = Color.white.opacity(0.08)

    /// A voice's color, by its row, the Launchpad's.
    static let voices: [Color] = [
        Color(red: 1, green: 0.16, blue: 0.57), Color(red: 0, green: 0.76, blue: 1),
        Color(red: 1, green: 0.44, blue: 0), Color(red: 0, green: 1, blue: 0.25),
        Color(red: 0.5, green: 0.16, blue: 1), Color(red: 1, green: 0.87, blue: 0),
        Color(red: 1, green: 0.19, blue: 0.06), Color(red: 0.75, green: 0.75, blue: 0.75),
    ]
    static func voice(_ row: Int) -> Color { (1...8).contains(row) ? voices[row - 1] : .white }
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
                        .background(Theme.red, in: .rect(cornerRadius: 4))
                }
                Group {
                    if cut.testMode { LineCheckView() } else { page }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            // The page outlined, apart from the columns either side (Brendan, 2026-11-28, from three drafts).
            .padding(6)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
            Rail(side: .right)
        }
        .padding(.vertical, 4)
        .background(Color.black)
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
        switch cut.pageName {
        case "drums": DrumsView()
        case "harmony": HarmonyView()
        case "melody": MelodyView()
        case "keys": KeysView()
        case "sound":
            if cut.pageVoice == nil { AddVoiceView() } else { SoundView() }
        case "songs": SongsView()
        case "diag": DiagView()
        default: PerformView()
        }
    }
}

/// A column: eight buttons, in each voice's color; dark for a row with none, but for the row being given one, whose
/// right button is lit as a voice's setup is. Over each, what its buttons are for; under the left one, songs.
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

    /// What the column's buttons are for: a voice's behavior on the left, its instrument on the right
    /// (Brendan, 2026-11-24: "the left and right columns are easy to forget about the functionality of. Can they
    /// have small labels on top?"; short, white and larger, 2026-11-28).
    private var head: some View {
        Text(side == .left ? "BHVR" : "INST")
            .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
            .frame(width: 58, height: 20)
    }

    /// The songs page, opened and closed, and lit white while it's open (Brendan, 2026-11-24; the Organelle's aux
    /// did the same until 2026-11-28). Under the right column the same room, so each row stays across from its own.
    @ViewBuilder private var foot: some View {
        if side == .left {
            let open = cut.pageKind == "songs"
            Button {
                Tick.down()
                cut.press("voices", "aux")
            } label: {
                Text("songs").font(.system(size: 12, weight: open ? .semibold : .regular))
                    .frame(width: 58, height: 34)
                    .foregroundStyle(open ? Color.black : Color.white)
                    .background(open ? Color.white : Color.white.opacity(0.16), in: .rect(cornerRadius: 5))
            }
            .buttonStyle(.plain)
        } else {
            Color.clear.frame(width: 58, height: 34)
        }
    }

    private var rows: some View {
        ForEach(1...8, id: \.self) { row in
            let v = cut.voices[row - 1]
            let lit = cut.pageRow == row && cut.pageKind == (side == .left ? "voice" : "setup")
            let adding = v == nil && cut.pageRow == row && cut.pageKind == "setup"
            Button {
                Tick.down()
                cut.press("voices", side == .left ? "left" : "right", row)
            } label: {
                // An empty row's + larger and brighter (Brendan, 2026-11-28).
                Text(title(v, adding))
                    .font(.system(size: v == nil && side == .right ? 22 : 12, weight: lit ? .semibold : .regular))
                    .lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                    .frame(width: 58).frame(maxHeight: .infinity)
                    .foregroundStyle(lit ? Color.black : (v == nil ? Color.white.opacity(adding ? 0.9 : 0.75) : Color.white))
                    .background(fill(v, row, lit, adding), in: .rect(cornerRadius: 5))
            }
            .buttonStyle(.plain)
        }
    }

    private func title(_ v: Cut.Voice?, _ adding: Bool) -> String {
        guard let v else { return side == .right ? "+" : (adding ? "new" : "") }
        return side == .left ? v.shown : v.instrument
    }

    private func fill(_ v: Cut.Voice?, _ row: Int, _ lit: Bool, _ adding: Bool) -> Color {
        // An empty row stands off the black (Brendan, 2026-11-28: more than 0.05 did).
        guard v != nil || adding else { return Color.white.opacity(0.14) }
        return lit ? Theme.voice(row) : Theme.voice(row).opacity(0.24)
    }
}

/// A button lit from Cut It's state, or just a press.
struct Pad: View {
    let title: String
    var on = false
    var width: CGFloat = 96
    var color: Color = Theme.red
    let action: () -> Void

    var body: some View {
        Button(action: { Tick.down(); action() }) {
            Text(title).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
                .frame(width: width, height: 40)
                .foregroundStyle(on ? Color.black : Color.white)
                .background(on ? color : color.opacity(0.26), in: .rect(cornerRadius: 6))
        }
        .buttonStyle(.plain)
    }
}

/// A knob, dragged up and down. Its value is what Cut It last said, 0 to 1, unless a finger is on it.
struct Knob: View {
    let label: String
    let value: Double
    var text: String? = nil
    var color: Color = Theme.teal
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
                    .stroke(Color.white.opacity(0.14), style: .init(lineWidth: 4, lineCap: .round))
                Circle().trim(from: 0, to: 0.8 * max(0.001, min(1, v))).rotation(.degrees(126))
                    .stroke(color, style: .init(lineWidth: 4, lineCap: .round))
                Text(text ?? String(Int((v * 100).rounded()))).font(.system(size: 13, design: .monospaced))
            }
            .frame(width: size, height: size)
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1).minimumScaleFactor(0.7)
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
    /// The new value, and the one before it.
    let send: (Int, Int) -> Void

    @State private var held: Int?
    @State private var from = 0

    var body: some View {
        let v = held ?? value
        ZStack(alignment: .leading) {
            Theme.field
            GeometryReader { g in
                Theme.teal.opacity(0.38).frame(width: g.size.width * (fill ?? range).fraction(Double(v)))
            }
            HStack {
                Text(label).font(.system(size: 13))
                Spacer(minLength: 4)
                Text(text?(v) ?? String(v)).font(.system(size: 15, design: .monospaced))
            }
            .foregroundStyle(.white).padding(.horizontal, 10)
        }
        .frame(height: 40)
        .clipShape(.rect(cornerRadius: 6))
        .contentShape(.rect)
        .gesture(DragGesture(minimumDistance: 0)
            .onChanged { d in
                if held == nil { from = value; held = value; Tick.down() }
                let now = range.clamp(from + Int((d.translation.width / per).rounded()))
                if let was = held, now != was { held = now; Tick.cell(); send(now, was) }
            }
            .onEnded { _ in held = nil })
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
            Text(label).font(.system(size: 12)).foregroundStyle(Theme.dim)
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
                .foregroundStyle(.white)
                .background(Theme.field, in: .rect(cornerRadius: 5))
            }
        }
    }
}
