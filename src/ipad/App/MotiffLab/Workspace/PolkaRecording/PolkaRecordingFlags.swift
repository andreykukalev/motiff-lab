import SwiftUI

/// The flags of the saved segments and marks over a row of the wave (canvas B-148: a `pencil` line down the row where
/// a segment starts, its name in the musician's hand over it; Andrei's answer 1: a mark stands at its point the same
/// way): each where its start is in this row. A touch of a flag is a touch of its row in «Отрезки»: a segment goes
/// round, a mark takes the sound to its point. A name is the musician's writing, so it is in their hand; an entry with
/// no name has the kit's flag for a mark and its loop for a segment, and a named mark has the flag before its name.
/// Past the row's middle a name is written to the left of its line, so the row's end never cuts it. A flag stands in
/// the room between two rows and no higher (`rise`), so it never lies over the times written under the row before.
/// Each is an element of its own for VoiceOver, beside the row's one.
struct PolkaRecordingFlags: View {
    /// How far over its row a flag's touch zone stands, and how tall it is: the least touch zone, which the room
    /// between two rows (`PolkaMeasure.waveRowGap`) holds whole.
    static let rise = PolkaSize.touchMin

    @ObservedObject var session: PolkaRecordingSession
    let rows: RecordingWaveRows
    let row: Int
    /// The height of the row's bars, which a flag's line goes down.
    let height: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(session.entries.filter { rows.holds($0.startMs, in: row) }) { entry in
                flag(entry)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func flag(_ entry: RecordingWorkAnswer.Segment) -> some View {
        let at = rows.x(of: entry.startMs, in: row)
        let leftwards = at > rows.width / 2
        Rectangle().fill(PolkaColor.pencil)
            .frame(width: PolkaMeasure.placeEdge, height: height + PolkaSpace.md)
            .offset(x: at - PolkaMeasure.placeEdge / 2, y: -PolkaSpace.md)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
            .frame(minWidth: PolkaSize.touchMin, alignment: leftwards ? .trailing : .leading)
            .frame(height: Self.rise)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper))
        .polkaUnavailable(session.soundWaits)
        .accessibilityLabel(session.touchWords(of: entry))
        .accessibilityIdentifier("ml-recording-flag")
        .fixedSize()
        .frame(width: 0, alignment: leftwards ? .trailing : .leading)
        .offset(x: at, y: -Self.rise)
    }
}
