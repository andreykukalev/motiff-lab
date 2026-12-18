import SwiftUI

/// The flags of the saved segments and marks over a row of the wave (canvas B-148: a `pencil` line down the row where
/// a segment starts, its name in the musician's hand over it; Andrei's answer 1: a mark stands at its point the same
/// way): each where its start is in this row. A touch of a flag is a touch of its row in «Отрезки»: a segment goes
/// round, a mark takes the sound to its point. A name is the musician's writing, so it is in their hand; an entry with
/// no name has the kit's flag for a mark and its loop for a segment, and a named mark has the flag before its name.
/// Past the row's middle a name is written to the left of its line, so the row's end never cuts it. The names stand in
/// lanes over the row, a name that would meet one before it a lane higher (`PolkaRecordingFlagLanes`), and the lowest
/// lane over the cursor's knob, so no name covers another or the knob (E-recsaved-13). The flags take the room between
/// two rows and as much more over it as their lanes need. Each is an element of its own for VoiceOver, before the row's
/// one. The lines over the row's bars are the row's (`PolkaRecordingFlagLines`).
struct PolkaRecordingFlags: View {
    /// How tall a lane is: the least touch zone.
    static let rise = PolkaSize.touchMin
    /// The room under the lowest lane: the cursor's knob stands this high over the bars at most (PolkaWaveCursor: its
    /// line reaches `PolkaSpace.lg` over them, the knob on its top), and a name stands clear of it.
    static let clearance = PolkaSpace.lg + PolkaMeasure.playheadKnob / 2 + PolkaSpace.xs

    @ObservedObject var session: PolkaRecordingSession
    let rows: RecordingWaveRows
    let row: Int

    /// The saved segments and marks that start in a row, in the recording's order.
    static func entries(of session: PolkaRecordingSession, in row: Int, of rows: RecordingWaveRows) -> [RecordingWorkAnswer.Segment] {
        session.entries.filter { rows.holds($0.startMs, in: row) }
    }

    var body: some View {
        let entries = Self.entries(of: session, in: row, of: rows)
        if !entries.isEmpty {
            PolkaRecordingFlagLanes(anchors: entries.map { entry in
                let at = rows.x(of: entry.startMs, in: row)
                return PolkaRecordingFlagLanes.Anchor(x: at, leftwards: at > rows.width / 2)
            }) {
                ForEach(entries) { _ in
                    Rectangle().fill(PolkaColor.pencil).allowsHitTesting(false).accessibilityHidden(true)
                }
                ForEach(entries) { entry in name(entry) }
            }
            // The lowest lane and the room under it stand in the room between two rows; only more goes over it.
            .padding(.top, -PolkaMeasure.waveRowGap)
        }
    }

    private func name(_ entry: RecordingWorkAnswer.Segment) -> some View {
        Button { session.open(entry) } label: {
            HStack(spacing: PolkaSpace.xs) {
                if entry.isMark || entry.name == nil {
                    PolkaIcon(entry.isMark ? .flag : .loop, size: PolkaMeasure.iconSmall)
                }
                if let name = entry.name {
                    Text(name).polkaText(PolkaType.handMark).lineLimit(1)
                }
            }
            .foregroundStyle(PolkaColor.pencil)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minWidth: PolkaSize.touchMin)
            .frame(height: Self.rise)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper))
        // On the paper, so the line of a name a lane higher goes behind this one, never through its letters.
        .background(PolkaColor.paper, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
        .polkaUnavailable(session.soundWaits)
        .accessibilityLabel(session.touchWords(of: entry))
        .accessibilityIdentifier("ml-recording-flag")
        .fixedSize()
    }
}

/// The flags' names of a row in lanes (B-148; the stage 2 screens check, B1): each at its line, to its right or, past
/// the row's middle, to its left; a name that would meet one already in a lane goes a lane higher, the lowest lane
/// `PolkaRecordingFlags.clearance` over the bottom. A name's line goes from under it down to the bottom, behind the
/// names. Its subviews are the lines, then the names, one each for each anchor, in the anchors' order.
struct PolkaRecordingFlagLanes: Layout {
    /// Where a flag's line stands in the row, and whether its name is written to the left of it.
    struct Anchor: Equatable {
        let x: Double
        let leftwards: Bool
    }

    let anchors: [Anchor]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let count = (lanes(subviews).max() ?? -1) + 1
        return CGSize(width: proposal.width ?? 0, height: PolkaRecordingFlags.rise * CGFloat(count) + PolkaRecordingFlags.clearance)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // Lines and names, one each for each anchor (the type's contract); anything else is not laid out.
        guard subviews.count == anchors.count * 2 else { return }
        let laid = lanes(subviews)
        for (index, anchor) in anchors.enumerated() {
            let x = bounds.minX + anchor.x
            let foot = bounds.maxY - PolkaRecordingFlags.clearance - PolkaRecordingFlags.rise * CGFloat(laid[index])
            let name = subviews[anchors.count + index]
            name.place(at: CGPoint(x: x, y: foot), anchor: anchor.leftwards ? .bottomTrailing : .bottomLeading,
                       proposal: ProposedViewSize(name.sizeThatFits(.unspecified)))
            subviews[index].place(at: CGPoint(x: x, y: foot), anchor: .top,
                                  proposal: ProposedViewSize(width: PolkaMeasure.placeEdge, height: bounds.maxY - foot))
        }
    }

    /// Each name's lane, by the names' widths.
    private func lanes(_ subviews: Subviews) -> [Int] {
        guard subviews.count == anchors.count * 2 else { return anchors.map { _ in 0 } }
        let spans = anchors.enumerated().map { index, anchor in
            let width = Double(subviews[anchors.count + index].sizeThatFits(.unspecified).width)
            return anchor.leftwards ? (anchor.x - width)...anchor.x : anchor.x...(anchor.x + width)
        }
        return Self.lanes(of: spans, gap: Double(PolkaSpace.xs))
    }

    /// The lane of each stretch along a row, in their order: the lowest in which it stays `gap` clear of every stretch
    /// already there (E-recsaved-13).
    static func lanes(of spans: [ClosedRange<Double>], gap: Double) -> [Int] {
        var taken: [[ClosedRange<Double>]] = []
        return spans.map { span in
            let clear = { (other: ClosedRange<Double>) in other.upperBound + gap <= span.lowerBound || span.upperBound + gap <= other.lowerBound }
            let lane = taken.firstIndex { $0.allSatisfy(clear) } ?? taken.count
            if lane == taken.count { taken.append([]) }
            taken[lane].append(span)
            return lane
        }
    }
}

/// The flags' lines down a row's bars, each where its entry starts (B-148), under the names' lines over the row
/// (PolkaRecordingFlags). Only drawn.
struct PolkaRecordingFlagLines: View {
    @ObservedObject var session: PolkaRecordingSession
    let rows: RecordingWaveRows
    let row: Int
    let height: CGFloat

    var body: some View {
        ForEach(PolkaRecordingFlags.entries(of: session, in: row, of: rows)) { entry in
            Rectangle().fill(PolkaColor.pencil)
                .frame(width: PolkaMeasure.placeEdge, height: height)
                .offset(x: rows.x(of: entry.startMs, in: row) - PolkaMeasure.placeEdge / 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
