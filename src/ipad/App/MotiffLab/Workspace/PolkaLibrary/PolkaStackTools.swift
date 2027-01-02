import SwiftUI

/// What is done with the whole stack, at the end of its heading under a piece's title and in the library (canvas SP-02, SP-03): «•••» with
/// what it has to do with the playlists (PolkaStackPlaylists), and «Очистить». A stack cleared, or taken from a playlist, has its way back
/// in the place of «Очистить» (`LibraryStack.back`).
struct PolkaStackTools: View {
    @ObservedObject var stack: LibraryStack
    let library: LibraryModel
    let text: UIText
    /// What was not done, in words, and whether it is told as the menu goes; nil: the change was made.
    let tell: (_ words: String?, _ closing: Bool) -> Void

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            PolkaRowMenu(name: text["polkaLibrary.playlists"], of: text["polkaStack.title"], iconSize: PolkaMeasure.iconLarge, quiet: true) { close in
                PolkaStackPlaylists(stack: stack, library: library, text: text, tell: tell, close: close)
            }
            if let back = stack.back {
                Button(text[back.cleared ? "polkaStack.bringBack" : "polkaStack.undo"]) { takeBack(back) }.buttonStyle(Self.quiet)
            }
            // On a stack just cleared there may be what another iPad put since.
            if !stack.rows.isEmpty, stack.back?.cleared != false {
                Button(text["polkaStack.clear"], action: clear).buttonStyle(Self.quiet)
            }
        }
        .polkaMenuCard()
    }

    private static let quiet = PolkaButtonStyle(kind: .quiet, place: .panel, sides: PolkaSpace.sm)

    private func clear() {
        let edit = stack.clear()
        if case .done = edit { UIAccessibility.post(notification: .announcement, argument: text["polkaStack.empty"]) }
        tell(edit == .failed ? text["polkaStack.failed"] : nil, false)
    }

    private func takeBack(_ step: StackStep) {
        Task {
            let done = await stack.undo(step)
            tell(done ? nil : text["polkaStack.failed"], false)
        }
    }
}
