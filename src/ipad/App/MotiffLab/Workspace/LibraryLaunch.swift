import SwiftUI

/// The library on call (spec library-on-call, Andrei 2026-12-01): the app opens on the piece left last, under the desk
/// until it is on screen, and the library is called over the piece as a panel; a piece picked there takes the place of
/// the one on screen. Here, beside `LibraryView`, whose state it reads.
extension LibraryView {
    /// The panel over the piece, while it is open and a piece is on screen.
    var panelLayer: some View {
        LibraryPanelLayer(open: panelOpen && library.piece != nil, close: closePanel) {
            LibraryPanel(
                state: $panelState, entries: library.entries, playlists: library.shelfPlaylists, continuing: library.continuing,
                summaries: library.summaries, current: library.piece?.file, text: text
            ) { url in
                guard url.lastPathComponent != library.piece?.file?.lastPathComponent else { return closePanel() }
                replacingPiece { await library.openProject(url) }
            } all: {
                closePanel()
                library.piece = nil
            } addWays: {
                // E-first-2: the panel goes, the chooser opens over the piece, and what it makes takes the piece's place.
                AddPieceMenu(text: text) { chosen in
                    closePanel()
                    way = chosen
                } demo: {
                    openDemo()
                } more: {
                    StarterMenu(text: text) { starter in openStarter(starter) }
                }
            } close: {
                closePanel()
            }
        }
    }

    /// «Библиотека» in the piece's bar: the picture of the page as it is now is kept for «Продолжить», the panel comes, and
    /// the shelf is read again for what changed meanwhile.
    func openPanel() {
        keepPicture()
        panelOpen = true
        Task { await library.reload() }
    }

    func closePanel() {
        panelOpen = false
    }

    /// The picture of the piece on screen as it is now (spec library-on-call §3), kept on this iPad for its card.
    func keepPicture() {
        guard let file = library.piece?.file, let image = PieceRoom.picture() else { return }
        PiecePictures.keep(image, for: file.lastPathComponent, folder: file.deletingLastPathComponent())
    }

    /// The example piece, Für Elise, from the first-launch page or «Добавить пьесу»'s menu, in place of the piece on screen.
    func openDemo() {
        if let example = StarterPieces.example { openStarter(example) }
    }

    /// «Начать с классики» under a small library's pieces (v1.17): all the pieces the app carries, Für Elise first, those
    /// with a copy here marked; from `StarterShelf.quietFrom` pieces on, only «Добавить пьесу»'s menu lists them.
    var starterShelf: some View {
        StarterShelf(text: text, pieces: StarterPieces.all, added: { library.copy(of: $0) != nil }, open: openStarter)
    }

    /// A piece the app carries (v1.17, «Начать с классики»), added or its copy found, in place of the piece on screen, as
    /// the example is; one playing stops as its screen gives way (E-starter-5).
    func openStarter(_ starter: StarterPiece) {
        replacingPiece { await library.openStarter(starter) }
    }

    /// Opens a piece in place of the one on screen (from the panel or Add piece): the piece on screen goes first, as Back
    /// took it, so its screen keeps its place and saves it as it goes; the desk covers the change and the panel stays over
    /// it until the new piece is there (or the library says why it is not).
    func replacingPiece(_ open: @escaping () async -> Void) {
        Task {
            if library.piece != nil {
                covered = true
                var quiet = Transaction()
                quiet.disablesAnimations = true
                withTransaction(quiet) { library.piece = nil }
            }
            await open()
            closePanel()
            await uncover()
        }
    }

    /// The desk goes once the piece's screen has come in under it.
    func uncover() async {
        if library.piece != nil { try? await Task.sleep(for: .milliseconds(450)) }
        withAnimation(.ds("t-base")) { covered = false }
    }
}

/// The desk over the screen while the app opens on a piece or one piece takes another's place: nothing of the library or
/// of the screen coming in shows meanwhile.
struct LaunchDesk: View {
    var body: some View {
        Color.ds("desk")
            .ignoresSafeArea()
            .overlay { ProgressView() }
            .transition(.opacity)
    }
}
