import SwiftUI

/// What is done with the whole stack, at the end of its heading under a piece's title and in the library (canvas SP-02, SP-03): «•••» with
/// what it has to do with the playlists (PolkaStackPlaylists), and «Очистить». A stack cleared, or taken from a playlist, has its way back
/// in the place of «Очистить» until it changes again.
struct PolkaStackTools: View {
    @ObservedObject var stack: LibraryStack
    let library: LibraryModel
    let text: UIText
    /// The change that can be taken back here.
    @Binding var back: StackStep?
    /// What was not done, in words, and whether it is told as the menu goes; nil: the change was made.
    let tell: (_ words: String?, _ closing: Bool) -> Void

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            PolkaRowMenu(name: text["polkaLibrary.playlists"], of: text["polkaStack.title"]) { close in
                PolkaStackPlaylists(stack: stack, library: library, text: text, taken: { back = $0 }, tell: tell, close: close)
            }
            .foregroundStyle(PolkaColor.ink)
            if let back, stack.stack.ids == back.after.ids {
                Button(text[stack.rows.isEmpty ? "polkaStack.bringBack" : "polkaStack.undo"]) { takeBack(back) }.buttonStyle(Self.quiet)
            } else if !stack.rows.isEmpty {
                Button(text["polkaStack.clear"], action: clear).buttonStyle(Self.quiet)
            }
        }
    }

    private static let quiet = PolkaButtonStyle(kind: .quiet, place: .panel, sides: PolkaSpace.sm)

    private func clear() {
        let edit = stack.clear()
        if case .done(let step) = edit { back = step }
        tell(edit == .failed ? text["polkaStack.failed"] : nil, false)
    }

    private func takeBack(_ step: StackStep) {
        Task {
            let done = await stack.undo(step)
            if done { back = nil }
            tell(done ? nil : text["polkaStack.failed"], false)
        }
    }
}
