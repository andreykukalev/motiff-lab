import MSAL
import SwiftUI
import UIKit

/// Motiff Lab for the iPad (decision record 0019): SwiftUI over the one C# music-core. The interface is «Полка» (version
/// 2.0, ADR 0041): the library and the piece screen it opens (PolkaLibraryRoot). The kit's faces are the app's fonts
/// (Config/Info.plist, UIAppFonts).
@main
struct MotiffLabApp: App {
    #if DEBUG
    @StateObject private var account = Account(session: ScreensServer.session)
    #else
    @StateObject private var account = Account()
    #endif
    /// The player's settings on this iPad: the score follows them, and so does the appearance.
    @StateObject private var settings = DeviceSettings.shared
    /// The interface's language: the screens are built again in a new one (InterfaceLanguage).
    @StateObject private var language = InterfaceLanguage.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // What the score kept of the controls on the page before «Пюпитр» (v1.7 e-1) goes, once on launch.
        PageControlsShown.forget()
        FormerView.keep()
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            // The kit «Полка»'s gallery in place of the app, for its pictures (PolkaGallery, `-ml-polka-gallery`).
            if PolkaGallery.requested {
                PolkaGalleryScreen()
            } else {
                app
            }
            #else
            app
            #endif
        }
    }

    private var app: some View {
        VStack(spacing: 0) {
            PolkaLibraryRoot()
                // Built again in the language the player picks.
                .id(language.id)
            TouchProbeBar()
        }
            #if DEBUG
            // What the UI tests read (ScreensProbe), over whichever screen shows.
            .overlay(alignment: .topLeading) { if ScreensHook.active { ScreensProbeView() } }
            .modifier(ScreensWindow(size: ScreensHook.window))
            #endif
            .environmentObject(account)
            .environmentObject(settings)
            .preferredColorScheme(settings.colorScheme)
            .task { await settings.load() }
            // The player signed in last time, without asking anything (0014).
            .task { await account.restore() }
            // Back in the foreground: a plan or profile the API (scaled to zero) did not give yet is asked again. To the
            // background: what iPadOS left in the app's Inbox and no dialog is about goes (PolkaIntake).
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await account.refreshIfMissing() } }
                if phase == .background { PolkaIntake.shared.clearInbox() }
            }
            // A file another app shared with the app or «Файлы» opened with it is a recording to add (PolkaIntake);
            // sign-in comes back on msauth.<bundle id>://auth.
            .onOpenURL { url in
                if url.isFileURL {
                    PolkaIntake.shared.arrived(url)
                } else {
                    _ = MSALPublicClientApplication.handleMSALResponse(url, sourceApplication: nil)
                }
            }
            .onAppear {
                // The first web view starts its process in about 2.5 s, so it is started with the app (0019).
                PolkaPieceWebView.prewarm()
                // The screen stays on while the app is open: a player reads the score with their hands on the keys (0019).
                UIApplication.shared.isIdleTimerDisabled = true
                // A tap outside a field puts the keyboard away, in every field from the first (TypingFocus).
                _ = Typing.shared
            }
    }
}
