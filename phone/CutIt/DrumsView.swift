import SwiftUI

/// A sequencer (samples) patch's two tabs (Brendan, 2026-11-29): the sampler's tab, its instrument, plays each pad and
/// shapes its sound; the sequencer's tab, its behavior, mutes, solos and loops each pad. Both show the kit's sixteen pads by name,
/// and the selected pad's settings on the right as bars. The rig sends every pad's volume, pitch, last step and
/// randomness, but only the selected pad's effects, so an effect's bar shows on the right alone; of the others it
/// sends which are on. So each pad on the sampler's tab shows its effects that are on at its top, and its volume and
/// pitch where they aren't 0 at its bottom; on the sequencer's tab, while a bar is dragged, its own value of it under
/// its name. The effects are a tab each (Brendan, 2026-11-29), so the column fits without scrolling, but for
/// staccato's length slider, which pushes it past the bottom: then it scrolls (Brendan, 2026-12-04). A bar takes a
/// drag in any direction from anywhere on it.
struct SamplerView: View {
    enum Fx: String, CaseIterable { case distortion, delay, reverb }
    @Environment(Cut.self) private var cut
    @State private var fx = Fx.distortion

    var body: some View {
        let t = cut.drumTrack
        HStack(spacing: 8) {
            // A pad touched plays and is selected, as the Launchpad's do; let go, it ends a drag.
            PadGrid(kit: true, release: { cut.press("drums", "pad", $0, 0) }) { cut.press("drums", "pad", $0, 127) }
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    // How the pad's sample plays (Brendan, 2026-12-04): trigger, drag or staccato.
                    let mode = Int(cut.drum(DrumsAt.mode))
                    segments(Lists.padModes.names, Lists.padModes.index(mode)) {
                        cut.press("drums", "mode", t, Lists.padModes.value($0))
                    }
                    .padding(.bottom, 4)
                    // Staccato's share of its step, while it is chosen (Brendan, 2026-12-04).
                    if mode == Lists.padModes.value(2) {
                        bar("length", Int(cut.drum(DrumsAt.staccato)), Lists.staccato, per: 2, text: { "\($0)%" }) {
                            cut.control("drums", "staccato-\(t)", Lists.staccato.fraction(Double($0)))
                        }
                        .padding(.bottom, 4)
                    }
                    bar("volume", Int(cut.drum(DrumsAt.vol, track: t).rounded()), Lists.vol, per: 6,
                        text: { String(format: "%+d dB", $0) }) { cut.control("drums", "vol-\(t)", Lists.vol.fraction(Double($0))) }
                    bar("pitch", Int(cut.drum(DrumsAt.pitch, track: t).rounded()), Lists.pitch, per: 8,
                        text: { String(format: "%+d", $0) }) { cut.control("drums", "pitch-\(t)", Lists.pitch.fraction(Double($0))) }
                    // Apart from the volume and pitch, which aren't an effect's (Brendan, 2026-11-29).
                    Tabs(tab: $fx).padding(.top, 8).padding(.bottom, 2)
                    switch fx {
                    case .distortion:
                        segments(Lists.chars.names, Lists.chars.index(Int(cut.drum(DrumsAt.fxChar)))) {
                            cut.press("drums", "char", t, Lists.chars.value($0))
                        }
                        effect("drive", cut.drum(DrumsAt.fxDrive)) { cut.control("drums", "drive-\(t)", $0) }
                        effect("tone", cut.drum(DrumsAt.fxTone)) { cut.control("drums", "tone-\(t)", $0) }
                        effect("mix", cut.drum(DrumsAt.fxDist)) { cut.control("drums", "dist-\(t)", $0) }
                    case .delay:
                        // The note values in two rows, the Lua's first half and its second: 1/2 to 1/32, then
                        // five of each, 5/2 to 5/32 (Brendan, 2026-12-04).
                        let per = (Lists.noteNames.names.count + 1) / 2
                        ForEach(0..<2, id: \.self) { row in
                            segments(Array(Lists.noteNames.names.dropFirst(row * per).prefix(per)),
                                     Lists.noteNames.index(Int(cut.drum(DrumsAt.fxNote))) - row * per) {
                                cut.press("drums", "delay-note", t, Lists.noteNames.value($0 + row * per))
                            }
                        }
                        segments(Lists.feelNames.names, Lists.feelNames.index(Int(cut.drum(DrumsAt.fxFeel)))) {
                            cut.press("drums", "delay-feel", t, Lists.feelNames.value($0))
                        }
                        effect("feedback", cut.drum(DrumsAt.fxFeedback)) { cut.control("drums", "feedback-\(t)", $0) }
                        effect("level", cut.drum(DrumsAt.fxDelay)) { cut.control("drums", "delay-\(t)", $0) }
                    case .reverb:
                        // The engines' names without their "verb", as narrow as the segments are.
                        segments(Lists.verbTypes.names.map { $0.replacingOccurrences(of: "verb", with: "") },
                                 Lists.verbTypes.index(Int(cut.drum(DrumsAt.verbType)))) {
                            cut.press("drums", "verb-type", Lists.verbTypes.value($0))
                        }
                        effect("send", cut.drum(DrumsAt.fxSend)) { cut.control("drums", "send-\(t)", $0) }
                        // The sampler's reverb, every pad's.
                        effect("size", cut.drum(DrumsAt.verbSize)) { cut.control("drums", "verb-size", $0) }
                        effect("damping", cut.drum(DrumsAt.verbDamping)) { cut.control("drums", "verb-damping", $0) }
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(width: 250)
        }
    }

    private func bar(_ label: String, _ v: Int, _ range: ClosedRange<Int>, per: CGFloat,
                     text: ((Int) -> String)? = nil, _ send: @escaping (Int) -> Void) -> some View {
        Bar(label: label, value: v, range: range, per: per, text: text, height: 30, ring: true) { now, _ in send(now) }
    }

    /// One of the selected pad's effects, or the sampler's reverb, 0 to 100, sent as 0 to 1.
    private func effect(_ label: String, _ v: Double, _ send: @escaping (Double) -> Void) -> some View {
        bar(label, Int(v.rounded()), 0...100, per: 2) { send(Double($0) / 100) }
    }

    private func segments(_ names: [String], _ on: Int, _ pick: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 2) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, n in
                Button { Tick.down(); pick(i) } label: {
                    Text(n).font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 26)
                        .foregroundStyle(i == on ? Theme.ink : Theme.text)
                        .background(i == on ? Theme.selection : Theme.field, in: .rect(cornerRadius: 4))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// The sequencer's tab: a pad touched is selected; each pad's mute and solo under it; and the selected pad's last step
/// or randomness, one bar at a time, its random pitch, and sync and snap for every pad.
struct SequencerView: View {
    enum Shown: String, CaseIterable { case last, random }
    @Environment(Cut.self) private var cut
    @State private var shown = Shown.last
    @State private var held = false

    var body: some View {
        let t = cut.drumTrack
        HStack(spacing: 8) {
            PadGrid(under: held ? (shown == .last ? .last : .random) : nil, flags: true) {
                if $0 != cut.drumTrack { cut.press("drums", "select", $0) }
            }
            VStack(alignment: .leading, spacing: 6) {
                PadHeading()
                Tabs(tab: $shown)
                switch shown {
                case .last:
                    Bar(label: "last", value: Int(cut.drum(DrumsAt.lasts, track: t)), range: Lists.trackLast, per: 7,
                        began: { held = true }, ended: { held = false }, height: 30, ring: true) { now, _ in
                        cut.send("drums", "set-track-last", t, Lists.trackLast.clamp(now))
                    }
                case .random:
                    // In fives, as the rig rounds it.
                    Bar(label: "random", value: Int((cut.drum(DrumsAt.randomness, track: t) / 5).rounded()), range: 0...20,
                        per: 10, text: { String($0 * 5) }, began: { held = true }, ended: { held = false }, height: 30,
                        ring: true) { now, _ in
                        cut.control("drums", "randomness-\(t)", Double(now * 5) / 100)
                    }
                }
                // Asking for the opposite of what it shows.
                Pad(title: "rnd pitch", on: rolled, width: nil) { cut.press("drums", "rnd-pitch", t, rolled ? 0 : 1) }
                Spacer(minLength: 0)
                // Lit while waiting for the loop's step 1.
                HStack(spacing: 6) {
                    Pad(title: "sync", on: pending == 1, width: nil) { cut.press("drums", "sync") }
                    Pad(title: "snap", on: pending == 2, width: nil) { cut.press("drums", "snap") }
                }
            }
            .frame(width: 250)
        }
    }

    private var rolled: Bool { cut.drum(DrumsAt.rolled, track: cut.drumTrack) == 1 }
    private var pending: Int { Int(cut.drum(DrumsAt.pending)) }
}

/// What a pad shows of itself: its volume and pitch at its bottom on the sampler's tab, and on the sequencer's tab, under
/// its name, its last step or randomness while that bar is dragged.
enum PadValue {
    case volume, pitch, last, random

    @MainActor func text(_ cut: Cut, _ t: Int) -> String {
        switch self {
        case .volume: return String(format: "%+d dB", Int(cut.drum(DrumsAt.vol, track: t).rounded()))
        case .pitch: return String(format: "%+d", Int(cut.drum(DrumsAt.pitch, track: t).rounded()))
        case .last: return String(Int(cut.drum(DrumsAt.lasts, track: t)))
        case .random: return String(Int(cut.drum(DrumsAt.randomness, track: t).rounded()))
        }
    }
}

/// The selected pad's name and number, over the bars.
struct PadHeading: View {
    @Environment(Cut.self) private var cut

    var body: some View {
        let t = cut.drumTrack
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if !cut.padName(t).isEmpty {
                Text(cut.padName(t)).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.text)
            }
            Text(String(format: "%02d", t)).font(.system(size: 12, design: .monospaced)).foregroundStyle(Theme.dim)
        }
        .lineLimit(1)
        .frame(height: 20)
    }
}

/// The kit's sixteen pads, counted from the bottom left as the Launchpad's are, the selected one lit; on the sampler's
/// tab, at each one's top, which of its effects are on, and at its bottom its volume and pitch; on the sequencer
/// tab, under each name, while a bar is dragged, its value of it, and its mute and solo. A pad held and dragged onto
/// another swaps with it (Cut's movePad).
struct PadGrid: View {
    var under: PadValue? = nil
    var kit = false
    var flags = false
    /// A pad let go, where that means something: the sampler's tab's, which ends a drag.
    var release: ((Int) -> Void)? = nil
    let touch: (Int) -> Void
    @Environment(Cut.self) private var cut
    /// The pads' pitch, left to left and top to top, measured: they share the grid's size.
    @State private var pitch = CGSize(width: 80, height: 60)

    var body: some View {
        VStack(spacing: 3) {
            ForEach([12, 8, 4, 0], id: \.self) { base in
                HStack(spacing: 3) {
                    ForEach(1...4, id: \.self) { c in
                        PadCell(track: base + c, under: under, kit: kit, flags: flags, pitch: pitch, release: release, touch: touch)
                    }
                }
                // The row of the pad held over the others, so it isn't drawn under the rows below it.
                .zIndex(cut.padDrag.map { ($0.from - 1) / 4 == base / 4 } == true ? 1 : 0)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: {
            pitch = CGSize(width: ($0.width + 3) / 4, height: ($0.height + 3) / 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// One pad: it answers as the finger lands, so a pad played sounds at once.
private struct PadCell: View {
    let track: Int
    let under: PadValue?
    let kit: Bool
    let flags: Bool
    let pitch: CGSize
    let release: ((Int) -> Void)?
    let touch: (Int) -> Void
    @Environment(Cut.self) private var cut
    @State private var down = false
    /// How far the finger has gone since the hold took, while it's held here.
    @GestureState private var held: CGSize?

    var body: some View {
        let sel = cut.drumTrack == track
        VStack(spacing: 2) {
            VStack(spacing: 1) {
                Text(cut.padName(track)).font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.7)
                if let under {
                    Text(under.text(cut, track)).font(.system(size: 11, design: .monospaced)).lineLimit(1)
                        .foregroundStyle(sel ? Theme.ink.opacity(0.7) : Theme.dim)
                }
            }
            .padding(.horizontal, 3)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(sel ? Theme.ink : Theme.text)
            .background(sel ? Theme.selection : cut.color(cut.pageRow).opacity(down ? 0.5 : 0.3), in: .rect(cornerRadius: 4))
            .overlay(alignment: .top) { if kit { lit(sel) } }
            .overlay(alignment: .bottom) { if kit { levels(sel) } }
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !down { down = true; Tick.down(); touch(track) }
                }
                .onEnded { _ in down = false; release?(track) })
            .simultaneousGesture(move)
            if flags {
                HStack(spacing: 2) {
                    flag("M", cut.drum(DrumsAt.mute, track: track) == 1) { cut.press("drums", "mute", track, $0 ? 0 : 1) }
                    flag("S", cut.drum(DrumsAt.solo, track: track) == 1) { cut.press("drums", "solo", track, $0 ? 0 : 1) }
                }
            }
        }
        .scaleEffect(lifted ? 1.06 : 1)
        .shadow(color: .black.opacity(lifted ? 0.5 : 0), radius: 6, y: 3)
        .offset(offset)
        .zIndex(lifted ? 1 : 0)
        .animation(lifted ? nil : .easeOut(duration: 0.15), value: offset)
        .onChange(of: held) { was, now in
            if let now {
                if was == nil { Tick.down() }
                let d = Cut.PadDrag(from: track, offset: now, pitch: pitch)
                if was != nil, d.to != cut.padDrag?.to { Tick.cell() }
                cut.padDrag = d
            } else if cut.padDrag?.from == track {
                cut.padDrag = nil
            }
        }
    }

    private var lifted: Bool { cut.padDrag?.from == track }

    /// Held a moment, then dragged onto another pad, kept to the grid.
    private var move: some Gesture {
        LongPressGesture(minimumDuration: 0.35)
            .sequenced(before: DragGesture(minimumDistance: 0))
            .updating($held) { value, state, _ in
                guard case .second(true, let d) = value else { return }
                state = d?.translation ?? .zero
            }
            .onEnded { value in
                guard case .second(true, let d?) = value else { return }
                let to = Cut.PadDrag(from: track, offset: d.translation, pitch: pitch).to
                cut.padDrag = nil
                cut.movePad(from: track, to: to)
            }
    }

    /// Where the pad sits while one is dragged: the one held under the finger, and the one it would swap with in its
    /// place.
    private var offset: CGSize {
        guard let d = cut.padDrag else { return .zero }
        if d.from == track { return d.offset }
        if d.to == track { let g = d.gap(track); return CGSize(width: -g.width, height: -g.height) }
        return .zero
    }

    /// Its distortion, delay and reverb, each shown only while on, in its own place (Brendan, 2026-11-29): the rig
    /// sends, for each, a number with a bit for each track.
    private func lit(_ sel: Bool) -> some View {
        let on = [cut.drum(DrumsAt.distOn), cut.drum(DrumsAt.delayOn), cut.drum(DrumsAt.sendOn)]
            .map { Int($0) >> (track - 1) & 1 == 1 }
        return HStack(spacing: 7) {
            ForEach(Array(["dst", "dly", "rev"].enumerated()), id: \.offset) { i, w in
                Text(w).opacity(on[i] ? 1 : 0)
            }
        }
        .font(.system(size: 10, design: .monospaced))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(sel ? Theme.ink : Theme.text)
        .padding(.top, 5)
        .padding(.horizontal, 3)
        .allowsHitTesting(false)
    }

    /// Its volume at the left and its pitch at the right, each only when it isn't 0 (Brendan, 2026-11-29).
    private func levels(_ sel: Bool) -> some View {
        let vol = Int(cut.drum(DrumsAt.vol, track: track).rounded())
        let pitch = Int(cut.drum(DrumsAt.pitch, track: track).rounded())
        return HStack(spacing: 0) {
            if vol != 0 { Text(PadValue.volume.text(cut, track)) }
            Spacer(minLength: 4)
            if pitch != 0 { Text(PadValue.pitch.text(cut, track)) }
        }
        .font(.system(size: 10, design: .monospaced))
        .lineLimit(1)
        .foregroundStyle(sel ? Theme.ink : Theme.text)
        .padding(.horizontal, 6)
        .padding(.bottom, 5)
        .allowsHitTesting(false)
    }

    /// Asking for the opposite of what it shows.
    private func flag(_ t: String, _ on: Bool, _ a: @escaping (Bool) -> Void) -> some View {
        Button { Tick.down(); a(on) } label: {
            Text(t).font(.system(size: 12)).frame(maxWidth: .infinity, minHeight: 22)
                .foregroundStyle(on ? Theme.ink : Theme.text)
                .background(on ? Theme.amber : Theme.field, in: .rect(cornerRadius: 3))
        }
        .buttonStyle(.plain)
    }
}
