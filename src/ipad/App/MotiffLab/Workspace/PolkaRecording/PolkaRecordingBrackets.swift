import SwiftUI

/// The bookmarks over a row of the wave (kit rules, «Закладки над волной»; canvas ZV-29, ZV-33): each a pencil bracket along its part of
/// this row, a mark at a point its one end, and where it starts its number and name in the musician's hand. A touch of the name
/// chooses the bookmark. The names stand on one line, each no longer than up to the next (`places`); a longer one is cut short, and where
/// there is no room for a word the number stands alone; whole for VoiceOver, to which each is an element of its own before the row's one.
/// The one being named has its number in the field over it (PolkaRecordingNameField).
struct PolkaRecordingBrackets: View {
    /// Over the bars, the foot of the names' touch targets.
    private static let foot = PolkaRecordMeasure.bracketRise - PolkaRecordMeasure.bracketTick
    /// The least room a name takes beside its number: a touch target.
    private static let nameLeast = PolkaSize.touchMin * 2

    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var bookmarks: PolkaRecordingBookmarks
    let rows: RecordingWaveRows
    let row: Int

    /// Where each name stands along a row `width` wide, given where the bookmarks start, in order: at its start, or a touch target past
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
        let entries = bookmarks.entries
        let starting = entries.filter { rows.holds($0.startMs, in: row) }
        let places = Self.places(starting.map { rows.x(of: $0.startMs, in: row) }, width: rows.width)
        ZStack(alignment: .topLeading) {
            brackets(entries)
                .stroke(PolkaColor.pencil, style: StrokeStyle(lineWidth: PolkaRecordMeasure.bracketLine, lineCap: .round, lineJoin: .round))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ForEach(Array(zip(starting, places)), id: \.0.id) { entry, place in
                let width = place.upperBound - place.lowerBound
                if bookmarks.naming?.id != entry.id {
                    name(entry, worded: width >= Self.nameLeast)
                        .frame(maxWidth: width, alignment: .leading)
                        .offset(x: place.lowerBound, y: -Self.foot - PolkaSize.touchMin)
                }
            }
        }
    }

    /// The brackets of the bookmarks that reach this row, each with its ends where they are in it.
    private func brackets(_ entries: [RecordingWorkAnswer.Segment]) -> Path {
        let foot = -Self.foot, top = -PolkaRecordMeasure.bracketRise
        return Path { path in
            for entry in entries {
                guard let end = entry.endMs else {
                    guard rows.holds(entry.startMs, in: row) else { continue }
                    let x = rows.x(of: entry.startMs, in: row)
                    path.move(to: CGPoint(x: x, y: top))
                    path.addLine(to: CGPoint(x: x, y: foot))
                    continue
                }
                guard entry.startMs < end, let span = rows.span(of: entry.startMs..<end, in: row) else { continue }
                let edges = rows.edges(of: entry.startMs..<end, in: row)
                path.move(to: CGPoint(x: span.lowerBound, y: edges.start == nil ? top : foot))
                path.addLine(to: CGPoint(x: span.lowerBound, y: top))
                path.addLine(to: CGPoint(x: span.upperBound, y: top))
                if edges.end != nil { path.addLine(to: CGPoint(x: span.upperBound, y: foot)) }
            }
        }
    }

    private func name(_ entry: RecordingWorkAnswer.Segment, worded: Bool) -> some View {
        let hand = PolkaType.handMark.sized(PolkaRecordMeasure.bookmark)
        return Button { bookmarks.choose(entry) } label: {
            HStack(spacing: PolkaRecordMeasure.bookmarkGap) {
                Text(String(bookmarks.number(of: entry))).polkaText(hand.bolder)
                if worded, let name = entry.name { Text(name).polkaText(hand) }
            }
            .lineLimit(1)
            .foregroundStyle(PolkaColor.pencil)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minWidth: PolkaSize.touchMin, alignment: .leading)
            .frame(height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle())
        // One line in the room over a row, which does not grow.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .polkaUnavailable(session.soundWaits)
        .accessibilityLabel(bookmarks.touchWords(of: entry))
        .polkaSelected(bookmarks.current?.id == entry.id)
        .accessibilityIdentifier("ml-recording-bookmark")
    }
}
