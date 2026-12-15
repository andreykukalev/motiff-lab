import SwiftUI

extension LibraryView {
    /// The app's root: the library; in a Debug build launched with `-ml-polka`, the piece screen of «Полка» in its place
    /// (PolkaPieceEntry), until version 2.0 makes it the app's.
    @ViewBuilder static var root: some View {
        #if DEBUG
        if PolkaPieceEntry<LibraryView>.requested {
            PolkaPieceEntry { LibraryView() }
        } else {
            LibraryView()
        }
        #else
        LibraryView()
        #endif
    }
}

#if DEBUG

/// The way into the piece screen of the kit «Полка» while the old interface is the app's (version 2.0, stage 1): a Debug
/// build launched with `-ml-polka` opens (LibraryView.root) the piece opened last, as the library keeps it, or else Für Elise, the starter
/// piece, on the new screen in place of the library; `-ml-polka-panel` opens a sample panel over it, for the pictures of
/// the panel's place (tests/ipad/MotiffLabScreens/PolkaPieceUITests.swift). «Библиотека» leaves it for the app's library.
struct PolkaPieceEntry<Library: View>: View {
    static var requested: Bool { ProcessInfo.processInfo.arguments.contains("-ml-polka") }
    private static var samplePanel: String? {
        ProcessInfo.processInfo.arguments.contains("-ml-polka-panel") ? "Панель" : nil
    }

    @ViewBuilder let library: () -> Library
    @StateObject private var pieces = LibraryModel(language: AppLanguage.current)
    @State private var failed = false
    @State private var left = false

    var body: some View {
        if left {
            library()
        } else if let piece = pieces.piece {
            PolkaPieceScreen(piece: piece, panel: Self.samplePanel) { left = true }
                .id(piece.id)
        } else {
            Group {
                if failed {
                    Text(UIText.current["polkaPiece.notOpened"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                } else {
                    PolkaColor.paper
                }
            }
            .task { await open() }
        }
    }

    /// The piece opened last when it is notes (not a PDF alone or a recording), else the starter piece.
    private func open() async {
        // The walk's `-ml-screens-reset` clears the library first, as the app's library does as it appears.
        if ScreensHook.active { _ = ScreensHook.start() }
        await pieces.reload()
        if await pieces.reopenLast(), let piece = pieces.piece, !piece.isDocument, piece.recording == nil { return }
        if let example = StarterPieces.example { await pieces.openStarter(example) }
        failed = pieces.piece == nil
    }
}
#endif
