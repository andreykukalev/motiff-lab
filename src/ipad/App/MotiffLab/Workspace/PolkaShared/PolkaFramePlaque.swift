import SwiftUI

/// What a screen lays at the notes' top right corner with the notes lower while it is there (canvas TL-02): the frame gives it its place and its room
/// (PolkaPieceFrame), the screen what it shows (PolkaTakePlaque).
struct PolkaFramePlaque {
    /// How far it stands from what is over it and from what is under it.
    static let gap = PolkaSpace.sm
    /// What the notes leave it.
    static let room = PolkaSize.recordPlaque + gap * 2

    let view: AnyView

    init(_ view: some View) { self.view = AnyView(view) }
}
