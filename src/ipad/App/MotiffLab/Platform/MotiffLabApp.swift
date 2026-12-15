import MSAL
import SwiftUI
import UIKit

/// Motiff Lab for the iPad (decision record 0019): SwiftUI over the one C# music-core. This is the foundation the
/// redesign's screens are built on (0018): open a piece and see its score on A4 pages.
@main
struct MotiffLabApp: App {
    @StateObject private var account = Account()
    /// The player's settings on this iPad (0018 section 10): the score and the roll follow them, and so does the appearance.
    @StateObject private var settings = DeviceSettings.shared
    /// The interface's language, picked in Settings: the screens are built again in a new one (InterfaceLanguage).
    @StateObject private var language = InterfaceLanguage.shared
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // The design kit's faces, before the first screen draws (0018 section 13).
        DesignTokens.registerFonts()
        // What the strips and the margins take of the screen around the page «Ноты крупнее» lays the notes out on.
        ScreenPage.room = ScreenPage.Room.docked
        // What the score kept of the controls on the page before «Пюпитр» (v1.7 e-1) goes, once on launch.
        PageControlsShown.forget()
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
        LibraryView.root
            // Built again in the language the player picks, the piece open then coming back where it was.
            .id(language.id)
            #if DEBUG
            // What the UI tests read (ScreensProbe), over whichever screen shows.
            .overlay(alignment: .topLeading) { if ScreensHook.active { ScreensProbeView() } }
            #endif
            .environmentObject(account)
            .environmentObject(settings)
            .preferredColorScheme(settings.colorScheme)
            .task { await settings.load() }
            // The player signed in last time, without asking anything (0014).
            .task { await account.restore() }
            // Back in the foreground: a plan or profile the API (scaled to zero) did not give yet is asked again.
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await account.refreshIfMissing() } }
            }
            // Sign-in comes back on msauth.<bundle id>://auth.
            .onOpenURL { url in _ = MSALPublicClientApplication.handleMSALResponse(url, sourceApplication: nil) }
            // The first web view starts its process in about 2.5 s, so it is started with the app (0019).
            .onAppear {
                ScoreWebView.prewarm()
                // The screen stays on while the app is open: a player reads the score with their hands on the keys (0019).
                UIApplication.shared.isIdleTimerDisabled = true
                // A tap outside a field puts the keyboard away, in every field from the first (TypingFocus).
                _ = Typing.shared
            }
    }
}
