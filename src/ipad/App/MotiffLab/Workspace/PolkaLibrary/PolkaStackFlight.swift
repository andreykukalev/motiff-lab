import SwiftUI

/// A piece on its way between the stack and «Недавние» of the list under a piece's title (kit `motion.stack`; canvas SP-02): its row is
/// drawn over both from where it stood to where it stands now, and the row at its end waits unseen until then.
@MainActor
final class PolkaStackFlight: ObservableObject {
    struct Way: Equatable, Identifiable {
        let id = UUID()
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
    /// «Недавние» whole, as they are scrolled, and the part of them that is seen.
    var others = CGRect.zero { didSet { aim() } }
    var window = CGRect.zero { didSet { aim() } }
    /// How far down «Недавние» the piece goes, until its row there calls it: one out of sight does not.
    private var share: CGFloat?

    /// The piece leaves its row: to the stack, or to «Недавние».
    func begin(_ entry: LibraryEntry, toStack: Bool) {
        share = nil
        way = places[entry.url].map { Way(entry: entry, toStack: toStack, place: $0) }
    }

    /// The piece is to go among the others, as far down them as `share` says; out of sight, to the edge it is past.
    func leaves(to share: CGFloat) {
        self.share = share
    }

    /// Its row is drawn where it stood: only from now on does a new place move it.
    func takesOff() {
        aim()
    }

    func end() {
        (way, share) = (nil, nil)
    }

    private func aim() {
        guard let share, let way, !way.toStack, !window.isEmpty else { return }
        let lowest = max(window.maxY - way.place.height, window.minY)
        goes(to: CGRect(origin: CGPoint(x: way.place.minX, y: min(max(others.minY + share * others.height, window.minY), lowest)), size: way.place.size))
    }

    private func goes(to place: CGRect) {
        guard way?.place != place else { return }
        withAnimation(Self.move) { way?.place = place }
    }

    /// Where a row stands now; the one a piece flies to calls it there, and a row on its way out or out of sight does not.
    func stands(_ entry: LibraryEntry, onStack: Bool, at place: CGRect) {
        places[entry.url] = place
        guard let way, way.entry.url == entry.url, way.toStack == onStack, onStack || window.isEmpty || window.intersects(place) else { return }
        share = nil
        goes(to: place)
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
                    .onAppear(perform: flight.takesOff)
                    .id(way.id)
            }
        }
        .coordinateSpace(.named(PolkaStackFlight.space))
        // It lands even where its row is out of sight.
        .task(id: flight.way?.id) {
            guard flight.way != nil, (try? await Task.sleep(for: .seconds(PolkaMotion.stack))) != nil else { return }
            flight.end()
        }
    }
}
