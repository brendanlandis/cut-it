import SwiftUI

/// What the Launchpad does on a tab's page (Brendan, 2026-11-29): its grid, lit as the page lights it, and what each
/// part does beside it. The i in a tab's header shows it in place of the tab. The pages are the map's: drums, harmony,
/// melody, keys and sound, which the instrument and patch tabs both show.
struct LaunchpadMap: View {
    let page: String
    /// The patch's color, 1 to 8, which its pages light in, as the Launchpad does.
    let hue: Int

    private struct Part: Identifiable {
        /// Its light, or the lights it runs through, low to high.
        let colors: [Color], name: String, does: String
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
                        RoundedRectangle(cornerRadius: 3).fill(pad(r, col) ?? Self.unlit).frame(width: c, height: c)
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

    /// The Launchpad's own palette entries g_grid paints with, as its RGB would be: dark, dim and the playhead's green.
    private static let palette: [Int: (Int, Int, Int)] = [0: (0, 0, 0), 1: (30, 30, 30), 21: (0, 127, 0)]
    /// A pad g_grid leaves dark.
    private static let unlit = hex(0x18181E)

    /// A light as the eye takes it from the pad, not as its numbers read on a screen: an LED's output is linear in
    /// its value, so its hue is gamma-encoded, less than a screen's 2.2 as an LED's colors are purer than a screen's,
    /// and its brightness falls with its level, so a quarter reads dim.
    private static func led(_ c: Int) -> Color {
        let (r, g, b) = c >= 128 ? Led.rgb[c - 128] : (palette[c] ?? (0, 0, 0))
        let m = max(r, g, b)
        guard m > 0 else { return unlit }
        let k = pow(Double(m) / 127, 0.75)
        func part(_ v: Int) -> Double { pow(Double(v) / Double(m), 1 / 1.5) * k }
        return Color(.sRGB, red: part(r), green: part(g), blue: part(b))
    }

    private var full: Color { Self.led(Led.patch + 2 * (hue - 1)) }
    private var dim: Color { Self.led(Led.patch + 2 * (hue - 1) + 1) }
    private static let faint = led(Led.dim), blue = led(Led.blue), green = led(Led.playhead), white = led(Led.white)
    private static func level(_ v: Int, selected: Bool = true) -> Color { led((selected ? Led.level : Led.quarter) + v - 1) }

    /// The drum page's steps, each one on at its level; the bar's first steps blue while off; the playhead here.
    private static let levels = [1: 8, 3: 2, 7: 4, 9: 8, 11: 2, 12: 5, 15: 3, 17: 8, 19: 2, 23: 4, 25: 8, 27: 2, 28: 5, 31: 3]
    private static let playhead = 6
    /// The rhythm's illustration: the steps chords start on, from the top of the rows below.
    private static let starts: Set<Int> = [1, 9, 13, 17, 25, 29, 33, 41, 45, 49]
    private static let melodySteps: Set<Int> = [1, 3, 4, 7, 9, 12, 14, 17, 20, 21, 25, 28]
    private static let heights = [5, 3, 6, 2, 4, 6, 1, 3]

    /// A pad's light, r 1 at the bottom and c 1 at the left, as the Launchpad counts; nil, unlit. Each as g_grid.lua
    /// paints it.
    private func pad(_ r: Int, _ c: Int) -> Color? {
        switch page {
        case "drums":
            if r >= 5 {
                let s = (8 - r) * 8 + c
                if s == Self.playhead { return Self.green }
                if let v = Self.levels[s] { return Self.level(v) }
                return (s - 1) % 4 == 0 ? Self.blue : Self.faint
            }
            if c <= 4 { return Self.led(r == 1 && c == 1 ? Led.padOn : Led.pad) }
            if r == 4 { return Self.led(Led.rep) }
            if r == 3 { return c == 5 ? Self.led(Led.rep) : (c == 8 ? Self.led(Led.recall) : nil) }
            let v = r == 2 ? c - 4 : c
            return Self.level(v, selected: v == 6)
        case "harmony":
            if r == 8 { return c <= 4 ? (c == 2 ? full : dim) : nil }
            let s = (7 - r) * 8 + c
            if s == 19 { return Self.green }
            if Self.starts.contains(s) { return full }
            return (s - 1) % 4 == 0 ? Self.blue : Self.faint
        case "melody":
            if r >= 5 {
                let s = (8 - r) * 8 + c
                if s == 7 { return Self.green }
                if s == 9 { return Self.white }
                return Self.melodySteps.contains(s) ? full : Self.faint
            }
            let d = (r - 1) * 8 + c
            if d == 12 { return full }
            return (d - 1) % 7 == 0 ? dim : Self.faint
        case "sound":
            if r >= 3 { return r - 2 <= Self.heights[c - 1] ? full : nil }
            if r == 2 { return c <= 3 ? (c == 1 ? full : dim) : nil }
            return Self.faint
        default:
            return nil
        }
    }

    /// The upper of the two rows under the pads: the harmony and melody pages' commands.
    private func under(_ i: Int) -> Color? {
        switch page {
        case "harmony": return i == 1 ? full : (i == 3 ? Self.blue : (i <= 5 ? dim : nil))
        case "melody": return i == 1 ? full : (i <= 3 ? dim : nil)
        default: return nil
        }
    }

    private var parts: [Part] {
        switch page {
        case "drums":
            return [
                Part(colors: [Self.level(1), Self.level(8)], name: "steps 1–32", does: "tap: on at the velocity, or off"),
                Part(colors: [Self.led(Led.pad)], name: "pads 1–16", does: "play it and pick its track"),
                Part(colors: [Self.led(Led.padOn)], name: "picked pad", does: "the track the steps show"),
                Part(colors: [Self.led(Led.rep)], name: "repeat 1–4", does: "hold: replay the last 1–4 steps"),
                Part(colors: [Self.led(Led.rep)], name: "500 BPM", does: "hold: the last step at 500 BPM"),
                Part(colors: [Self.led(Led.recall)], name: "saved tempo", does: "the section’s tempo, from step 1"),
                Part(colors: (1...8).map { Self.level($0) }, name: "velocity 1–8", does: "what a new step gets"),
            ]
        case "harmony":
            return [
                Part(colors: [full], name: "top row", does: "the chords; hold one to hear it, play the nanoKEY to write it"),
                Part(colors: [full], name: "rows below", does: "the rhythm; hold a chord, tap a step to move it there"),
                Part(colors: [full], name: "under the pads",
                     does: "on, roll chords, roll rhythm, bass only, modal or functional"),
            ]
        case "melody":
            return [
                Part(colors: [full], name: "top four rows", does: "32 steps; tap on or off"),
                Part(colors: [Self.faint], name: "bottom four",
                     does: "the mode’s notes, low to high, the tonics in color; hold a step and press one to set its pitch"),
                Part(colors: [full], name: "under the pads", does: "on, roll, clear pins"),
            ]
        case "sound":
            return [
                Part(colors: [full], name: "columns", does: "the first eight parameters; tap a height to set one"),
                Part(colors: [full], name: "second row", does: "the patch presets it can take; tap to choose"),
                Part(colors: [Self.faint], name: "bottom row", does: "eight notes, C to C; hold to hear it"),
            ]
        default:
            return [Part(colors: [Self.unlit], name: "the grid", does: "nothing; the nanoKEY plays it")]
        }
    }

    // MARK: what each part does

    /// SF's cap height at 14: each swatch centers on it, beside its name.
    private static let cap = UIFont.systemFont(ofSize: 14).capHeight

    private var legend: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(page == "drums" ? "drum" : Cut.shown(page)) page").font(.system(size: 12)).foregroundStyle(Theme.label)
            ForEach(parts) { p in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(LinearGradient(colors: p.colors, startPoint: .leading, endPoint: .trailing))
                        .frame(width: 12, height: 12)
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
