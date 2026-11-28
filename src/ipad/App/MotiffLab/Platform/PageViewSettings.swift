import SwiftUI

/// «Вид страницы» (ADR 0036 section 3, spec score-reading §4): how the pages turn and how large they show, chosen on this
/// iPad for every piece (the version plan's decision 4), never in the project file or online. «По страницам» is the
/// default (answer 1а); the size is kept for each shape of the screen, as the roll's drawer keeps its height
/// (RollDrawerHeight): «Страница» in portrait, «Две рядом» in landscape, which portrait does not offer. The score's page
/// applies it (Scripts/score/page-turn.ts, ipad-page/page-turning.ts); «Половина страницы заранее» (e-5) joins it here.
/// Concert mode (spec §5, v1.7 e-7) is kept here too: on until the player turns it off, across pieces and a restart of the
/// app (the version plan's decision 5).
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

    /// What the score's page is told for the screen's shape (`motiff.pageView`).
    struct Shown: Equatable, Sendable {
        var turning: Turning
        var size: Size

        var page: [String: String] { ["turning": turning.rawValue, "size": size.rawValue] }

        /// As the page is told it over pages laid out for the screen («Ноты крупнее», spec §4.3): each is the room's shape,
        /// so one shows whole whatever size was chosen, which the menu dims meanwhile (E-score-19).
        func onScreenPages(_ screen: Bool) -> Shown {
            screen ? Shown(turning: turning, size: .page) : self
        }
    }

    var turning: Turning = .pages
    var portraitSize: Size = .page
    var landscapeSize: Size = .two
    /// Concert mode: only the pages and the player's marks, a touch only turns them (ConcertCover).
    var concert = false

    static let turningKey = "motiff.pageView.turning"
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
        Shown(turning: turning, size: size(landscape: landscape))
    }

    /// The choices kept on the device, each one it does not know as its default.
    static func saved(in defaults: UserDefaults = .standard) -> PageViewSettings {
        var settings = PageViewSettings()
        if let turning = defaults.string(forKey: turningKey).flatMap(Turning.init(rawValue:)) { settings.turning = turning }
        if let size = defaults.string(forKey: sizeKey(landscape: false)).flatMap(Size.init(rawValue:)), sizes(landscape: false).contains(size) {
            settings.portraitSize = size
        }
        if let size = defaults.string(forKey: sizeKey(landscape: true)).flatMap(Size.init(rawValue:)) { settings.landscapeSize = size }
        settings.concert = defaults.bool(forKey: concertKey)
        return settings
    }

    func keep(in defaults: UserDefaults = .standard) {
        defaults.set(turning.rawValue, forKey: Self.turningKey)
        defaults.set(portraitSize.rawValue, forKey: Self.sizeKey(landscape: false))
        defaults.set(landscapeSize.rawValue, forKey: Self.sizeKey(landscape: true))
        defaults.set(concert, forKey: Self.concertKey)
    }
}

/// The one owner of «Вид страницы» on this iPad (CLAUDE.md rule 3): every view of every piece reads `settings`, and only
/// the menu's choices (`choose`) change it, each kept on the device at once.
@MainActor
final class PageViewModel: ObservableObject {
    static let shared = PageViewModel()

    @Published private(set) var settings: PageViewSettings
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

    /// Concert mode on («Концертный режим» in the menu) or off (the corner held, VoiceOver's action, the library's label).
    func choose(concert on: Bool) {
        var next = settings
        next.concert = on
        keep(next)
    }

    private func keep(_ next: PageViewSettings) {
        guard next != settings else { return }
        settings = next
        next.keep(in: defaults)
    }
}
