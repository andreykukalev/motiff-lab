import SwiftUI

/// What stands in the way of the scan server here (`words`), and signing in where that is it; nothing where nothing does.
struct PolkaServerBlocked: View {
    let words: String?
    let text: UIText
    @EnvironmentObject private var account: Account
    @EnvironmentObject private var windows: PolkaAccountWindows

    var body: some View {
        if let words {
            PolkaMissingLine(words: words, action: account.options != nil && account.player == nil
                ? PolkaAction(title: text["polkaRecording.read.signIn"]) { windows.signIn(account) } : nil)
                .accessibilityIdentifier("ml-recognise-blocked")
        }
    }
}
