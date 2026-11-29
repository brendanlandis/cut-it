import SwiftUI

/// The drum page's other half: what the Launchpad can't show. The sixteen pads, each what the show radio says,
/// dragged; each pad's mute and solo; and the selected track's random pitch and effects.
struct DrumsView: View {
    enum Show: String, CaseIterable { case volume, pitch, last, random }
    enum Effect: String, CaseIterable { case distortion, delay, reverb }
    @State private var show = Show.volume
    @State private var effect = Effect.distortion
    @Environment(Cut.self) private var cut

    var body: some View {
        HStack(spacing: 8) {
            VStack(spacing: 6) {
                Tabs(tab: $show)
                // Counted from the bottom left, as the Launchpad's are.
                VStack(spacing: 3) {
                    ForEach([12, 8, 4, 0], id: \.self) { base in
                        HStack(spacing: 3) {
                            ForEach(1...4, id: \.self) { c in TrackPad(track: base + c, show: show) }
                        }
                    }
                }
                .frame(maxHeight: .infinity)
                HStack(spacing: 6) {
                    Pad(title: "sync", width: 70) { cut.press("drums", "sync") }
                    Pad(title: "snap", width: 70) { cut.press("drums", "snap") }
                    Spacer()
                    // The selected track's random pitch, asking for the opposite of what it shows.
                    Pad(title: "rnd pitch", on: rolled, width: 96) {
                        cut.press("drums", "rnd-pitch", cut.drumTrack, rolled ? 0 : 1)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            VStack(spacing: 6) {
                Tabs(tab: $effect)
                effects.frame(maxHeight: .infinity)
            }
            .frame(width: 236)
        }
    }

    @ViewBuilder private var effects: some View {
        let t = cut.drumTrack
        switch effect {
        case .distortion:
            VStack(spacing: 10) {
                segments(Lists.chars.names, Lists.chars.index(Int(cut.drum(DrumsAt.fxChar)))) {
                    cut.press("drums", "char", t, Lists.chars.value($0))
                }
                HStack {
                    knob("drive", cut.drum(DrumsAt.fxDrive)) { cut.control("drums", "drive-\(t)", Double($0) / 100) }
                    knob("tone", cut.drum(DrumsAt.fxTone)) { cut.control("drums", "tone-\(t)", Double($0) / 100) }
                    knob("mix", cut.drum(DrumsAt.fxDist)) { cut.control("drums", "dist-\(t)", Double($0) / 100) }
                }
                Spacer(minLength: 0)
            }
        case .delay:
            VStack(spacing: 10) {
                segments(Lists.noteNames.names, Lists.noteNames.index(Int(cut.drum(DrumsAt.fxNote)))) {
                    cut.press("drums", "delay-note", t, Lists.noteNames.value($0))
                }
                segments(Lists.feelNames.names, Lists.feelNames.index(Int(cut.drum(DrumsAt.fxFeel)))) {
                    cut.press("drums", "delay-feel", t, Lists.feelNames.value($0))
                }
                HStack {
                    knob("feedback", cut.drum(DrumsAt.fxFeedback)) { cut.control("drums", "feedback-\(t)", Double($0) / 100) }
                    knob("level", cut.drum(DrumsAt.fxDelay)) { cut.control("drums", "delay-\(t)", Double($0) / 100) }
                }
                Spacer(minLength: 0)
            }
        case .reverb:
            VStack(spacing: 10) {
                // The engines' names without their "verb", as narrow as the segments are.
                segments(Lists.verbTypes.names.map { $0.replacingOccurrences(of: "verb", with: "") },
                         Lists.verbTypes.index(Int(cut.drum(DrumsAt.verbType)))) {
                    cut.press("drums", "verb-type", Lists.verbTypes.value($0))
                }
                HStack {
                    knob("send", cut.drum(DrumsAt.fxSend)) { cut.control("drums", "send-\(t)", Double($0) / 100) }
                    knob("size", cut.drum(DrumsAt.verbSize)) { cut.control("drums", "kit-size", Double($0) / 100) }
                    knob("damping", cut.drum(DrumsAt.verbDamping)) { cut.control("drums", "kit-damping", Double($0) / 100) }
                }
                Spacer(minLength: 0)
            }
        }
    }

    /// The selected track's random pitch, 1 or 0.
    private var rolled: Bool { cut.drum(DrumsAt.rolled, track: cut.drumTrack) == 1 }

    private func knob(_ label: String, _ v: Double, _ send: @escaping (Int) -> Void) -> some View {
        Knob(label: label, value: v / 100, text: String(Int(v)), color: Theme.voice(cut.pageRow)) { send(Int(($0 * 100).rounded())) }
            .frame(maxWidth: .infinity)
    }

    private func segments(_ names: [String], _ on: Int, _ pick: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 2) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, n in
                Button { pick(i) } label: {
                    Text(n).font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .foregroundStyle(i == on ? Theme.ink : Theme.text)
                        .background(i == on ? Theme.selection : Theme.field, in: .rect(cornerRadius: 4))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// A drum pad: tapped, it's the selected track; dragged, what the show radio says moves; M and S under it.
struct TrackPad: View {
    let track: Int
    let show: DrumsView.Show
    @Environment(Cut.self) private var cut
    @State private var from: Double?

    var body: some View {
        let sel = cut.drumTrack == track
        VStack(spacing: 1) {
            Text(text).font(.system(size: 12, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(sel ? Theme.ink : Theme.text)
                .background(sel ? Theme.selection : Theme.voice(cut.pageRow).opacity(0.3), in: .rect(cornerRadius: 4))
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { d in
                        if from == nil {
                            from = value
                            if !sel { cut.press("drums", "select", track) }
                        }
                        drag(d.translation.height)
                    }
                    .onEnded { _ in from = nil })
            HStack(spacing: 1) {
                flag("M", muteOn) { cut.press("drums", "mute", track, muteOn ? 0 : 1) }
                flag("S", soloOn) { cut.press("drums", "solo", track, soloOn ? 0 : 1) }
            }
        }
    }

    private func flag(_ t: String, _ on: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.system(size: 10)).frame(maxWidth: .infinity, minHeight: 16)
                .foregroundStyle(on ? Theme.ink : Theme.text)
                .background(on ? Theme.amber : Theme.field, in: .rect(cornerRadius: 2))
        }
        .buttonStyle(.plain)
    }

    private var value: Double {
        switch show {
        case .volume: return cut.drum(DrumsAt.vol, track: track)
        case .pitch: return cut.drum(DrumsAt.pitch, track: track)
        case .random: return cut.drum(DrumsAt.randomness, track: track)
        case .last: return cut.drum(DrumsAt.lasts, track: track)
        }
    }
    private var text: String {
        let v = value
        switch show {
        case .volume: return String(format: "%+.0f", v)
        case .pitch: return String(format: "%+.0f", v)
        default: return String(Int(v))
        }
    }
    private var muteOn: Bool { cut.drum(DrumsAt.mute, track: track) == 1 }
    private var soloOn: Bool { cut.drum(DrumsAt.solo, track: track) == 1 }

    private func drag(_ dy: Double) {
        guard let from else { return }
        switch show {
        case .volume:
            cut.control("drums", "vol-\(track)", Lists.vol.fraction((from - dy / 5).rounded()))
        case .pitch:
            cut.control("drums", "pitch-\(track)", Lists.pitch.fraction((from - dy / 8).rounded()))
        case .last:
            cut.send("drums", "set-track-last", track, Lists.trackLast.clamp(Int((from - dy / 6).rounded())))
        case .random:
            cut.control("drums", "randomness-\(track)", max(0, min(100, ((from - dy) / 5).rounded() * 5)) / 100)
        }
    }
}
