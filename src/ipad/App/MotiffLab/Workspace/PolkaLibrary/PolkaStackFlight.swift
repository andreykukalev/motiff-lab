import SwiftUI

/// A piece on its way between the stack and «Недавние» of the list under a piece's title (kit `motion.stack`; canvas SP-02): its row is
/// drawn over both from where it stood to where it stands now, and the row at its end waits unseen until then.
@MainActor
final class PolkaStackFlight: ObservableObject {
    struct Way: Equatable {
        let entry: LibraryEntry
        let toStack: Bool
        /// Where its row is drawn now.
        fileprivate(set) var place: CGRect
    }

    /// The space of the list, which the rows' places are in.
    nonisolated static let space = "polka-stack"
    static let move = Animation.easeInOut(duration: PolkaMotion.stack)

    @Published private(set) var way: Way?
    private var places: [URL: CGRect] = [:]

    /// The piece leaves its row: to the stack, or to «Недавние».
    func begin(_ entry: LibraryEntry, toStack: Bool) {
        way = places[entry.url].map { Way(entry: entry, toStack: toStack, place: $0) }
    }

    func end() {
        way = nil
    }

    /// Where a row stands now; the one a piece flies to calls it there, and a row on its way out does not.
    func stands(_ entry: LibraryEntry, onStack: Bool, at place: CGRect) {
        places[entry.url] = place
        guard let way, way.entry.url == entry.url, way.toStack == onStack, way.place != place else { return }
        withAnimation(Self.move) { self.way?.place = place }
    }

    func carries(_ entry: LibraryEntry) -> Bool { way?.entry.url == entry.url }
}

extension View {
    /// A row a piece may fly from and to.
    func polkaStackLanding(_ flight: PolkaStackFlight, _ entry: LibraryEntry, onStack: Bool) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .named(PolkaStackFlight.space)) } action: { flight.stands(entry, onStack: onStack, at: $0) }
            .opacity(flight.carries(entry) ? 0 : 1)
    }

    /// The list a piece flies in: its row on the way, `row`, over all of it.
    func polkaStackFlight<Row: View>(_ flight: PolkaStackFlight, @ViewBuilder row: (LibraryEntry) -> Row) -> some View {
        overlay(alignment: .topLeading) {
            if let way = flight.way {
                row(way.entry)
                    .background { RoundedRectangle(cornerRadius: PolkaRadius.sm).fill(PolkaColor.raised).polkaShadow(PolkaShadow.cue) }
                    .frame(width: way.place.width, height: way.place.height)
                    .offset(x: way.place.minX, y: way.place.minY)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .coordinateSpace(.named(PolkaStackFlight.space))
        // It lands even where its row is out of sight.
        .task(id: flight.way?.entry.url) {
            guard flight.way != nil, (try? await Task.sleep(for: .seconds(PolkaMotion.stack))) != nil else { return }
            flight.end()
        }
    }
}
