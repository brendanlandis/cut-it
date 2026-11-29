import SwiftUI

/// What the Launchpad does on a tab's page (Brendan, 2026-11-29): its grid, lit as the page lights it, and what each
/// part does beside it. The i in a tab's header shows it in place of the tab. The pages are the map's: drums, harmony,
/// melody, keys and sound, which the instrument and patch tabs both show.
struct LaunchpadMap: View {
    let page: String
    /// The patch's color, which the sound page's columns light in.
    let tint: Color

    private struct Part: Identifiable {
        let color: Color, name: String, does: String
        var id: String { name }
    }

    var body: some View {
        GeometryReader { g in
            // Eight pads, three edge rows at 0.42 of one, the gaps and the case's padding.
            let cell = min(26, (g.size.height - 42) / 9.26)
            HStack(alignment: .center, spacing: 20) {
                device(cell)
                legend.frame(maxWidth: 380, alignment: .leading)
                Spacer(minLength: 0)
            }
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: the device

    private func device(_ c: CGFloat) -> some View {
        let e = (c * 0.42).rounded()
        return VStack(spacing: 3) {
            HStack(spacing: 3) {
                edge(e, e)
                ForEach(1...8, id: \.self) { _ in edge(c, e) }
                edge(e, e).hidden()
            }
            ForEach((1...8).reversed(), id: \.self) { r in
                HStack(spacing: 3) {
                    edge(e, c)
                    ForEach(1...8, id: \.self) { col in
                        RoundedRectangle(cornerRadius: 3).fill(pad(r, col) ?? Theme.field).frame(width: c, height: c)
                    }
                    edge(e, c)
                }
            }
            ForEach([true, false], id: \.self) { upper in
                HStack(spacing: 3) {
                    edge(e, e).hidden()
                    ForEach(1...8, id: \.self) { i in edge(c, e, upper ? under(i) : nil) }
                    edge(e, e).hidden()
                }
            }
        }
        .padding(6)
        .background(hex(0x0C0C10), in: .rect(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(hex(0x2A2A36), lineWidth: 1) }
    }

    private func edge(_ w: CGFloat, _ h: CGFloat, _ color: Color? = nil) -> some View {
        RoundedRectangle(cornerRadius: 2).fill(color ?? hex(0x2A2A36)).frame(width: w, height: h)
    }

    // MARK: each page

    private static let stepsOn: Set<Int> = [1, 3, 5, 9, 11, 13, 17, 19, 21, 25, 27, 29]
    private static let chords = [Theme.patch(1), Theme.patch(5), Theme.patch(3), Theme.patch(8)]
    /// The rhythm's illustration: the step each chord starts on, from the top of the rows below.
    private static let starts = [1: 0, 9: 1, 13: 2, 17: 0, 25: 3, 29: 1, 33: 0, 41: 1, 45: 2, 49: 3]
    private static let melodySteps: Set<Int> = [1, 3, 4, 7, 9, 12, 14, 17, 20, 21, 25, 28]
    private static let heights = [5, 3, 6, 2, 4, 6, 1, 3]
    private static let yellow = hex(0xFFF200), blue = hex(0x4DA6FF), white = Color.white

    /// A pad's light, r 1 at the bottom and c 1 at the left, as the Launchpad counts; nil, unlit.
    private func pad(_ r: Int, _ c: Int) -> Color? {
        switch page {
        case "drums":
            if r >= 5 { return Self.stepsOn.contains((8 - r) * 8 + c) ? Theme.text : Theme.text.opacity(0.22) }
            if c <= 4 { return r == 1 && c == 1 ? Theme.selection : Theme.selection.opacity(0.45) }
            if r == 4 { return Theme.button }
            if r == 3 { return c == 5 ? Theme.red : (c == 8 ? Theme.green : nil) }
            return velocity(r == 2 ? c - 4 : c)
        case "harmony":
            if r == 8 { return c <= 4 ? Self.chords[c - 1] : nil }
            if let i = Self.starts[(7 - r) * 8 + c] { return Self.chords[i] }
            return Theme.dim.opacity(0.1)
        case "melody":
            if r >= 5 { return Self.melodySteps.contains((8 - r) * 8 + c) ? Theme.text : Theme.text.opacity(0.22) }
            return ((r - 1) * 8 + c - 1) % 7 == 0 ? Self.yellow : Self.yellow.opacity(0.3)
        case "sound":
            if r >= 3 { return r - 2 <= Self.heights[c - 1] ? tint : tint.opacity(0.15) }
            if r == 2 { return c <= 3 ? (c == 1 ? Self.white : Self.white.opacity(0.45)) : nil }
            return Self.blue
        default:
            return nil
        }
    }

    /// The upper of the two rows under the pads: the harmony and melody pages' commands.
    private func under(_ i: Int) -> Color? {
        switch page {
        case "harmony": return i <= 5 ? Theme.button : nil
        case "melody": return i <= 3 ? Theme.button : nil
        default: return nil
        }
    }

    private func velocity(_ level: Int) -> Color { Theme.amber.opacity(0.25 + Double(level) * 0.094) }

    private var parts: [Part] {
        switch page {
        case "drums":
            return [
                Part(color: Theme.text, name: "steps 1–32", does: "tap: on at the velocity, or off"),
                Part(color: Theme.selection, name: "pads 1–16", does: "play it and pick its track"),
                Part(color: Theme.button, name: "repeat 1–4", does: "hold: replay the last 1–4 steps"),
                Part(color: Theme.red, name: "500 BPM", does: "hold: the last step at 500 BPM"),
                Part(color: Theme.green, name: "saved tempo", does: "the section’s tempo, from step 1"),
                Part(color: velocity(6), name: "velocity 1–8", does: "what a new step gets"),
            ]
        case "harmony":
            return [
                Part(color: Self.chords[0], name: "top row", does: "the chords; hold one to hear it, play the nanoKEY to write it"),
                Part(color: Theme.dim, name: "rows below", does: "the rhythm; hold a chord, tap a step to move it there"),
                Part(color: Theme.button, name: "under the pads",
                     does: "on, roll chords, roll rhythm, bass only, modal or functional"),
            ]
        case "melody":
            return [
                Part(color: Theme.text, name: "top four rows", does: "32 steps; tap on or off"),
                Part(color: Self.yellow, name: "bottom four",
                     does: "the mode’s notes, low to high, the tonic bright; hold a step and press one to set its pitch"),
                Part(color: Theme.button, name: "under the pads", does: "on, roll, clear pins"),
            ]
        case "sound":
            return [
                Part(color: tint, name: "columns", does: "the first eight parameters; tap a height to set one"),
                Part(color: Self.white, name: "second row", does: "the patch presets it can take; tap to choose"),
                Part(color: Self.blue, name: "bottom row", does: "eight notes, C to C; hold to hear it"),
            ]
        default:
            return [Part(color: Theme.field, name: "the grid", does: "nothing; the nanoKEY plays it")]
        }
    }

    // MARK: what each part does

    /// SF's cap height at 14: each swatch centers on it, beside its name.
    private static let cap = UIFont.systemFont(ofSize: 14).capHeight

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(page == "drums" ? "drum" : page) page").font(.system(size: 12)).foregroundStyle(Theme.label)
            ForEach(parts) { p in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    RoundedRectangle(cornerRadius: 3).fill(p.color).frame(width: 12, height: 12)
                        .alignmentGuide(.firstTextBaseline) { _ in 6 + Self.cap / 2 }
                    Text(p.name).foregroundStyle(Theme.text).fixedSize()
                    Text(p.does).foregroundStyle(Theme.dim.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 14))
            }
        }
    }
}

/// The i beside a tab's name: the Launchpad's page for the tab, in place of it, and back.
struct InfoButton: View {
    @Binding var on: Bool

    var body: some View {
        Button { Tick.down(); on.toggle() } label: {
            Image(systemName: on ? "info.circle.fill" : "info.circle")
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(Theme.text)
                .frame(width: 32, height: 32).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel("Launchpad")
    }
}

private func hex(_ v: UInt32) -> Color {
    Color(.sRGB, red: Double(v >> 16 & 0xFF) / 255, green: Double(v >> 8 & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
}
