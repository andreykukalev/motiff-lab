import SwiftUI

/// The notes' screen as it comes and as it comes back from behind the library or another piece: the piece it is opens again by its
/// session, a place it is asked for from a label is shown over all it stood with, and going from the app keeps where the musician is.
struct PolkaPieceComesBack: ViewModifier {
    let session: PolkaPieceSession
    let materials: PolkaPieceMaterials
    let beside: PolkaPlacesBeside
    /// They hold how the piece is opened from a label; the screen is made with the first.
    let links: PolkaLabelLinks?
    @Environment(\.isEnabled) private var enabled
    @Environment(\.scenePhase) private var phase
    @Environment(\.polkaMainNotes) private var mainNotes

    func body(content: Content) -> some View {
        content
            .onChange(of: enabled, initial: true) { _, seen in if seen { mainNotes?.reopening.notes = session } }
            .onChange(of: links?.arrival) { _, now in if let now { arrives(now) } }
            .onChange(of: phase) { _, now in session.scenePhaseChanged(now) }
    }

    private func arrives(_ now: PolkaLabelArrival) {
        materials.showNotes()
        switch now {
        case .walk(let walk):
            beside.leave(in: session)
            Task { await session.labels.arrive(at: walk) }
        case .pair(let pair):
            beside.shown = links.map { PolkaPlacesBeside.shown(pair, $0.catalogue, on: session.piece.file) }
        }
    }
}

/// Tells the size of the notes' room while they have it whole, with no panel beside them and the bars round them, for the first sheets drawn ahead (FirstSheets).
struct PolkaNotesRoom: ViewModifier {
    let isWhole: Bool
    let landscape: Bool

    private struct Room: Equatable {
        var size: CGSize?
        var landscape: Bool
    }

    func body(content: Content) -> some View {
        content.onGeometryChange(for: Room.self) { [isWhole, landscape] in Room(size: isWhole ? $0.size : nil, landscape: landscape) } action: { room in
            if let size = room.size { FirstSheets.shared.lie(in: size, landscape: room.landscape) }
        }
    }
}
