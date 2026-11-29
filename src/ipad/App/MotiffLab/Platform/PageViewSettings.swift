import SwiftUI

/// «Вид страницы» (ADR 0036 section 3, spec score-reading §4): how the pages turn and how large they show, chosen on this
/// iPad for every piece (the version plan's decision 4), never in the project file or online. «По страницам» is the
/// default (answer 1а); the size is kept for each shape of the screen, as the roll's drawer keeps its height
/// (RollDrawerHeight): «Страница» in portrait, «Две рядом» in landscape, which portrait does not offer. The score's page
/// applies it (Scripts/score/page-turn.ts, ipad-page/page-turning.ts); «Половина страницы заранее» (spec §4.1, v1.7 e-5)
/// is one choice for both shapes, off until the player turns it on (Andrei, 2026-11-29, v1.7.1: a page turns whole). Concert mode (spec §5, v1.7 e-7) is kept here too: on until the player
/// turns it off in the library, across pieces and a restart of the app (the version plan's decisions 5 and 36).
struct PageViewSettings: Equatable, Sendable {
    enum Turning: String, CaseIterable, Sendable {
        /// One view at a time, turned at once (`ScoreController.turn`).
        case pages
        /// The continuous document of before.
        case scroll
    }

    enum Size: String, CaseIterable, Sendable {
        /// A page whole in the room.
        case page
        /// A page across the width, scrolled within itself.
        case width
        /// Two pages whole side by side, landscape only.
        case two
    }

    /// What the score's page is told for the screen's shape (`motiff.pageView`): with `ahead`, one page whole turns first to
    /// the next one's top half over it.
    struct Shown: Equatable, Sendable {
        var turning: Turning
        var size: Size
        var ahead = false

        var page: [String: Any] { ["turning": turning.rawValue, "size": size.rawValue, "ahead": ahead] }

        /// As the page is told it over pages laid out for the screen («Ноты крупнее», spec §4.3): each is the room's shape,
        /// so one shows whole whatever size was chosen, which the menu dims meanwhile (E-score-19).
        func onScreenPages(_ screen: Bool) -> Shown {
            screen ? Shown(turning: turning, size: .page, ahead: ahead) : self
        }
    }

    var turning: Turning = .pages
    var portraitSize: Size = .page
    var landscapeSize: Size = .two
    /// «Половина страницы заранее»: off by default since 1.7.1, a page turning whole, never by halves (Andrei, 2026-11-29).
    var ahead = false
    /// Concert mode: only the pages and the player's marks, a touch only turns them (ConcertCover).
    var concert = false

    static let turningKey = "motiff.pageView.turning"
    /// Since 1.7.1 (its default now off): 1.7 kept «on» under `motiff.pageView.ahead` with every other choice, so that key
    /// is not read and an iPad updated from 1.7 turns whole pages too, until the player turns the half on here.
    static let aheadKey = "motiff.pageView.halfAhead"
    static let concertKey = "motiff.pageView.concert"

    static func sizeKey(landscape: Bool) -> String {
        landscape ? "motiff.pageView.size.landscape" : "motiff.pageView.size.portrait"
    }

    /// The sizes offered for the screen's shape: «Две рядом» only in landscape.
    static func sizes(landscape: Bool) -> [Size] {
        landscape ? Size.allCases : [.page, .width]
    }

    /// The size chosen for the screen's shape.
    func size(landscape: Bool) -> Size {
        landscape ? landscapeSize : portraitSize
    }

    func shown(landscape: Bool) -> Shown {
        Shown(turning: turning, size: size(landscape: landscape), ahead: ahead)
    }

    /// The choices kept on the device, each one it does not know as its default.
    static func saved(in defaults: UserDefaults = .standard) -> PageViewSettings {
        var settings = PageViewSettings()
        if let turning = defaults.string(forKey: turningKey).flatMap(Turning.init(rawValue:)) { settings.turning = turning }
        if let size = defaults.string(forKey: sizeKey(landscape: false)).flatMap(Size.init(rawValue:)), sizes(landscape: false).contains(size) {
            settings.portraitSize = size
        }
        if let size = defaults.string(forKey: sizeKey(landscape: true)).flatMap(Size.init(rawValue:)) { settings.landscapeSize = size }
        if let ahead = defaults.object(forKey: aheadKey) as? Bool { settings.ahead = ahead }
        settings.concert = defaults.bool(forKey: concertKey)
        return settings
    }

    func keep(in defaults: UserDefaults = .standard) {
        defaults.set(turning.rawValue, forKey: Self.turningKey)
        defaults.set(portraitSize.rawValue, forKey: Self.sizeKey(landscape: false))
        defaults.set(landscapeSize.rawValue, forKey: Self.sizeKey(landscape: true))
        defaults.set(ahead, forKey: Self.aheadKey)
        defaults.set(concert, forKey: Self.concertKey)
    }
}

/// The one owner of «Вид страницы» on this iPad (CLAUDE.md rule 3): every view of every piece reads `settings`, and only
/// the menu's choices (`choose`) change it, each kept on the device at once. Concert mode left on the piece open
/// (`leaveConcert`) is its own too, not kept.
@MainActor
final class PageViewModel: ObservableObject {
    static let shared = PageViewModel()

    @Published private(set) var settings: PageViewSettings
    /// Concert mode left on the piece open now, by the corner held or VoiceOver (the lead's decision 36): «Пюпитр» shows
    /// there and the mode stays on, so the next piece the library opens is in it again. Not kept on the device: the app
    /// opened again is in concert mode.
    @Published private(set) var concertLeft = false

    /// Whether the piece open now shows concert mode.
    var concertShown: Bool { settings.concert && !concertLeft }
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        settings = PageViewSettings.saved(in: defaults)
    }

    /// «По страницам» or «Лентой».
    func choose(_ turning: PageViewSettings.Turning) {
        var next = settings
        next.turning = turning
        keep(next)
    }

    /// A size for the screen's shape; «Две рядом» is not one portrait offers.
    func choose(_ size: PageViewSettings.Size, landscape: Bool) {
        guard PageViewSettings.sizes(landscape: landscape).contains(size) else { return }
        var next = settings
        if landscape { next.landscapeSize = size } else { next.portraitSize = size }
        keep(next)
    }

    /// «Половина страницы заранее» on or off.
    func choose(ahead: Bool) {
        var next = settings
        next.ahead = ahead
        keep(next)
    }

    /// Concert mode on («Концертный режим» in the menu, on a piece where it was left too) or off (the library's label).
    func choose(concert on: Bool) {
        concertLeft = false
        var next = settings
        next.concert = on
        keep(next)
    }

    /// The corner held or VoiceOver's «Выйти из концертного режима»: «Пюпитр» on this piece, the mode still on (decision 36).
    func leaveConcert() {
        concertLeft = true
    }

    /// Back in the library (decision 36), or another piece opened in this one's place (`LibraryModel.piece`, E-concert-8,
    /// decision 37): the next piece opens in concert mode while it is on.
    func pieceClosed() {
        concertLeft = false
    }

    private func keep(_ next: PageViewSettings) {
        guard next != settings else { return }
        settings = next
        next.keep(in: defaults)
    }
}
