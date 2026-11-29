import SwiftUI

/// Whether each voice's knobs reset as each section starts (Brendan, 2026-11-28: "per voice, per section", and one
/// setting for them all; this grid, from three drafts). A row a section, a column a voice, a cell lit in its voice's
/// color where its knobs reset, dark where they're kept. "all" sets every voice in every section, with a dash when
/// they differ. A cell sends sections tweaks <section> <row> <0 to reset, 1 to keep>, and "all" 0 0 for every one
/// (u_song's R.set_keeps).
struct ResetsGrid: View {
    @Environment(Cut.self) private var cut

    private let label: CGFloat = 96
    private let gap: CGFloat = 6
    private let widest: CGFloat = 580

    /// The rows with a voice, as the rails show them.
    private var rows: [Int] { (1...8).filter { cut.voices[$0 - 1] != nil } }

    private var cell: CGFloat {
        let n = CGFloat(max(1, rows.count))
        return min(76, ((widest - 32 - label - gap * n) / n).rounded(.down))
    }

    private func resets(_ section: Int, _ row: Int) -> Bool {
        let k = cut.sectionKeeps
        return k.indices.contains(section - 1) && k[section - 1].indices.contains(row - 1)
            ? k[section - 1][row - 1] == 0 : true
    }

    /// Every cell shown reset (true), none (false), or some (nil).
    private var all: Bool? {
        let cells = cut.sections.flatMap { s in rows.map { resets(s.id, $0) } }
        if cells.allSatisfy({ $0 }) { return true }
        if cells.allSatisfy({ !$0 }) { return false }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("reset knob positions").font(.system(size: 15, weight: .semibold))
                Spacer()
                Button { Tick.down(); cut.resetsOpen = false } label: {
                    Text("done").font(.system(size: 15)).padding(.horizontal, 16).frame(height: 34)
                        .background(Theme.field, in: .rect(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: gap) {
                Button { Tick.down(); cut.press("sections", "tweaks", 0, 0, all == true ? 1 : 0) } label: {
                    HStack(spacing: 8) {
                        Check(state: all)
                        Text("all").font(.system(size: 13))
                    }
                    .frame(width: label, height: 34, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                ForEach(rows, id: \.self) { r in
                    Text(cut.voices[r - 1]?.shown ?? "").font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.voice(r)).lineLimit(1).minimumScaleFactor(0.7)
                        .frame(width: cell)
                }
            }
            ScrollView {
                VStack(spacing: gap) {
                    ForEach(cut.sections) { s in
                        HStack(spacing: gap) {
                            HStack(spacing: 0) {
                                Text("\(s.id)").foregroundStyle(Theme.dim).frame(width: 18, alignment: .leading)
                                Text(s.name).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .font(.system(size: 13))
                            .frame(width: label, alignment: .leading)
                            ForEach(rows, id: \.self) { r in cellButton(s.id, r) }
                        }
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(CGFloat(max(1, cut.sections.count)) * (40 + gap) - gap, 232))
        }
        .foregroundStyle(.white)
        .padding(EdgeInsets(top: 14, leading: 16, bottom: 18, trailing: 16))
        .frame(width: label + CGFloat(rows.count) * (cell + gap) + 32)
        .background(Color(white: 0.11), in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.white.opacity(0.3), lineWidth: 1))
    }

    private func cellButton(_ section: Int, _ r: Int) -> some View {
        let on = resets(section, r)
        return Button { Tick.down(); cut.press("sections", "tweaks", section, r, on ? 1 : 0) } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 6).fill(on ? Theme.voice(r) : Theme.voice(r).opacity(0.24))
                if on {
                    Image(systemName: "arrow.counterclockwise").font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.black)
                }
            }
            .frame(width: cell, height: 40)
        }
        .buttonStyle(.plain)
    }
}

/// A checkbox, the Mac's: checked, clear, or a dash where what it stands for is mixed (nil).
struct Check: View {
    let state: Bool?

    var body: some View {
        ZStack {
            if state == false {
                RoundedRectangle(cornerRadius: 5).strokeBorder(Color.white.opacity(0.4), lineWidth: 1.5)
            } else {
                RoundedRectangle(cornerRadius: 5).fill(Theme.teal)
                Image(systemName: state == true ? "checkmark" : "minus").font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(.black)
            }
        }
        .frame(width: 20, height: 20)
    }
}
