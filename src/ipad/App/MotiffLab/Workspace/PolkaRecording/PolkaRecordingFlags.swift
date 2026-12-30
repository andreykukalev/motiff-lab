import SwiftUI

/// The flags of the saved segments and marks over a row of the wave (canvas B-148; ZV-01): each where its start is in this row, a
/// `pencil` line down the bars (`PolkaRecordingFlagLines`) with its name in the musician's hand over it. A touch of a flag is a touch of
/// its row in the list: a segment goes round, a mark takes the sound to its point. An entry with no name has the kit's flag for a mark and
/// its loop for a segment, and a named mark has the flag before its name. The rows stand as far apart whatever is over them: the names
/// are on one line, each no longer than up to the next (`places`; E-recsaved-13), and a cut one is whole for VoiceOver. Each is an
/// element of its own for VoiceOver, before the row's one.
struct PolkaRecordingFlags: View {
    /// Over the bars, the foot of the names' touch targets.
    private static let foot = PolkaSpace.md

    @ObservedObject var session: PolkaRecordingSession
    let rows: RecordingWaveRows
    let row: Int

    /// The saved segments and marks that start in a row, in the recording's order.
    static func entries(of session: PolkaRecordingSession, in row: Int, of rows: RecordingWaveRows) -> [RecordingWorkAnswer.Segment] {
        session.entries.filter { rows.holds($0.startMs, in: row) }
    }

    /// Where each name stands along a row `width` wide, given where the entries start, in order: at its start, or a touch target past
    /// the one before, up to the next.
    static func places(_ starts: [Double], width: Double) -> [Range<Double>] {
        let least = Double(PolkaSize.touchMin)
        var from: [Double] = []
        for start in starts { from.append(max(min(start, width - least), (from.last ?? -.infinity) + least)) }
        return from.indices.map { index in
            from[index]..<max(index + 1 < from.count ? from[index + 1] : width, from[index] + least)
        }
    }

    var body: some View {
        let entries = Self.entries(of: session, in: row, of: rows)
        let places = Self.places(entries.map { rows.x(of: $0.startMs, in: row) }, width: rows.width)
        ZStack(alignment: .topLeading) {
            ForEach(Array(zip(entries, places)), id: \.0.id) { entry, place in
                name(entry)
                    .frame(maxWidth: place.upperBound - place.lowerBound, alignment: .leading)
                    .offset(x: place.lowerBound, y: -Self.foot - PolkaSize.touchMin)
            }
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
            .frame(height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle())
        // One line in the room over a row, which does not grow.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .polkaUnavailable(session.soundWaits)
        .accessibilityLabel(session.touchWords(of: entry))
        .accessibilityIdentifier("ml-recording-flag")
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
