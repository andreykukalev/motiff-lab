import SwiftUI

/// When the library syncs by itself, whatever screen is on: at a sign-in, back in the app, when saving online is turned on,
/// and the stack alone soon after the musician changed it (0054). The launch's pass and the one after a piece is left are
/// the root's, as they follow its steps.
struct PolkaSyncPasses: ViewModifier {
    /// How long the stack rests before it goes online, so several pieces put one after another go at once.
    private static let stackRests: Duration = .seconds(2)

    let sync: LibrarySync
    let library: LibraryModel
    @ObservedObject var stack: LibraryStack
    @EnvironmentObject private var account: Account
    @AppStorage(CloudSync.onKey) private var syncOn = true
    @Environment(\.scenePhase) private var phase

    func body(content: Content) -> some View {
        content
            .onChange(of: [account.player, account.accountId]) { _, _ in pass() }
            .onChange(of: phase) { _, now in if now == .active { pass() } }
            .onChange(of: syncOn) { _, on in if on { pass() } }
            .task(id: stack.stack) {
                guard stack.isUnsent, (try? await Task.sleep(for: Self.stackRests)) != nil else { return }
                // A task of its own: another change begins another, and does not cut this one short.
                Task { await sync.syncStack(account, syncOn: syncOn) }
            }
    }

    private func pass() {
        Task { await sync.refresh(account, library, syncOn: syncOn) }
    }
}

/// The stack asked for as a list of it shows: what the musician did on another iPad comes while it is open, and its rows move to their places.
struct PolkaStackAsked: ViewModifier {
    @EnvironmentObject private var sync: LibrarySync
    @EnvironmentObject private var account: Account
    @AppStorage(CloudSync.onKey) private var syncOn = true

    func body(content: Content) -> some View {
        content.onAppear {
            // A task of its own: a list closed does not cut it short.
            Task { await sync.syncStack(account, syncOn: syncOn) }
        }
    }
}
