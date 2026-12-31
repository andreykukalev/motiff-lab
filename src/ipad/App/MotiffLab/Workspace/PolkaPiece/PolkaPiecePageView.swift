import Foundation

/// The view the page of notes is told («Вид страницы») for the piece screen as it stands: its shape, a panel beside the notes and sight-reading.
@MainActor
struct PolkaPiecePageView {
    let session: PolkaPieceSession
    let landscape: Bool
    /// A panel stands beside the notes.
    let beside: Bool
    let atSight: Bool

    func show() {
        session.showPageView(landscape: landscape, beside: beside, atSight: atSight)
    }

    /// The iPad turned: the page gets the view for the new shape, and the notes keep their place (the page's own `keepView`).
    func turned() {
        let state = PolkaSpeed.begin(PolkaSpeed.rotation)
        show()
        Task {
            await session.score.sendPageViewNow()
            PolkaSpeed.end(PolkaSpeed.rotation, state)
        }
    }
}
