import SwiftUI

// MARK: - performance

/// The performance page: what each of the nanoKONTROL's first eight groups moves, for this section. Its
/// knob, its fader and its two buttons, named. Tap a name to take it out of play.
struct PerformView: View {
    @Environment(Cut.self) private var cut

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Text(cut.songName.replacingOccurrences(of: "_", with: " ")).font(.system(size: 15, weight: .medium))
                if cut.sections.indices.contains(cut.sectionPlaying - 1) {
                    Text(cut.sections[cut.sectionPlaying - 1].name).font(.system(size: 15)).foregroundStyle(Theme.dim)
                }
                Spacer()
                Text(String(format: "%g", cut.tempo)).font(.system(size: 15, design: .monospaced))
                Pad(title: armText, on: cut.armed > 0, width: 150, color: Theme.red) { cut.press("perform", "arm") }
                    .frame(height: 32).scaleEffect(y: 0.8)
            }
            .frame(height: 34)
            HStack(spacing: 3) {
                ForEach(1...8, id: \.self) { lane in
                    StripView(lane: lane, strip: cut.strips[lane - 1])
                }
            }
        }
    }

    private var armText: String {
        switch cut.armed {
        case 1: return "move a control"
        case 2: return "move the nano"
        default: return "learn"
        }
    }
}

struct StripView: View {
    let lane: Int
    let strip: Cut.Strip
    @Environment(Cut.self) private var cut

    var body: some View {
        VStack(spacing: 3) {
            name(strip.knob, "knob")
            ZStack {
                Circle().trim(from: 0, to: 0.8).rotation(.degrees(126))
                    .stroke(Theme.field, style: .init(lineWidth: 4, lineCap: .round))
                if strip.knob.inPlay {
                    Circle().trim(from: 0, to: 0.8 * max(0.001, strip.knob.value)).rotation(.degrees(126))
                        .stroke(Theme.blue.opacity(strip.knob.waiting ? 0.45 : 1), style: .init(lineWidth: 4, lineCap: .round))
                }
            }
            .frame(width: 34, height: 34)
            name(strip.fader, "slider")
            GeometryReader { geo in
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 4).fill(Theme.field)
                    if strip.fader.inPlay {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(LinearGradient(colors: [Theme.green, Theme.green, Theme.patch(6), Theme.amber, Theme.red],
                                                 startPoint: .bottom, endPoint: .top))
                            .frame(height: geo.size.height)
                            .mask(alignment: .bottom) {
                                Rectangle().frame(height: geo.size.height * strip.fader.value)
                            }
                            .opacity(strip.fader.waiting ? 0.45 : 1)
                    }
                }
            }
            button(strip.top, "btn-a")
            button(strip.bottom, "btn-b")
        }
        .padding(3)
        .background(Theme.alt, in: .rect(cornerRadius: 6))
    }

    private func name(_ h: Cut.Held, _ what: String) -> some View {
        Button { if h.inPlay { cut.press("perform", "remove", "\(what)-\(lane)") } } label: {
            VStack(spacing: 0) {
                Text(patchName(h)).font(.system(size: 10)).foregroundStyle(cut.color(h.row))
                Text(h.inPlay ? h.label : "").font(.system(size: 11))
            }
            .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: .infinity, minHeight: 26)
        }
        .buttonStyle(.plain)
    }

    private func patchName(_ h: Cut.Held) -> String {
        guard h.inPlay else { return "" }
        guard (1...8).contains(h.row), let v = cut.patches[h.row - 1] else { return " " }
        return v.shown
    }

    private func button(_ h: Cut.Held, _ what: String) -> some View {
        Button {
            if h.inPlay {
                Tick.down()
                cut.press("perform", "press", "\(what)-\(lane)")
            }
        } label: {
            Text(h.inPlay ? h.label : "").font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, minHeight: 28)
                .foregroundStyle(h.inPlay && h.value >= 0.5 ? Theme.ink : Theme.text)
                .background(!h.inPlay ? Theme.field
                            : cut.color(h.row).opacity(h.value >= 0.5 ? 1 : 0.25), in: .rect(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in
            if h.inPlay { cut.press("perform", "remove", "\(what)-\(lane)") }
        })
    }
}

// MARK: - harmony

struct HarmonyView: View {
    enum Tab: String, CaseIterable { case chords, rhythm }
    @State private var tab = Tab.chords
    @Environment(Cut.self) private var cut

    var body: some View {
        VStack(spacing: 6) {
            Tabs(tab: $tab)
            if tab == .rhythm {
                RhythmView()
            } else {
                chordsPage
            }
        }
    }

    private var chordsPage: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Pad(title: "on", on: cut.onChords, width: 60, color: cut.color(cut.pageRow)) { cut.press("melody", "on-h", 1) }
                Pad(title: "roll", width: 60) { cut.press("melody", "roll-chords", 1) }
                Choice(label: "key", value: Lists.keys.name(cut.key), options: Lists.keys.names, width: 66) { i, _ in
                    cut.press("melody", "set", "key", Lists.keys.value(i))
                }
                Choice(label: "mode", value: Lists.modes.name(cut.mode), options: Lists.modes.names, width: 112) { i, _ in
                    cut.press("melody", "set", "mode", Lists.modes.value(i))
                }
                Pad(title: cut.style == 2 ? "functional" : "modal", on: cut.style == 2, width: 84) { cut.press("melody", "style", 1) }
                Pad(title: "bass", on: cut.bass == 1, width: 54) { cut.press("melody", "bass", 1) }
                Spacer(minLength: 0)
            }
            HStack(spacing: 4) {
                ForEach(order, id: \.self) { slot in ChordBox(chord: cut.chords[slot - 1]) }
            }
            .frame(maxHeight: .infinity)
            HStack {
                knob("lock", "chord-lock", Double(cut.chordLock) / 100)
                knob("smooth", "smooth", Double(cut.smooth) / 100)
                knob("tension", "tension", Double(cut.tension) / 100)
                knob("home", "home", Double(cut.home) / 100)
                knob("chords", "chords", Lists.fraction("chords", cut.chordCount), text: String(cut.chordCount))
            }
        }
    }

    private var order: [Int] {
        (1...Lists.clamp("chords", cut.chordCount)).sorted { cut.chords[$0 - 1].start < cut.chords[$1 - 1].start }
    }

    private func knob(_ label: String, _ arg: String, _ v: Double, text: String? = nil) -> some View {
        Knob(label: label, value: v, text: text, color: cut.color(cut.pageRow)) { cut.control("melody", arg, $0) }
            .frame(maxWidth: .infinity)
    }
}

/// A chord's box: its name, its spelling and its role. Held, it sounds, and the nanoKEY writes it. Held 700 ms,
/// it pins or unpins, as the TouchOSC layout's did; c_melody leaves it be when keys were played into it, which
/// pinned it already.
struct ChordBox: View {
    let chord: Cut.Chord
    @Environment(Cut.self) private var cut
    @GestureState private var down = false

    var body: some View {
        let lit = cut.sounding == chord.id
        VStack(spacing: 2) {
            Text(chord.name).font(.system(size: 16, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.6)
            Text(chord.spell).font(.system(size: 11)).lineLimit(1).minimumScaleFactor(0.6)
            Text(chord.roman).font(.system(size: 13)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(lit ? Theme.ink : Theme.text)
        .background(cut.color(cut.pageRow).opacity(lit ? 1 : 0.22), in: .rect(cornerRadius: 6))
        .overlay {
            if chord.pinned { RoundedRectangle(cornerRadius: 6).stroke(Theme.text, lineWidth: 1.5) }
        }
        .gesture(DragGesture(minimumDistance: 0)
            .updating($down) { _, on, _ in on = true })
        .onChange(of: down) { _, on in
            if on { Tick.down() }
            cut.press("melody", "audition", chord.id, on ? 1 : 0)
        }
        // Lifted sooner, or taken away by iOS, the task is canceled and nothing is sent.
        .task(id: down) {
            guard down else { return }
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            Tick.down()
            cut.press("melody", "chord-pin", chord.id)
        }
    }
}

// MARK: - melody

struct MelodyView: View {
    enum Tab: String, CaseIterable { case notes, shape }
    @State private var tab = Tab.notes
    @Environment(Cut.self) private var cut

    var body: some View {
        VStack(spacing: 6) {
            Tabs(tab: $tab)
            if tab == .notes {
                NotesView()
            } else {
                shape
            }
        }
    }

    private var shape: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Pad(title: "on", on: cut.onMelody, width: 60, color: cut.color(cut.pageRow)) { cut.press("melody", "on-m", 1) }
                Pad(title: "roll", width: 60) { cut.press("melody", "roll-melody", 1) }
                Pad(title: "clear pins", width: 90) { cut.press("melody", "pins-clear", 1) }
                Spacer()
            }
            Spacer(minLength: 0)
            row(["lock", "fit", "leap", "notes", "length"])
            row(["echo", "loop", "range", "arrive", "octave"])
            Spacer(minLength: 0)
        }
    }

    private func row(_ names: [String]) -> some View {
        HStack {
            ForEach(names, id: \.self) { n in
                let raw = cut.melodyValues[n] ?? 0
                Knob(label: n, value: Lists.fraction(n, raw), text: String(raw), color: cut.color(cut.pageRow)) {
                    cut.control("melody", n, $0)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - keys

struct KeysView: View {
    @Environment(Cut.self) private var cut

    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            HStack(spacing: 10) {
                Text(patchName).font(.system(size: 22, weight: .medium)).foregroundStyle(cut.color(cut.pageRow))
                Text(instrument).font(.system(size: 18)).foregroundStyle(Theme.dim)
            }
            Pad(title: "velocity", on: cut.velocityOn, width: 120) {
                cut.press("velocity", cut.velocityOn ? "off" : "on")
            }
            Spacer()
        }
    }

    private var patchName: String {
        guard (1...8).contains(cut.pageRow), let v = cut.patches[cut.pageRow - 1] else { return "" }
        return v.shown
    }
    private var instrument: String {
        guard (1...8).contains(cut.pageRow), let v = cut.patches[cut.pageRow - 1] else { return "" }
        return v.instrument
    }
}

// MARK: - a patch's screen

/// A patch's screen (Brendan, 2026-11-29: "a unified single screen that represents the settings for the instrument
/// and the behavior"), from either of its rail buttons: a tab for its behavior, on the left as its rail is, one for
/// the saved patch it came from, and one for its instrument, titled with its name, on the right. The instrument's or
/// the behavior's tab, on show, is a dropdown that changes it, and a patch keeps each one's settings, so one it goes
/// back to is as it left it (u_sound.lua, u_patches.lua). The behavior's tab is the patch's behavior page and the other
/// two its setup, as the Launchpad shows them.
struct PatchScreen: View {
    enum Tab { case instrument, behavior, patch }
    @Environment(Cut.self) private var cut
    @State private var sure: String?
    @State private var map = false

    private var tab: Tab { cut.pageKind == "behavior" ? .behavior : (cut.patchTab ? .patch : .instrument) }
    private var patch: Cut.Patch? { cut.pagePatch }
    private var drums: Bool { patch?.behavior == "sequencer" }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                tabButton(.behavior)
                tabButton(.patch)
                tabButton(.instrument)
            }
            // Each tab's header: its name and saves, and the i beside the name (Brendan, 2026-11-29). A behavior with
            // no presets has the i alone.
            if tab == .behavior && Lists.noPresets.contains(patch?.behavior ?? "") {
                HStack(spacing: 8) { InfoButton(on: $map); Spacer(minLength: 0) }.frame(height: 32)
            } else {
                PresetHeader(tab: tab, map: $map)
            }
            if map {
                LaunchpadMap(page: mapPage, hue: cut.hue(max(1, cut.pageRow)))
            } else {
                switch tab {
                case .instrument: instrumentTab
                case .behavior: behaviorTab
                case .patch: Spacer(minLength: 0)
                }
            }
        }
        .onChange(of: cut.pageRow) { _, _ in sure = nil }
    }

    /// The Launchpad's page while this tab is on show: the behavior's, or the sound page, which the instrument and
    /// patch tabs both show.
    private var mapPage: String {
        guard tab == .behavior, let b = patch?.behavior else { return "sound" }
        return b == "sequencer" ? "drums" : b
    }

    // MARK: the tabs

    /// A sequencer's instrument is its kit, by the kit's name, until the rig has said which.
    private func title(_ t: Tab) -> String {
        switch t {
        case .instrument: return drums && !cut.kit.isEmpty ? cut.kit : (patch?.instrument ?? "")
        case .behavior: return Cut.shown(patch?.behavior ?? "")
        case .patch: return "patch"
        }
    }

    /// What the tab on show changes to, when there is more than what it is.
    private func choices(_ t: Tab) -> [String] {
        let list: [String]
        switch t {
        case .instrument: list = drums ? cut.kits : instruments
        case .behavior: list = behaviors
        case .patch: list = []
        }
        return list.count > 1 ? list : []
    }

    @ViewBuilder private func tabButton(_ t: Tab) -> some View {
        let on = tab == t
        let list = choices(t)
        if on && !list.isEmpty {
            Menu {
                ForEach(list, id: \.self) { m in
                    Button { pick(t, m) } label: {
                        let name = t == .behavior ? Cut.shown(m) : m
                        if name == title(t) { Label(name, systemImage: "checkmark") } else { Text(name) }
                    }
                }
            } label: {
                face(title(t), on: true, menu: true)
            }
        } else {
            Button { go(t) } label: { face(title(t), on: on, menu: false) }
                .buttonStyle(.plain)
        }
    }

    /// The patch's color for the tab on show, so it reads apart from a page's own tabs below it.
    private func face(_ title: String, on: Bool, menu: Bool) -> some View {
        HStack(spacing: 5) {
            Text(title).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
            if menu { Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)) }
        }
        .frame(maxWidth: .infinity, minHeight: 32)
        .foregroundStyle(on ? Theme.ink : Theme.text)
        .background(on ? cut.color(cut.pageRow) : Theme.field, in: .rect(cornerRadius: 5))
        .contentShape(.rect)
    }

    /// Another tab: the behavior's is the patch's behavior page, the others its setup. Shown at once; the Organelle
    /// follows.
    private func go(_ t: Tab) {
        Tick.down()
        let r = cut.pageRow
        cut.patchTab = t == .patch
        if t == .behavior {
            guard cut.pageKind != "behavior" else { return }
            cut.pageKind = "behavior"
            cut.press("patches", "show", r, "behavior")
        } else {
            guard cut.pageKind != "setup" else { return }
            cut.pageKind = "setup"
            cut.press("patches", "show", r, "setup")
        }
    }

    private func pick(_ t: Tab, _ m: String) {
        if t == .behavior {
            cut.press("patches", "behavior", cut.pageRow, m)
        } else if drums {
            cut.press("drums", "kit", m)
        } else {
            choose(m)
        }
    }

    /// The behaviors that play on the patch's instrument and have room for another patch, and its own (Brendan,
    /// 2026-11-29: none that isn't available for it). A kit patch's is the sequencer alone.
    private var behaviors: [String] {
        guard let v = patch else { return [] }
        return Lists.behaviors.filter { b in
            b == v.behavior || (cut.hasRoom(b, besides: cut.pageRow) && Cut.plays(b, v.instrument))
        }
    }

    /// What the patch's behavior plays on, in the Lua's order of instruments.
    private var instruments: [String] {
        let plays = Lists.plays[patch?.behavior ?? ""] ?? []
        return Lists.instruments.filter { plays.contains($0) }
    }

    /// Hardware is one patch's: a second patch on it asks first.
    private func choose(_ m: String) {
        if cut.asks(m, besides: cut.pageRow) {
            sure = m
        } else {
            cut.press("patches", "instrument", cut.pageRow, m)
        }
    }

    // MARK: the instrument

    private var instrumentTab: some View {
        VStack(spacing: 8) {
            if let sure {
                HStack(spacing: 8) {
                    Text("\(sure) is another patch's").font(.system(size: 14))
                    Pad(title: "use it", width: 80) { cut.press("patches", "instrument", cut.pageRow, sure); self.sure = nil }
                    Pad(title: "cancel", width: 80) { self.sure = nil }
                    Spacer()
                }
            }
            // A sequencer patch's instrument is its kit: its pads, and each one's sound. One that plays DX7 voices, the
            // fm's, has the voice's screen.
            Group {
                if drums { KitView() } else if cut.voice != nil { FmView() } else { params }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var params: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 6), count: 8)
        return ScrollView {
            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(cut.params) { p in
                    Knob(label: p.name, value: p.value, color: cut.color(cut.pageRow)) {
                        cut.control("instrument", p.name, $0)
                    }
                }
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: the behavior

    @ViewBuilder private var behaviorTab: some View {
        switch patch?.behavior {
        case "sequencer": SequencerView()
        case "harmony": HarmonyView()
        case "melody": MelodyView()
        case "notes": RollView()
        default: KeysView()
        }
    }
}

/// Each tab's header (Brendan, 2026-11-29): the name of the preset it's on, the presets it can take in a dropdown at
/// the field's end, the i beside it, and the saves and the trash on the right, the trash's colors inverted. The patch
/// tab's name is the patch's, and its presets the instrument's and the behavior's together, with the playing knobs
/// (u_sound.lua). Every preset is in the library, for every song, and can have sub-presets one level down, each its
/// own copy: the dropdown lists each main, then its subs.
struct PresetHeader: View {
    let tab: PatchScreen.Tab
    @Binding var map: Bool
    @Environment(Cut.self) private var cut
    @State private var name = ""
    @State private var trashing = false
    @FocusState private var typing: Bool

    private var patch: Cut.Patch? { cut.pagePatch }

    /// The preset on show.
    private var current: String? {
        switch tab {
        case .patch: return cut.songPatch
        case .instrument: return cut.inst
        case .behavior: return cut.bhvr
        }
    }

    private var presets: [Cut.Preset] {
        switch tab {
        case .patch: return cut.songPatches
        case .instrument: return cut.insts
        case .behavior: return cut.bhvrs
        }
    }

    /// The instrument's DX7 voice, where it plays one: the field shows it while no instrument preset is on show,
    /// and its dropdown is the library of voices.
    private var voice: Cut.Voice? { tab == .instrument ? cut.voice : nil }

    /// What the field shows: the patch's name, or the preset's, or the voice's.
    private var shown: String {
        if tab == .patch { return patch?.shown ?? "" }
        if let current { return current.replacingOccurrences(of: "_", with: " ") }
        return voice?.name ?? ""
    }

    /// The voice's bank, or its number on the FM-1's screen, and a * once it has settings of its own.
    private var tag: String {
        guard let v = voice, current == nil, let bank = cut.banks[v.bank] else { return "" }
        var t = bank.tag
        if bank.voices.first?.family == 1,
           let first = cut.banks.keys.sorted().first(where: { cut.banks[$0]?.voices.first?.family == 1 }) {
            t = String(format: "%03d", (v.bank - first) * 32 + v.number)
        }
        return t + (v.edited ? "*" : "")
    }

    /// The main of the preset on show, which a save as new can go under.
    private var main: String? {
        guard let c = current else { return nil }
        return presets.first { $0.name == c }?.parent ?? c
    }

    var body: some View {
        HStack(spacing: 8) {
            TextField("", text: $name)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .focused($typing).submitLabel(.done)
                .padding(.leading, 8).padding(.trailing, tag.isEmpty ? 32 : 72).frame(width: 180, height: 32)
                .background(Theme.field, in: .rect(cornerRadius: 5))
                .overlay(alignment: .trailing) {
                    HStack(spacing: 0) {
                        if !typing && !tag.isEmpty {
                            Text(tag).font(.system(size: 11)).foregroundStyle(Theme.scale).lineLimit(1)
                        }
                        if voice != nil { library } else { dropdown }
                    }
                }
                .onSubmit(rename)
            InfoButton(on: $map)
            Spacer(minLength: 0)
            IconPad(label: "save", size: 32, action: save) { Disk(size: 17) }
            saveAsNew
            IconPad(label: "delete", size: 32, inverted: true, action: { trashing = true }) {
                Image(systemName: "trash").font(.system(size: 15, weight: .semibold))
            }
            .disabled(tab != .patch && current == nil).opacity(tab != .patch && current == nil ? 0.4 : 1)
        }
        .confirmationDialog(tab == .patch ? shown : "delete \(shown)?", isPresented: $trashing,
                            titleVisibility: .visible) { trashChoices }
        .onAppear { name = shown }
        .onChange(of: cut.pageRow) { _, _ in name = shown }
        // Another section's patch on the same row, another preset chosen, or the name as the Organelle took it.
        .onChange(of: shown) { _, _ in if !typing { name = shown } }
    }

    // MARK: what it sends

    private func rename() {
        switch tab {
        case .patch: cut.press("patches", "name", cut.pageRow, name)
        case .instrument: cut.press("sound", "inst-name", name)
        case .behavior: cut.press("sound", "bhvr-name", name)
        }
    }

    private func choose(_ p: String) {
        switch tab {
        case .patch: cut.press("sound", "patch", p)
        case .instrument: cut.press("sound", "inst", p)
        case .behavior: cut.press("sound", "bhvr", p)
        }
    }

    private func save() {
        switch tab {
        case .patch: cut.press("sound", "save")
        case .instrument: cut.press("sound", "inst-save")
        case .behavior: cut.press("sound", "bhvr-save")
        }
    }

    /// 1 under the main on show, 0 a main of its own.
    private func saveAs(under: Bool) {
        Tick.down()
        let u = under ? 1 : 0
        switch tab {
        case .patch: cut.press("sound", "saveas", u)
        case .instrument: cut.press("sound", "inst-saveas", u)
        case .behavior: cut.press("sound", "bhvr-saveas", u)
        }
    }

    // MARK: the controls

    /// Under the main on show or on its own, asked each time (Brendan, 2026-11-29); with none on show, on its own.
    @ViewBuilder private var saveAsNew: some View {
        if let main {
            Menu {
                Button("under \(main.replacingOccurrences(of: "_", with: " "))") { saveAs(under: true) }
                Button("on its own") { saveAs(under: false) }
            } label: {
                Disk(plus: true, size: 17).iconPad(size: 32)
            }
            .menuOrder(.fixed).accessibilityLabel("save as new")
        } else {
            IconPad(label: "save as new", size: 32, action: { saveAs(under: false) }) { Disk(plus: true, size: 17) }
        }
    }

    /// The patch tab's asks which (Brendan, 2026-11-29): the patch off its row, or its preset out of the library.
    /// The others' delete the preset; its subs become mains, named after it.
    @ViewBuilder private var trashChoices: some View {
        switch tab {
        case .patch:
            Button("remove from row", role: .destructive) { cut.press("patches", "remove", cut.pageRow) }
            if current != nil {
                Button("delete from library", role: .destructive) { cut.press("sound", "patch-delete") }
            }
        case .instrument:
            Button("delete", role: .destructive) { cut.press("sound", "inst-delete") }
        case .behavior:
            Button("delete", role: .destructive) { cut.press("sound", "bhvr-delete") }
        }
    }

    /// The fm screen's library of voices, which holds the instrument presets too, from the field's end.
    private var library: some View {
        Button {
            Tick.down()
            cut.fmTab = .voices
        } label: {
            Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 32, height: 32).contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// The presets, from the field's end, the one on show checked, each main's subs set in under it; on the patch
    /// tab, then the patch presets on its instrument from another behavior, that behavior under each, whose sound
    /// alone comes in.
    private var dropdown: some View {
        Menu {
            Section {
                ForEach(presets) { p in
                    Button { choose(p.name) } label: {
                        let t = (p.parent == nil ? "" : "\u{2003}") + p.shown
                        if p.name == current { Label(t, systemImage: "checkmark") } else { Text(t) }
                    }
                }
            }
            if tab == .patch {
                Section {
                    ForEach(cut.otherPatches) { o in
                        Button { choose(o.name) } label: {
                            Text(o.name.replacingOccurrences(of: "_", with: " "))
                            Text(Cut.shown(o.behavior))
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(width: 32, height: 32).contentShape(.rect)
        }
        .menuOrder(.fixed)
    }
}

// MARK: - a patch not made yet

/// The setup page of a row with no patch (Brendan, 2026-11-25): what the patch will do and on what, chosen before
/// it exists, for the section playing. A behavior is patched to an instrument by drawing a cord from one to the
/// other, as in Max or Pd, from either end; a tap chooses one too (Brendan, 2026-11-29). Dim is what can't be
/// chosen here: a behavior with no room for another patch, an instrument no behavior with room plays on, and while
/// a cord is drawn, what it can't reach. Nothing is made until add patch, and then this is its setup page.
/// The rules are u_patches.lua's, in Lists.swift, and it checks what it's sent again.
struct AddPatchView: View {
    @Environment(Cut.self) private var cut
    @State private var pickedBehavior: String?
    @State private var pickedInstrument: String?
    @State private var sure = false
    /// A cord being drawn: the box it starts from, and where the finger is.
    @State private var cord: Cord?

    private struct Cord {
        var left: Bool
        var i: Int
        var to: CGPoint
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(cut.songName.replacingOccurrences(of: "_", with: " ")).font(.system(size: 15, weight: .medium))
                if cut.sections.indices.contains(cut.sectionPlaying - 1) {
                    Text(cut.sections[cut.sectionPlaying - 1].name).font(.system(size: 15)).foregroundStyle(Theme.dim)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 22)
            GeometryReader { g in
                let k = Board(size: g.size)
                ZStack(alignment: .topLeading) {
                    Text("behavior").font(.system(size: 12)).foregroundStyle(Theme.label)
                        .frame(width: k.width, height: Board.label, alignment: .leading)
                    Text("instrument").font(.system(size: 12)).foregroundStyle(Theme.label)
                        .frame(width: k.width, height: Board.label, alignment: .trailing)
                        .offset(x: g.size.width - k.width)
                    ForEach(Lists.behaviors.indices, id: \.self) { i in box(k, true, i) }
                    ForEach(Lists.instruments.indices, id: \.self) { i in box(k, false, i) }
                    cords(k)
                }
                .contentShape(.rect)
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { d in
                        if cord == nil, let h = k.hit(d.startLocation) {
                            Tick.down()
                            cord = Cord(left: h.left, i: h.i, to: d.location)
                        } else {
                            cord?.to = d.location
                        }
                    }
                    .onEnded { d in
                        defer { cord = nil }
                        guard let c = cord else { return }
                        if hypot(d.translation.width, d.translation.height) < 8 { return tap(c.left, c.i) }
                        guard let h = k.drop(d.location, left: !c.left) else { return }
                        connect(c.left ? c.i : h, c.left ? h : c.i)
                    })
            }
            .frame(maxHeight: .infinity)
            HStack(spacing: 8) {
                if sure {
                    Text("\(instrument) is another patch's").font(.system(size: 14))
                    Pad(title: "use it", width: 80) { add() }
                    Pad(title: "cancel", width: 80) { sure = false }
                } else {
                    Pad(title: "add patch", on: true, width: 110, color: cut.color(cut.pageRow)) { add() }
                    Pad(title: "cancel", width: 80) { cut.press("patches", "right", cut.pageRow) }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .onChange(of: cut.pageRow) { _, _ in pickedBehavior = nil; pickedInstrument = nil; sure = false; cord = nil }
    }

    // MARK: the rules (Cut's, what a patch can be)

    private func hasRoom(_ b: String) -> Bool { cut.hasRoom(b) }
    private func plays(_ b: String, _ m: String) -> Bool { Cut.plays(b, m) }

    /// The one tapped, while it has room; else the first that has.
    private var behavior: String {
        if let p = pickedBehavior, hasRoom(p) { return p }
        return Lists.behaviors.first(where: hasRoom) ?? "keys"
    }

    private var playsOn: [String] { Lists.plays[behavior] ?? [] }

    /// The one chosen, while the behavior plays on it; else the first no other patch has.
    private var instrument: String {
        if let p = pickedInstrument, playsOn.contains(p) { return p }
        return playsOn.first { !cut.taken($0) } ?? playsOn.first ?? "sine"
    }

    /// Whether a box can be chosen now, and while a cord is drawn, whether it can take the cord.
    private func can(_ left: Bool, _ i: Int) -> Bool {
        if left {
            let b = Lists.behaviors[i]
            guard hasRoom(b) else { return false }
            if let c = cord, !c.left { return plays(b, Lists.instruments[c.i]) }
            return true
        }
        let m = Lists.instruments[i]
        if let c = cord, c.left { return plays(Lists.behaviors[c.i], m) }
        return Lists.behaviors.contains { hasRoom($0) && plays($0, m) }
    }

    /// A tap: a behavior, or an instrument, and when the behavior can't play on it, the first with room that can.
    private func tap(_ left: Bool, _ i: Int) {
        guard can(left, i) else { return }
        sure = false
        if left { pickedBehavior = Lists.behaviors[i]; return }
        let m = Lists.instruments[i]
        if !playsOn.contains(m) { pickedBehavior = Lists.behaviors.first { hasRoom($0) && plays($0, m) } }
        pickedInstrument = m
    }

    /// A cord drawn from a behavior to an instrument, or back: both chosen, when the one plays on the other.
    private func connect(_ bi: Int, _ mi: Int) {
        let b = Lists.behaviors[bi], m = Lists.instruments[mi]
        guard hasRoom(b), plays(b, m) else { return }
        pickedBehavior = b
        pickedInstrument = m
        sure = false
    }

    /// Hardware is one patch's: a second patch on it asks first, as the setup page's instrument does.
    private func add() {
        if cut.asks(instrument) && !sure {
            sure = true
            return
        }
        cut.press("patches", "add", cut.pageRow, behavior, instrument)
    }

    // MARK: drawing

    /// One box, an outlet on a behavior's right edge and an inlet on an instrument's left, as Pd draws them.
    private func box(_ k: Board, _ left: Bool, _ i: Int) -> some View {
        let o = left ? Lists.behaviors[i] : Lists.instruments[i]
        let on = o == (left ? behavior : instrument)
        let ok = can(left, i)
        let f = k.frame(left, i)
        return Text(left ? Cut.shown(o) : o).font(.system(size: 15, weight: on ? .medium : .regular))
            .padding(.horizontal, 12)
            .frame(width: f.width, height: f.height, alignment: left ? .leading : .trailing)
            .foregroundStyle(on ? Theme.ink : Theme.text.opacity(ok ? 1 : 0.3))
            .background(on ? cut.color(cut.pageRow) : Theme.field.opacity(ok ? 1 : 0.4), in: .rect(cornerRadius: 5))
            .overlay(alignment: left ? .trailing : .leading) {
                Rectangle().fill(on ? Theme.ink : Theme.edge.opacity(ok ? 1 : 0.4))
                    .frame(width: Board.port.width, height: Board.port.height)
            }
            .offset(x: f.minX, y: f.minY)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(left ? Cut.shown(o) : o)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { tap(left, i) }
    }

    /// The cord made, from the behavior chosen to its instrument, and one being drawn, to the finger.
    private func cords(_ k: Board) -> some View {
        let color = cut.color(cut.pageRow)
        let made: (CGPoint, CGPoint)? = {
            guard cord == nil, let b = Lists.behaviors.firstIndex(of: behavior),
                  let m = Lists.instruments.firstIndex(of: instrument) else { return nil }
            return (k.port(true, b), k.port(false, m))
        }()
        let drawn: (CGPoint, CGPoint)? = cord.map { (k.port($0.left, $0.i), $0.to) }
        return Path { p in
            for line in [made, drawn].compactMap({ $0 }) {
                p.move(to: line.0)
                p.addLine(to: line.1)
            }
        }
        .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
        .allowsHitTesting(false)
    }
}

/// Where the add page's boxes sit: two columns of boxes one size, against the page's left and right edges, the
/// shorter column centered on the taller (Brendan, 2026-11-29).
private struct Board {
    let size: CGSize
    static let label: CGFloat = 20
    static let port = CGSize(width: 6, height: 14)
    private static let gap: CGFloat = 6
    /// How far past a column a cord can be let go and still land, toward the middle.
    private static let reach: CGFloat = 40

    private var slots: Int { max(Lists.behaviors.count, Lists.instruments.count) }
    var width: CGFloat { min(200, size.width * 0.32) }
    private var step: CGFloat { min(60, (size.height - Board.label - 4) / CGFloat(slots)) }
    private var top: CGFloat { Board.label + 4 + (size.height - Board.label - 4 - step * CGFloat(slots)) / 2 }

    private func count(_ left: Bool) -> Int { left ? Lists.behaviors.count : Lists.instruments.count }

    func frame(_ left: Bool, _ i: Int) -> CGRect {
        let y = top + CGFloat(slots - count(left)) * step / 2 + CGFloat(i) * step
        return CGRect(x: left ? 0 : size.width - width, y: y, width: width, height: step - Board.gap)
    }

    /// Where a box's cord meets it: a behavior's outlet, an instrument's inlet.
    func port(_ left: Bool, _ i: Int) -> CGPoint {
        let f = frame(left, i)
        return CGPoint(x: left ? f.maxX - Board.port.width / 2 : f.minX + Board.port.width / 2, y: f.midY)
    }

    /// The box a touch starts on.
    func hit(_ p: CGPoint) -> (left: Bool, i: Int)? {
        for left in [true, false] {
            for i in 0..<count(left) where frame(left, i).insetBy(dx: 0, dy: -Board.gap / 2).contains(p) {
                return (left, i)
            }
        }
        return nil
    }

    /// The box in a column a cord is let go on, a little past the column's inner edge counting.
    func drop(_ p: CGPoint, left: Bool) -> Int? {
        (0..<count(left)).first { i in
            let f = frame(left, i)
            let wide = CGRect(x: left ? f.minX : f.minX - Board.reach, y: f.minY - Board.gap / 2,
                              width: f.width + Board.reach, height: f.height + Board.gap)
            return wide.contains(p)
        }
    }
}

// MARK: - songs and sections

/// Three columns: a setlist's songs, the song's sections, the section's settings.
struct SongsView: View {
    @Environment(Cut.self) private var cut
    @State private var showAll = false
    @State private var deleting = false
    @State private var naming: Naming?
    @State private var typed = ""
    @State private var settings = false
    enum Naming { case song, section, set }
    /// The setlist dropdown's height.
    static let dropdown: CGFloat = 34

    var body: some View {
        // The sections and the section start under the setlist dropdown, level with the songs (Brendan,
        // 2026-11-28), and scroll when they run long.
        VStack(spacing: 4) {
            header
            HStack(alignment: .top, spacing: 8) {
                songs.frame(width: 204)
                sections.frame(width: 214)
                ScrollView { detail }.scrollBounceBehavior(.basedOnSize).frame(maxWidth: .infinity)
            }
        }
        .sheet(isPresented: $settings) { SettingsView() }
        // The menus read as written, top down: iOS reverses one that opens upward from the bottom row.
        .menuOrder(.fixed)
        .alert(title, isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } })) {
            TextField("", text: $typed)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button("Done") { name() }
            Button("Cancel", role: .cancel) { }
        }
    }

    private var title: String {
        switch naming {
        case .song: return "song's name"
        case .section: return "section's name"
        case .set: return "setlist's name"
        default: return ""
        }
    }

    private func name() {
        switch naming {
        case .song: cut.press("songs", "name", typed)
        case .section: cut.press("sections", "name", typed)
        case .set: cut.press("songs", "set-name", typed)
        default: break
        }
        naming = nil
    }

    private func ask(_ n: Naming, _ now: String) {
        typed = now
        naming = n
    }

    /// The setlist dropdown, naming it and a new one beside it, and the settings at the far end (Brendan, 2026-11-29);
    /// PLAY and STOP centered between them (Brendan, 2026-12-04), PLAY lit while the transport runs.
    private var header: some View {
        HStack(spacing: 4) {
            Menu {
                ForEach(Array(cut.sets.enumerated()), id: \.offset) { i, s in
                    Button(s) { showAll = false; cut.press("songs", "choose", i + 1) }
                }
                Button("all songs") { showAll = true }
            } label: {
                HStack {
                    Text(showAll ? "all songs" : setName).font(.system(size: 15, weight: .medium)).lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 10))
                }
                .padding(.horizontal, 8).frame(height: Self.dropdown)
                .foregroundStyle(Theme.text)
                .background(Theme.field, in: .rect(cornerRadius: 5))
            }
            .frame(width: 204)
            icon("pencil", "name this setlist", on: !showAll) { ask(.set, setName) }
            icon("plus", "new setlist") { showAll = false; cut.press("songs", "new-set") }
            Spacer()
            transport("play.fill", "play", lit: cut.playing) { cut.press("transport", "start") }
            transport("stop.fill", "stop", lit: false) { cut.press("transport", "stop") }
            Spacer()
            icon("gearshape", "settings") { settings = true }
        }
    }

    private func transport(_ name: String, _ label: String, lit: Bool, _ action: @escaping () -> Void) -> some View {
        Button { Tick.down(); action() } label: {
            Image(systemName: name).font(.system(size: 15, weight: .semibold))
                .frame(width: 48, height: Self.dropdown)
                .foregroundStyle(lit ? Theme.ink : Theme.text)
                .background(lit ? Theme.playing : Theme.field, in: .rect(cornerRadius: 5))
                .contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }

    /// A column's arrows, back and on (Brendan, 2026-12-04): each dim where there is nothing that way.
    private func arrows(back: Bool, on: Bool, _ step: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 4) {
            arrow("backward.end.fill", "back", on: back) { step(-1) }
            arrow("forward.end.fill", "on", on: on) { step(1) }
        }
    }

    private func arrow(_ name: String, _ label: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button { Tick.down(); action() } label: {
            Image(systemName: name).font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: Self.dropdown, maxHeight: Self.dropdown)
                .foregroundStyle(on ? Theme.text : Theme.scale)
                .background(Theme.field, in: .rect(cornerRadius: 5))
                .contentShape(.rect)
        }
        .buttonStyle(.plain).disabled(!on).accessibilityLabel(label)
    }

    private func icon(_ name: String, _ label: String, on: Bool = true, _ action: @escaping () -> Void) -> some View {
        Button { Tick.down(); action() } label: {
            Image(systemName: name).font(.system(size: 14, weight: .semibold))
                .frame(width: Self.dropdown, height: Self.dropdown)
                .foregroundStyle(on ? Theme.text : Theme.scale)
                .background(Theme.field, in: .rect(cornerRadius: 5))
                .contentShape(.rect)
        }
        .buttonStyle(.plain).disabled(!on).accessibilityLabel(label)
    }

    private var songs: some View {
        VStack(spacing: 4) {
            arrows(back: songRows.indices.contains(songAt - 2), on: songRows.indices.contains(songAt)) { stepSong($0) }
            // A setlist's songs drag to reorder, held first (Brendan, 2026-11-28); the list of all songs doesn't.
            List {
                if showAll {
                    ForEach(cut.allSongs, id: \.key) { s in
                        ListRow(number: nil, name: s.name, words: s.words, selected: s.id == cut.songSelected,
                                playing: s.words.contains("loaded"), queued: s.words.contains("next"),
                                unsaved: s.unsaved) {
                            cut.press("songs", "select", s.id)
                        }
                        .rowInList()
                    }
                } else {
                    ForEach(cut.setEntries, id: \.key) { e in
                        // Each entry but the last goes on to the next by itself or waits for next (Brendan, 2026-12-04).
                        let on = e.words.contains("goes on")
                        ListRow(number: e.id, name: e.name, words: e.words, selected: e.id == cut.entrySelected,
                                playing: e.words.contains("loaded"), queued: e.words.contains("next"),
                                unsaved: e.unsaved, grip: true, goesOn: e.id < cut.setEntries.count ? on : nil,
                                flip: { cut.press("songs", "on", e.id, on ? 0 : 1) }) {
                            cut.press("songs", "entry", e.id)
                        }
                        .rowInList()
                    }
                    .onMove { from, to in dragged("songs", from, to) }
                }
            }
            .rowsList()
            // The songs page is for setting up and writing, not playing (Brendan, 2026-11-28): no load; a song
            // tapped while stopped loads, and while playing the arrow and the keys go to the next.
            // +, - and rename, no menu (Brendan, 2026-11-28). In a setlist + is a new song or one not in
            // it, and - takes the selected one off; in all songs + is a new song, and - deletes, asked first.
            HStack(spacing: 4) {
                if showAll {
                    small("+", symbol: true) { cut.press("songs", "new") }
                } else {
                    Menu {
                        // A new song joins the setlist on show and loads; a full setlist can't take it, so
                        // the list goes to all songs, where it is (Brendan, 2026-11-25).
                        Button("new song") {
                            if cut.setEntries.count >= Lists.setlistSize { showAll = true }
                            cut.press("songs", "new")
                        }
                        Section {
                            ForEach(notInSet, id: \.key) { s in
                                Button(s.name) { cut.press("songs", "add", s.id) }
                            }
                        }
                        .disabled(cut.setEntries.count >= Lists.setlistSize)
                    } label: {
                        label("+", symbol: true)
                    }
                }
                small("\u{2212}", symbol: true) {
                    if showAll { deleting = true } else { cut.press("songs", "remove") }
                }
                small("rename") { ask(.song, selectedSong) }
            }
        }
        // The phone asks, since a song's files go with it; u_song deletes at every delete it's sent.
        .confirmationDialog("delete \(selectedSong)?", isPresented: $deleting, titleVisibility: .visible) {
            Button("delete", role: .destructive) { cut.press("songs", "delete") }
        }
    }

    /// The rows the songs column shows.
    private var songRows: [Cut.Row] { showAll ? cut.allSongs : cut.setEntries }

    /// Where the song arrows step from, 1 the first row: the song queued, else the one loaded; 0 for neither shown.
    private var songAt: Int {
        if let q = songRows.firstIndex(where: { $0.words.contains("next") }) { return q + 1 }
        return showAll ? cut.songSelected : cut.entrySelected
    }

    /// A song arrow: the row before or after, asked for as its tap asks (queued for the bar while playing).
    private func stepSong(_ d: Int) {
        let k = songAt + d
        guard songRows.indices.contains(k - 1) else { return }
        if showAll { cut.press("songs", "select", k) } else { cut.press("songs", "entry", k) }
    }

    private var notInSet: [Cut.Row] {
        cut.allSongs.filter { s in !cut.setEntries.contains { $0.name == s.name } }
    }

    private var selectedSong: String {
        cut.allSongs.first { $0.id == cut.songSelected }?.name ?? ""
    }

    private var setName: String {
        (1...max(1, cut.sets.count)).contains(cut.setChosen) && !cut.sets.isEmpty ? cut.sets[cut.setChosen - 1] : "-"
    }

    private var sections: some View {
        // No heading: the song is the one lit in the songs column (Brendan, 2026-11-28). The arrows step from the
        // section queued, else the one playing, and a tap cues the section too (Brendan, 2026-12-04).
        VStack(spacing: 4) {
            arrows(back: sectionAt > 1, on: sectionAt < cut.sections.count) { cut.press("sections", "step", $0) }
            List {
                ForEach(cut.sections, id: \.key) { s in
                    ListRow(number: s.id, name: s.name, words: s.words, selected: s.id == cut.sectionSelected,
                            playing: s.id == cut.sectionPlaying, queued: s.id == cut.sectionQueued,
                            unsaved: s.unsaved, grip: true) {
                        cut.press("sections", "cue", s.id)
                    }
                    .rowInList()
                }
                .onMove { from, to in dragged("sections", from, to) }
            }
            .rowsList()
            HStack(spacing: 4) {
                // A new section (Brendan, 2026-11-28): blank, a copy of the selected one as saved, or what's
                // playing as it stands, after which the one it was goes back to what's saved of it.
                Menu {
                    Button("blank") { cut.press("sections", "blank") }
                    Button("copy") { cut.press("sections", "copy") }
                    Button("copy with changes") { cut.press("sections", "saveas") }
                } label: {
                    label("+", symbol: true)
                }
                small("rename") { ask(.section, selected?.name ?? "") }
                Menu {
                    // The song loaded's save and discard, every section's (Brendan, 2026-11-28: the
                    // Launchpad's bottom rows' rightmost buttons before).
                    Button("save") { cut.press("songs", "save") }.disabled(!cut.unsaved)
                    Button("discard changes") { cut.press("songs", "revert") }.disabled(!cut.unsaved)
                    Button("delete section", role: .destructive) { cut.press("sections", "delete") }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 44, height: 36)
                        .foregroundStyle(Theme.text).background(Theme.field, in: .rect(cornerRadius: 6))
                }
            }
        }
    }

    private var selected: Cut.Row? {
        cut.sections.first { $0.id == cut.sectionSelected }
    }

    private var sectionAt: Int { cut.sectionQueued > 0 ? cut.sectionQueued : cut.sectionPlaying }

    /// onMove's offsets, from 0, `to` counted before the row leaves, as places from 1 after it lands.
    private func dragged(_ kind: String, _ from: IndexSet, _ to: Int) {
        guard let i = from.first else { return }
        cut.move(kind, from: i + 1, to: to > i ? to : to + 1)
    }

    /// The selected section's settings as bars (Brendan, 2026-11-28), in his order: time, last step, cycles, tempo,
    /// swing, drunk, then reset knob positions, which opens a grid of every section's. Cycles is how many times it
    /// plays from its first step to its last before the next section starts, 0 a loop (Brendan, 2026-11-28:
    /// "cycles", not "length"). Time drags its top number, which the patch takes a step at a time; its bottom one
    /// changes nothing, so it has no control (phone.md). Every bar is the section selected's (Brendan, 2026-12-04: "It
    /// should all always follow which section is selected"): the one playing's live, set as it plays; another's as
    /// it holds them, set for when it starts (u_song's set).
    private var detail: some View {
        VStack(spacing: 5) {
            Bar(label: "time", value: setting(0, cut.drum(DrumsAt.num)), range: Lists.timeTop, per: 8,
                text: { "\($0)/\(setting(1, cut.drum(DrumsAt.den)))" }, began: mark, ended: markEnd) { now, was in
                if held { return set("num", Lists.timeTop.clamp(now)) }
                for _ in 0..<abs(now - was) { cut.press("drums", "num", now > was ? 1 : -1) }
            }
            Bar(label: "last step", value: setting(2, cut.drum(DrumsAt.last)), range: Lists.trackLast, per: 7,
                began: mark, ended: markEnd) { now, _ in
                if held { return set("last", Lists.trackLast.clamp(now)) }
                cut.press("drums", "set-last", Lists.trackLast.clamp(now))
            }
            Bar(label: "cycles", value: length, range: Lists.sectionLength, per: 5,
                text: { $0 == 0 ? "loop" : String($0) }) { now, _ in
                cut.press("sections", "length", Lists.sectionLength.clamp(now))
            }
            // The bar shows 40 to 240, where tempos are; it sends any u_tempo takes.
            Bar(label: "tempo", value: setting(3, cut.tempo), range: Lists.tempo, fill: 40...240, per: 2,
                began: mark, ended: markEnd) { now, _ in
                if held { return set("tempo", Lists.tempo.clamp(now)) }
                cut.press("tempo", Lists.tempo.clamp(now))
            }
            Bar(label: "swing", value: setting(4, cut.drum(DrumsAt.swing)), range: Lists.swing, per: 8,
                began: mark, ended: markEnd) { now, _ in
                if held { return set("swing", Lists.swing.clamp(now)) }
                cut.press("drums", "set-swing", Lists.swing.clamp(now))
            }
            Bar(label: "drunk", value: setting(5, cut.drum(DrumsAt.drunk)), range: 0...100, per: 3,
                began: mark, ended: markEnd) { now, _ in
                if held { return set("drunk", now) }
                cut.press("drums", "drunk", now)
            }
            // Whether each patch's knobs reset as each section starts, set in a grid of them all (ResetsGrid).
            Button { Tick.down(); cut.resetsOpen = true } label: {
                HStack {
                    Text("reset knob positions").font(.system(size: 13)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.dim)
                }
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 10)
                .frame(height: 40)
                .background(Theme.field, in: .rect(cornerRadius: 6))
            }
            .buttonStyle(.plain)
        }
    }

    /// A bar held and let go: what its owner puts between is one edit, which undo takes back atom by atom (u_song's
    /// R.mark). Cycles needs neither, as the store's own edit.
    private func mark() { cut.press("sections", "mark") }
    private func markEnd() { cut.press("sections", "mark-end") }

    /// Whether the section selected isn't the one playing, so the bars are its as it holds them.
    private var held: Bool { cut.sectionSelected != cut.sectionPlaying }

    /// A bar's value: the section selected's as it holds it (u_song's R.settings, in its order), or live for the
    /// section playing, and for a setting the section holds none of, which it plays at as it is.
    private func setting(_ i: Int, _ live: Double) -> Int {
        let v = cut.sectionSettings.indices.contains(i) ? cut.sectionSettings[i] : -1
        return held && v >= 0 ? v : Int(live.rounded())
    }

    private func set(_ name: String, _ v: Int) { cut.press("sections", "set", name, v) }

    private var length: Int {
        let i = cut.sectionSelected - 1
        return cut.sectionLengths.indices.contains(i) ? cut.sectionLengths[i] : 0
    }

    private func small(_ t: String, symbol: Bool = false, _ a: @escaping () -> Void) -> some View {
        Button { Tick.down(); a() } label: { label(t, symbol: symbol) }
            .buttonStyle(.plain)
    }

    /// A button's face under a column, a word or, larger, + or -.
    private func label(_ t: String, symbol: Bool = false) -> some View {
        Text(t).font(.system(size: symbol ? 20 : 13)).lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: 36)
            .foregroundStyle(Theme.text).background(Theme.field, in: .rect(cornerRadius: 6))
    }
}

struct ListRow: View {
    let number: Int?
    let name: String
    let words: String
    let selected: Bool
    let playing: Bool
    let queued: Bool
    var unsaved = false
    var grip = false
    /// A setlist entry's: whether it goes on to the next song by itself, an arrow down, or waits for next, two bars, tapped
    /// to flip (Brendan, 2026-12-04); nil for none.
    var goesOn: Bool? = nil
    var flip: () -> Void = {}
    let tap: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button { tap() } label: {
                HStack(spacing: 6) {
                    if grip {
                        Image(systemName: "line.3.horizontal").font(.system(size: 11)).foregroundStyle(quiet)
                    }
                    if let number {
                        Text(String(number)).font(.system(size: 12)).foregroundStyle(quiet).frame(width: 18, alignment: .trailing)
                    }
                    // Unsaved, in italics (Brendan, 2026-11-28). Playing, in the playing color.
                    Text(name).font(.system(size: 15)).italic(unsaved).lineLimit(1)
                        .foregroundStyle(selected ? Theme.ink : (playing ? Theme.playing : Theme.text))
                    Spacer(minLength: 2)
                    Text(shownWords).font(.system(size: 12)).foregroundStyle(quiet).lineLimit(1)
                }
                .padding(.leading, 8).padding(.trailing, goesOn == nil ? 8 : 6)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if let goesOn {
                Button { Tick.down(); flip() } label: {
                    Image(systemName: goesOn ? "arrow.down" : "pause.fill")
                        .font(.system(size: goesOn ? 15 : 12, weight: .bold))
                        .foregroundStyle(selected ? Theme.ink : (goesOn ? Theme.text : Theme.edge))
                        .frame(width: 30, height: 30)
                        .background(selected ? Theme.ink.opacity(0.18) : Theme.field, in: .rect(cornerRadius: 5))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.trailing, 4)
                .accessibilityLabel(goesOn ? "goes on" : "waits")
            }
        }
        .frame(height: 38)
        .background(selected ? Theme.selection : Theme.alt, in: .rect(cornerRadius: 5))
        // The bar marks a row playing or queued, but not a selected one playing (Brendan, 2026-11-29).
        .overlay(alignment: .leading) {
            if queued || (playing && !selected) {
                Rectangle().fill(queued ? Theme.accent : Theme.playing).frame(width: 4)
            }
        }
        .clipShape(.rect(cornerRadius: 5))
    }

    private var quiet: Color { selected ? Theme.ink.opacity(0.7) : Theme.dim }

    /// What the row says besides: next bar, or a section's length. Loaded is the playing color, unsaved the italics,
    /// and goes on the icon.
    private var shownWords: String {
        words.components(separatedBy: " · ").filter { !["-", "loaded", "unsaved", "goes on"].contains($0) }
            .joined(separator: " · ")
    }
}

/// A List that looks as the page's rows did in a stack, so its rows can drag to reorder (onMove).
extension View {
    func rowsList() -> some View {
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .environment(\.defaultMinListRowHeight, 41)
    }

    func rowInList() -> some View {
        listRowInsets(EdgeInsets(top: 1.5, leading: 0, bottom: 1.5, trailing: 0))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

// MARK: - diagnostics

struct DiagView: View {
    @Environment(Cut.self) private var cut

    var body: some View {
        VStack(spacing: 12) {
            Spacer()
            HStack(spacing: 12) {
                Pad(title: "diagnostics", width: 130) { cut.press("perform", "ctl", 0, "diag", 0, 1) }
                Pad(title: "test mode", width: 130) { cut.press("perform", "ctl", 0, "test-mode", 0, 1) }
            }
            HStack(spacing: 12) {
                Pad(title: "FM voice 1", width: 130) { cut.press("sound", "vox", 1) }
                Pad(title: "FM voice 2", width: 130) { cut.press("sound", "vox", 2) }
            }
            Spacer()
        }
    }
}

/// A row of tabs inside a page.
struct Tabs<T: Hashable & RawRepresentable & CaseIterable>: View where T.RawValue == String, T.AllCases: RandomAccessCollection {
    @Binding var tab: T

    var body: some View {
        HStack(spacing: 4) {
            ForEach(T.allCases, id: \.self) { t in
                Button { tab = t } label: {
                    Text(t.rawValue).font(.system(size: 14, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .foregroundStyle(tab == t ? Theme.ink : Theme.text)
                        .background(tab == t ? Theme.selection : Theme.field, in: .rect(cornerRadius: 5))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// The app's own settings, off the songs page's gear (Brendan, 2026-11-29): for now, which build this is.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    private var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
    private var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("settings").font(.system(size: 17, weight: .semibold))
                Spacer()
                Button("done") { dismiss() }.font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.accent)
            }
            HStack {
                Text("build").foregroundStyle(Theme.label)
                Spacer()
                Text("\(version) (\(build))").monospacedDigit()
            }
            .font(.system(size: 15))
            .padding(.horizontal, 12).frame(height: 38)
            .background(Theme.field, in: .rect(cornerRadius: 5))
            Spacer()
        }
        .padding(20)
        .foregroundStyle(Theme.text)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.back)
        .presentationBackground(Theme.back)
    }
}
