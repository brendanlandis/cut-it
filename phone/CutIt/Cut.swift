import Foundation
import Network
import Observation

/// What the phone knows of Cut It: whatever the Organelle last said. Everything here is drawn, none of it decided.
@MainActor
@Observable
final class Cut {
    struct Chord: Identifiable {
        let id: Int          // its slot, 1 to 8
        var name = "-", spell = "-", roman = "-"
        var start = -1
        var pinned = false
    }

    struct Patch: Equatable {
        var name: String, behavior: String, instrument: String
        var shown: String { name.replacingOccurrences(of: "_", with: " ") }
    }

    /// A control in play, on the performance page.
    struct Held: Equatable {
        var label = "-", row = 0
        var value = 0.0
        var waiting = false
        var inPlay: Bool { label != "-" }
    }

    struct Strip: Equatable {
        var knob = Held(), fader = Held(), top = Held(), bottom = Held()
    }

    /// A row of the songs page: `id` is its place, from 1, as the Organelle counts it; `key` is what it
    /// is, its name and how many before it share the name, so a row dragged keeps it and the list moves
    /// it rather than redrawing every row.
    struct Row: Identifiable, Equatable {
        let id: Int
        var name: String
        var words = ""
        var key = ""
        var unsaved = false
    }

    private static func keyed(_ rows: [Row]) -> [Row] {
        var seen: [String: Int] = [:]
        return rows.map { r in
            var r = r
            let n = seen[r.name, default: 0]
            seen[r.name] = n + 1
            r.key = "\(r.name)#\(n)"
            return r
        }
    }

    /// A value set only when it changes: the lists come on every heartbeat, and each set redraws the
    /// page, which a drag in progress can't take.
    private func set<T: Equatable>(_ path: ReferenceWritableKeyPath<Cut, T>, _ value: T) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }

    var linked = false
    /// A press given up with no answer, until one is answered: the instrument's state can keep arriving while
    /// nothing the phone sends does (ref/device/phone.md, The app can hear and not be heard).
    var unheard = false
    /// Test mode, the Organelle's own, from the heartbeat: the line check stands in for the page while it's on.
    var testMode = false
    /// The synth the nanoKEY plays, c_synth's choice.
    var synth = "fm"
    /// The kit the sequencer patch on show plays, each of the four its own, and every kit on the Organelle, c_sampler's
    /// (ref/component/sequencer.md, Kits).
    var kit = ""
    var kits: [String] = []
    /// The line check: the step on show, each step's verdict by its number, and how many verdicts the Organelle has
    /// answered, which flashes the button that gave the last.
    let lineCheck = LineCheck.bundled()
    var checkAt = 0
    var verdicts: [Int: String] = [:]
    var lastVerdict = ""
    var verdictsHeard = 0

    // The page and the patches.
    var pageName = "perform"
    var pageKind = "perform"
    var pageRow = 0
    /// A patch's setup on its screen's patch tab, not its instrument's: the Organelle knows nothing of it.
    var patchTab = false
    var patches = [Patch?](repeating: nil, count: 8)
    /// Each row's color, 1 to 8: its patch's, which goes with it when it moves, and on a row with none the one a
    /// patch made there would take (u_patches.lua's R.colors), so the phone and the Launchpad agree.
    var colors = Array(1...8)
    func hue(_ row: Int) -> Int { (1...8).contains(row) ? colors[row - 1] : 0 }
    /// The patch whose page is on show; none on a page of its own, or on the setup of a row not given one yet.
    var pagePatch: Patch? { (1...8).contains(pageRow) ? patches[pageRow - 1] : nil }

    // The controls in play.
    var armed = 0
    var strips = [Strip](repeating: Strip(), count: 8)

    // The melody grid.
    var loop = 16
    var tonic = 0
    var scale: Set<Int> = [0, 2, 3, 5, 7, 8, 10]
    var notes = [Int](repeating: 0, count: 32)
    var codes = [Int](repeating: 0, count: 32)
    var every = 4
    var melodyStep = -1
    // The notes line's piano roll, sequencer (notes): its notes, its loop's length, where it is, and how many edits
    // its undo and redo have.
    var roll: [RollNote] = []
    var rollLast = 16
    var rollStep = -1
    var rollUndos = 0
    var rollRedos = 0
    /// While a finger is on the roll, what the Organelle says doesn't move it.
    var rollHolding = false
    // The rhythm grid, and the chords' controls.
    var total = 32
    var last = 16
    var span = 2
    var gridStep = -1
    var chords = (1...8).map { Chord(id: $0) }
    var sounding = 0
    var onChords = false
    var onMelody = false
    var chordCount = 4
    var chordLock = 0
    var smooth = 0
    var tension = 0
    var home = 0
    var key = 1
    var mode = 6
    var style = 1
    var bass = 0
    var melodyValues: [String: Int] = [:]

    // The drum page: the sequencer (samples) patch on show, and its sampler.
    var drumTrack = 1
    var playing = false
    var drumRaw = [Double](repeating: 0, count: DrumsAt.count)
    /// Each pad's name in the kit on show, "" for one it has none for (c_steps' names, from the kit's names.txt).
    var padNames = [String](repeating: "", count: 16)
    var tempo = 120.0

    // The songs and sections page.
    var sets: [String] = []
    var setChosen = 1
    var setEntries: [Row] = []
    var entrySelected = 0
    var allSongs: [Row] = []
    var songSelected = 0
    var songName = "-"
    var unsaved = false
    var sections: [Row] = []
    var sectionPlaying = 0
    var sectionQueued = 0
    var sectionSelected = 0
    var sectionLengths: [Int] = []
    /// Each section's rows, 1 where its patch keeps its knobs as the section starts, 0 where they reset (u_song's
    /// R.keeps).
    var sectionKeeps: [[Int]] = []
    /// The section selected's settings as it holds them, u_song's R.settings: time's two numbers, the last step, the
    /// tempo, the swing and the drunkenness, -1 for one it holds none of (Brendan, 2026-12-04).
    var sectionSettings: [Int] = []
    /// Whether the songs page's undo and redo have an edit to take back or do again (u_song's R.undo, R.redo).
    var canUndo = false
    var canRedo = false
    /// The reset knob positions grid, open over the songs page.
    var resetsOpen = false
    // The keys.
    var velocityOn = true

    // The patch on show's instrument parameters, and the presets in the library it can take (u_sound.lua): patch
    // presets of its behavior on its instrument, its instrument's, its behavior's, and the one of each it came from,
    // nil for none.
    var params: [Param] = []
    var songPatches: [Preset] = []
    /// The patch presets on its instrument saved from another behavior: their sound alone comes in.
    var otherPatches: [Other] = []
    var songPatch: String?
    var insts: [Preset] = []
    var inst: String?
    var bhvrs: [Preset] = []
    var bhvr: String?

    /// A preset, and the main it's a sub-preset of, nil for a main: each main comes before its subs.
    struct Preset: Identifiable, Equatable {
        var id: String { name }
        var name: String, parent: String?
        var shown: String { name.replacingOccurrences(of: "_", with: " ") }
    }

    struct Other: Identifiable, Equatable {
        var id: String { name }
        var name: String, behavior: String
    }

    struct Param: Identifiable, Equatable {
        var id: String { name }
        var name: String, value: Double
    }

    /// The fm patch's DX7 voice (u_sound's R.phone), nil for an instrument with none: the library's banks, its bank
    /// and voice, 1 the first, whether it has settings of its own, its name, and its settings, as Lists.voiceParams
    /// orders them.
    var voice: Voice?
    struct Voice: Equatable {
        var banks: Int, bank: Int, number: Int, edited: Bool, name: String
        var d: [Int]
        func value(_ i: Int) -> Int { d.indices.contains(i) ? d[i] : 0 }
    }
    /// The DX7 library's banks as the rig names them (u_sound's R.names), asked for one at a time, 1 the first.
    var banks: [Int: Bank] = [:]
    struct Bank: Equatable {
        var tag: String
        var voices: [Named]
    }
    struct Named: Equatable {
        var name: String
        /// Its family, Lists.families' place, 1 the first.
        var family: Int
    }
    /// The fm screen's tab, family and operator on show, kept while the screen comes and goes.
    var fmTab: FmTab = .voices
    var fmFamily: String?
    var fmOperator: Int?
    private var askedNames: [Int: Date] = [:]
    /// When a setting was last moved here: the rig's state, a moment behind, doesn't move it back meanwhile.
    private var editedAt = Date.distantPast

    private let link = Link()
    // Presses not yet heard. A start somewhere in the numbers a float holds exactly, so the app starting again
    // doesn't repeat one still remembered.
    private var seq = Int.random(in: 1...8_000_000)
    private var waiting: [Int: (message: [OSCValue], tries: Int)] = [:]
    /// The piano roll's presses among them.
    private var rollWaiting: Set<Int> = []
    /// About 4 s of sending, every 120 ms: the phone's WiFi can stall for over a second (pings to it, 2026-11-29),
    /// and a save given up in one was lost. u_once lets each through once however many arrive.
    private static let maxTries = 32

    func start() {
        link.onMessage = { [weak self] path, args in
            Task { @MainActor in self?.heard(path, args) }
        }
        // `-port <n>` and `-listen <n>` on launch move its two ports, so two copies in the Simulator can each have a
        // stand-in (phone/standin.py); `-host <address>` points a phone's build elsewhere, and a Simulator build
        // nowhere: it sends only to the stand-in (Link.host). Read from this launch alone, never the app's saved
        // defaults, where a host written once in a Simulator (2026-11-29) took every launch after it to the Mac's
        // network address, where no stand-in listens, and no press was heard.
        let args = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
        func arg(_ key: String) -> String? { args[key].map { "\($0)" } }
        func port(_ key: String, _ fallback: NWEndpoint.Port) -> NWEndpoint.Port {
            arg(key).flatMap { UInt16($0) }.flatMap { NWEndpoint.Port(rawValue: $0) } ?? fallback
        }
        #if targetEnvironment(simulator)
        let host = Link.host
        #else
        let host = arg("host") ?? Link.host
        #endif
        link.start(host: host, sendPort: port("port", Link.sendPort), listenPort: port("listen", Link.listenPort))
        // Linked while anything comes from the Organelle, the heartbeat at least twice a second, timed as it
        // arrives, not when this thread gets to it; nothing to connect, so a dropped network comes back by itself.
        // Five heartbeats missed before it says so: the phone's WiFi can stall for over a second.
        Task { @MainActor [weak self] in
            while let self {
                self.linked = Date().timeIntervalSince(self.link.heardAt) < 2.5
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
        Task { @MainActor [weak self] in
            while let self {
                self.resend()
                try? await Task.sleep(for: .milliseconds(120))
            }
        }
    }

    /// Coming back to the app: new sockets, and no finger is still down.
    func cameBack() {
        holding = false
        rollHolding = false
        waiting = [:]
        rollWaiting = []
        link.restart()
    }

    private func values(_ words: [Any]) -> [OSCValue] {
        words.map {
            if let s = $0 as? String { return .text(s) }
            if let i = $0 as? Int { return .number(Float(i)) }
            return .number(Float(($0 as? Double) ?? 0))
        }
    }

    /// Something continuous, a knob or a drag: the next value will follow, so one lost doesn't matter.
    func send(_ words: Any...) {
        link.send(values(words))
    }

    /// Where row `k` lands when row `from` moves to `to` and the rows between close up, 1 the first (lua-rules'
    /// H.row_moved).
    static func shifted(_ k: Int, from: Int, to: Int) -> Int {
        if k == from { return to }
        if from < to && k > from && k <= to { return k - 1 }
        if from > to && k >= to && k < from { return k + 1 }
        return k
    }

    /// A row dragged, `sections` or `songs` (a setlist's entries), 1 the first: the Organelle moves it with
    /// `move <from> <to>`, and the list here moves now, so it doesn't jump back while the lists come.
    func move(_ kind: String, from: Int, to: Int) {
        let rows = kind == "sections" ? sections : setEntries
        guard from != to, rows.indices.contains(from - 1), rows.indices.contains(to - 1) else { return }
        func shift(_ k: Int) -> Int { Cut.shifted(k, from: from, to: to) }
        var r = rows
        r.insert(r.remove(at: from - 1), at: to - 1)
        r = r.enumerated().map { Row(id: $0.offset + 1, name: $0.element.name, words: $0.element.words, key: $0.element.key,
                                                 unsaved: $0.element.unsaved) }
        if kind == "sections" {
            sections = r
            if sectionLengths.count == rows.count {
                sectionLengths.insert(sectionLengths.remove(at: from - 1), at: to - 1)
            }
            sectionPlaying = shift(sectionPlaying)
            sectionQueued = shift(sectionQueued)
            sectionSelected = to
            press("sections", "move", from, to)
        } else {
            setEntries = r
            entrySelected = to
            press("songs", "move", from, to)
        }
    }

    /// A patch held and dragged on the rails (Brendan, 2026-11-28: "hold and drag voices to reorder them, just as
    /// with songs and sections"): the Organelle moves it with `patches move <from> <to>`, the rows between closing
    /// up, and its sound, its engine and what it has in play go with it (u_patches' R.move). The rails move now.
    func movePatch(from: Int, to: Int) {
        guard from != to, (1...8).contains(from), (1...8).contains(to), patches[from - 1] != nil else { return }
        patches.insert(patches.remove(at: from - 1), at: to - 1)
        if (1...8).contains(pageRow) { pageRow = Cut.shifted(pageRow, from: from, to: to) }
        press("patches", "move", from, to)
    }

    /// A patch being dragged on either rail, so both move together: its row, how far the finger has gone, and the
    /// rows' pitch, top to top.
    struct RailDrag: Equatable {
        var from: Int, offset: CGFloat, pitch: CGFloat
        /// The row it would land on, let go now.
        var to: Int { min(8, max(1, from + Int((offset / max(1, pitch)).rounded()))) }
    }
    var railDrag: RailDrag?

    /// A drum pad being dragged on the sampler's grid: its pad, how far the finger has gone, and the pads' pitch, left to
    /// left and top to top. Pads count from the bottom left, four a row.
    struct PadDrag: Equatable {
        var from: Int, offset: CGSize, pitch: CGSize
        /// The pad it would swap with, let go now.
        var to: Int {
            let r = (from - 1) / 4 - Int((offset.height / max(1, pitch.height)).rounded())
            let c = (from - 1) % 4 + Int((offset.width / max(1, pitch.width)).rounded())
            return min(3, max(0, r)) * 4 + min(3, max(0, c)) + 1
        }
        /// Where pad `t` sits from pad `from`, in points.
        func gap(_ t: Int) -> CGSize {
            CGSize(width: CGFloat((t - 1) % 4 - (from - 1) % 4) * pitch.width,
                   height: CGFloat((from - 1) / 4 - (t - 1) / 4) * pitch.height)
        }
    }
    var padDrag: PadDrag?

    /// Two pads of the kit on show swapped (Brendan, 2026-11-30: held and dragged on the drum screen): the Organelle
    /// swaps their files and everything every song and preset holds of them (u_song's R.kit_move). The names swap
    /// now; the rest comes back from the rig.
    func movePad(from: Int, to: Int) {
        guard from != to, (1...16).contains(from), (1...16).contains(to), !kit.isEmpty else { return }
        padNames.swapAt(from - 1, to - 1)
        press("songs", "kit-move", kit, from, to)
    }

    /// A one-time press: sent until the Organelle says it heard. UDP can drop it, and a press lost on stage is a
    /// press that didn't happen. u_once lets each through only once, so one whose answer was lost isn't doubled.
    func press(_ words: Any...) {
        once(words)
    }

    /// A press on the piano roll, which shows its own edit at once: till the Organelle has heard every one, the
    /// roll it sends is from before them, and doesn't move what's drawn (Brendan, 2026-12-04: a tapped note
    /// flickered, or went).
    func rollPress(_ words: Any...) {
        rollWaiting.insert(once(words))
    }

    @discardableResult
    private func once(_ words: [Any]) -> Int {
        seq = seq >= 16_000_000 ? 1 : seq + 1
        let message: [OSCValue] = [.text("once"), .number(Float(seq))] + values(words)
        waiting[seq] = (message, 0)
        link.send(message)
        return seq
    }

    private func resend() {
        for (id, entry) in waiting {
            if entry.tries >= Self.maxTries {
                waiting[id] = nil
                rollWaiting.remove(id)
                unheard = true
            } else {
                waiting[id] = (entry.message, entry.tries + 1)
                link.send(entry.message)
            }
        }
    }

    /// A patch's control moved: through u_perform, so it can be taken into play.
    func control(_ dest: String, _ arg: String, _ value: Double) {
        send("perform", "ctl", pageRow, dest, arg, value)
    }

    /// A number of the drum page's state, at a place StateAt.swift names; and a track's, 1 the first, of a field
    /// that holds one a track.
    func drum(_ at: Int) -> Double { at < drumRaw.count ? drumRaw[at] : 0 }
    /// A pad's name, 1 the first, or nothing where the kit has no sample on it (Brendan, 2026-12-04).
    func padName(_ track: Int) -> String {
        padNames.indices.contains(track - 1) ? padNames[track - 1] : ""
    }
    func drum(_ at: Int, track: Int) -> Double {
        let i = at + track - 1
        return i < drumRaw.count ? drumRaw[i] : 0
    }

    private func heard(_ path: String, _ a: [OSCValue]) {
        switch path {
        case "/cutit/hb":
            if a.count >= 2 { testMode = a[1].number == 1 }
        case "/cutit/synth":
            if let v = a.first?.text, !v.isEmpty { synth = v }
        case "/cutit/ack":
            if a.first?.text == "result" { verdictsHeard += 1 }
        case "/cutit/once":
            // Only a press still being sent: an answer to someone else's says nothing of ours.
            if let id = a.first?.number, waiting.removeValue(forKey: id) != nil { unheard = false }
            if let id = a.first?.number { rollWaiting.remove(id) }
        case "/cutit/here":
            guard a.count >= 2 else { return }
            gridStep = a[0].number
            melodyStep = a[1].number
            if a.count >= 3 { rollStep = a[2].number }
        case "/cutit/notes":
            guard a.count >= NotesAt.count else { return }
            if !holding {
                loop = max(1, a[NotesAt.loop].number)
                tonic = a[NotesAt.tonic].number
                scale = Set((0..<7).map { a[NotesAt.scale + $0].number % 12 })
                notes = (0..<32).map { a[NotesAt.note + $0].number }
                codes = (0..<32).map { a[NotesAt.code + $0].number }
            }
            // The piano roll's notes, as many as it says, after the rest.
            guard !rollHolding, rollWaiting.isEmpty else { return }
            rollLast = max(1, a[NotesAt.lastN].number)
            rollUndos = a[NotesAt.rollUndos].number
            rollRedos = a[NotesAt.rollRedos].number
            let k = min(a[NotesAt.rollCount].number, (a.count - NotesAt.roll) / NotesAt.Roll.width)
            roll = (0..<max(0, k)).map { i in
                let b = NotesAt.roll + i * NotesAt.Roll.width
                return RollNote(step: a[b + NotesAt.Roll.step].number, pitch: a[b + NotesAt.Roll.pitch].number,
                                length: a[b + NotesAt.Roll.length].number, velocity: a[b + NotesAt.Roll.velocity].number)
            }
        case "/cutit/melody":
            guard a.count >= MelodyAt.count else { return }
            chordCount = a[MelodyAt.chords].number
            chordLock = a[MelodyAt.chordLock].number
            smooth = a[MelodyAt.smooth].number
            tension = a[MelodyAt.tension].number
            home = a[MelodyAt.home].number
            span = a[MelodyAt.span].number
            sounding = a[MelodyAt.sounding].number
            onChords = a[MelodyAt.onH].number == 1
            onMelody = a[MelodyAt.onM].number == 1
            key = a[MelodyAt.key].number
            mode = a[MelodyAt.mode].number
            total = max(1, a[MelodyAt.total].number)
            last = max(1, a[MelodyAt.last].number)
            melodyValues["lock"] = a[MelodyAt.lock].number
            melodyValues["fit"] = a[MelodyAt.fit].number
            melodyValues["leap"] = a[MelodyAt.leap].number
            melodyValues["notes"] = a[MelodyAt.notes].number
            melodyValues["length"] = a[MelodyAt.length].number
            melodyValues["echo"] = a[MelodyAt.echo].number
            melodyValues["loop"] = a[MelodyAt.loop].number
            melodyValues["range"] = a[MelodyAt.range].number
            style = a[MelodyAt.style].number
            bass = a[MelodyAt.bass].number
            melodyValues["arrive"] = a[MelodyAt.arrive].number
            melodyValues["octave"] = a[MelodyAt.octave].number
            if !holding {
                for i in 0..<8 {
                    let b = MelodyAt.slot + i * MelodyAt.Slot.width
                    chords[i].name = a[b + MelodyAt.Slot.name].text
                    chords[i].spell = a[b + MelodyAt.Slot.spell].text
                    chords[i].roman = a[b + MelodyAt.Slot.roman].text
                    chords[i].start = a[b + MelodyAt.Slot.start].number
                    chords[i].pinned = a[MelodyAt.pin + i].number == 1
                }
            }
        case "/cutit/drums":
            guard a.count > DrumsAt.num else { return }
            playing = a[DrumsAt.playing].number == 1
            drumTrack = a[DrumsAt.track].number
            every = max(1, a[DrumsAt.num].number)
            drumRaw = a.map(\.value)
            // The kit of the sequencer patch on show: each of the four plays its own (Brendan, 2026-11-29).
            if a.count > DrumsAt.kit { set(\.kit, a[DrumsAt.kit].text) }
            if a.count >= DrumsAt.count {
                set(\.padNames, (0..<16).map { a[DrumsAt.names + $0].text }.map { $0 == "-" ? "" : $0 })
            }
        case "/cutit/tempo":
            if let v = a.first { tempo = v.value }
        case "/cutit/velocity":
            velocityOn = a.first?.text == "on"
        case "/cutit/patches":
            guard a.count >= PatchesAt.count else { return }
            pageName = a[PatchesAt.page].text
            pageKind = a[PatchesAt.kind].text
            if a[PatchesAt.row].number != pageRow { patchTab = false }
            pageRow = a[PatchesAt.row].number
            patches = (0..<8).map { r in
                let b = PatchesAt.patch + r * PatchesAt.Patch.width
                let name = a[b + PatchesAt.Patch.name].text
                return name == "-" ? nil : Patch(name: name, behavior: a[b + PatchesAt.Patch.behavior].text,
                                                 instrument: a[b + PatchesAt.Patch.instrument].text)
            }
            colors = (0..<8).map { a[PatchesAt.color + $0].number }
        case "/cutit/perform":
            guard a.count >= PerformAt.count else { return }
            armed = a[PerformAt.armed].number
            strips = (0..<8).map { g in
                let b = PerformAt.group + g * PerformAt.Group.width
                return Strip(
                    knob: Held(label: a[b + PerformAt.Group.knobLabel].text, row: a[b + PerformAt.Group.knobRow].number,
                               value: a[b + PerformAt.Group.knobValue].value,
                               waiting: a[b + PerformAt.Group.knobHeld].number == 1),
                    fader: Held(label: a[b + PerformAt.Group.faderLabel].text, row: a[b + PerformAt.Group.faderRow].number,
                                value: a[b + PerformAt.Group.faderValue].value,
                                waiting: a[b + PerformAt.Group.faderHeld].number == 1),
                    top: Held(label: a[b + PerformAt.Group.topLabel].text, row: a[b + PerformAt.Group.topRow].number,
                              value: a[b + PerformAt.Group.topOn].value),
                    bottom: Held(label: a[b + PerformAt.Group.bottomLabel].text, row: a[b + PerformAt.Group.bottomRow].number,
                                 value: a[b + PerformAt.Group.bottomOn].value))
            }
        case "/cutit/lists":
            lists(a)
        case "/cutit/sound":
            sound(a)
        case "/cutit/dx7":
            names(a)
        case "/cutit/kits":
            // The kit the first sampler plays, then every kit there is; which one a patch plays comes with the drum page.
            guard !a.isEmpty else { return }
            set(\.kits, a.dropFirst().map(\.text))
        default: break
        }
    }

    /// u_song's whole lists: the setlists, the one chosen's entries, every song, the song loaded's sections, and how many
    /// edits undo and redo have.
    private func lists(_ a: [OSCValue]) {
        var at = 0
        func next() -> OSCValue { defer { at += 1 }; return at < a.count ? a[at] : .number(0) }
        set(\.setChosen, next().number)
        let nsets = next().number
        set(\.sets, (0..<max(0, nsets)).map { _ in next().text })
        set(\.entrySelected, next().number)
        let nent = next().number
        set(\.setEntries, Self.keyed((0..<max(0, nent)).map { i in
            Self.song(i, next().text, next().text)
        }))
        set(\.songSelected, next().number)
        let nsongs = next().number
        set(\.allSongs, Self.keyed((0..<max(0, nsongs)).map { i in
            Self.song(i, next().text, next().text)
        }))
        set(\.songName, next().text)
        set(\.unsaved, next().number == 1)
        set(\.sectionPlaying, next().number)
        set(\.sectionQueued, next().number)
        set(\.sectionSelected, next().number)
        let nsec = next().number
        var lengths: [Int] = []
        var keeps: [[Int]] = []
        let secs = (0..<max(0, nsec)).map { i in
            let name = next().text
            let len = next().number
            lengths.append(len)
            let row = Row(id: i + 1, name: name, words: len == 0 ? "loop" : String(len), unsaved: next().number == 1)
            keeps.append((0..<8).map { _ in next().number })
            return row
        }
        set(\.sections, Self.keyed(secs))
        set(\.sectionLengths, lengths)
        set(\.sectionKeeps, keeps)
        set(\.canUndo, next().number > 0)
        set(\.canRedo, next().number > 0)
        // None from a patch older than them: -1, each played as it is.
        set(\.sectionSettings, (0..<6).map { _ in at < a.count ? next().number : -1 })
    }

    /// A song's row: its name and words, unsaved when its words say so.
    private static func song(_ i: Int, _ name: String, _ words: String) -> Row {
        Row(id: i + 1, name: name, words: words, unsaved: words.split(separator: " ").contains("unsaved"))
    }

    /// The patch preset the patch on show came from and those it can take, other behaviors' on its instrument, its
    /// instrument preset and those, its behavior preset and those, and its instrument's parameters (u_sound's
    /// R.phone).
    private func sound(_ a: [OSCValue]) {
        var at = 0
        func next() -> OSCValue { defer { at += 1 }; return at < a.count ? a[at] : .number(0) }
        func name() -> String? { let t = next().text; return t == "-" ? nil : t }
        func presets() -> [Preset] {
            (0..<max(0, next().number)).map { _ in
                let n = next().text
                return Preset(name: n, parent: name())
            }
        }
        songPatch = name()
        songPatches = presets()
        otherPatches = (0..<max(0, next().number)).map { _ in
            let name = next().text
            return Other(name: name, behavior: next().text)
        }
        inst = name()
        insts = presets()
        bhvr = name()
        bhvrs = presets()
        let n = next().number
        params = (0..<max(0, n)).map { _ in
            let name = next().text
            return Param(name: name, value: next().value)
        }
        let k = next().number
        if k >= 5 + Lists.voiceParams.count {
            let v = Voice(banks: next().number, bank: next().number, number: next().number, edited: next().number == 1,
                          name: next().text, d: (0..<Lists.voiceParams.count).map { _ in next().number })
            if Date().timeIntervalSince(editedAt) > 0.6 || voice?.bank != v.bank || voice?.number != v.number {
                set(\.voice, v)
            }
            askNames()
        } else {
            set(\.voice, nil)
        }
    }

    /// dx7 <bank> <its short name> <name> <family> ...: a bank's voices, as the library was asked for them.
    private func names(_ a: [OSCValue]) {
        guard a.count >= 2 else { return }
        let b = a[0].number
        let voices = stride(from: 2, to: a.count - 1, by: 2).map { Named(name: a[$0].text, family: a[$0 + 1].number) }
        banks[b] = Bank(tag: a[1].text, voices: voices)
    }

    /// The banks not yet heard of, asked for again every 2 s until each answers.
    private func askNames() {
        guard let v = voice, v.banks > 0 else { return }
        for b in 1...v.banks where banks[b] == nil {
            if let t = askedNames[b], Date().timeIntervalSince(t) < 2 { continue }
            askedNames[b] = Date()
            send("sound", "names", b)
        }
    }

    /// A setting of the fm patch's voice moved, Lists.voiceParams' place `i` to `value`, 0 to its top: shown at once,
    /// and through u_perform as the instrument's other controls go, so it can be taken into play.
    func edit(_ i: Int, _ value: Int) {
        guard var v = voice, Lists.voiceParams.indices.contains(i) else { return }
        let top = Lists.voiceTops[i]
        let n = max(0, min(top, value))
        guard v.d[i] != n else { return }
        v.d[i] = n
        v.edited = true
        voice = v
        editedAt = Date()
        control("instrument", Lists.voiceParams[i], Double(n) / Double(top))
    }

    /// While a finger holds something, what the Organelle says doesn't move it.
    var holding = false

    /// A verdict on the line check's step on show: logged on the Organelle as `info phone linecheck-<n>-<verdict>`,
    /// then on to the next step.
    func verdict(_ v: String) {
        guard checkAt < lineCheck.steps.count else { return }
        let n = lineCheck.steps[checkAt].id
        press("result", "\(lineCheck.name)-\(n)-\(v)")
        verdicts[n] = v
        lastVerdict = v
        checkAt = min(checkAt + 1, lineCheck.steps.count - 1)
    }
}

// MARK: - what a patch can be

/// u_patches.lua's rules for a patch's behavior and instrument, from what Lists.swift mirrors, for the patch's screen
/// and a patch not made yet alike; the Lua checks what it's sent again. The patch on `row` doesn't count against
/// itself, so a patch can stay what it is.
extension Cut {
    /// Whether a behavior has room for another patch.
    func hasRoom(_ b: String, besides row: Int = 0) -> Bool {
        guard let most = Lists.room[b] else { return true }
        return patches.enumerated().filter { i, v in i + 1 != row && v?.behavior == b }.count < most
    }

    /// A behavior's name on screen: sequencer (samples) and sequencer (notes) for the two sequencers.
    static func shown(_ b: String) -> String { Lists.shown[b] ?? b }

    /// Whether a behavior plays on an instrument.
    static func plays(_ b: String, _ m: String) -> Bool { Lists.plays[b]?.contains(m) ?? false }

    /// Whether another patch is on an instrument.
    func taken(_ m: String, besides row: Int = 0) -> Bool {
        patches.enumerated().contains { i, v in i + 1 != row && v?.instrument == m }
    }

    /// Hardware is one patch's: a second patch on it asks first.
    func asks(_ m: String, besides row: Int = 0) -> Bool { Lists.hardware.contains(m) && taken(m, besides: row) }
}
