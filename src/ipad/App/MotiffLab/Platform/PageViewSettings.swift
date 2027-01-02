import SwiftUI

/// «Вид страницы» (ADR 0036 section 3, spec score-reading §4): how the pages turn and how large they show, chosen on this
/// iPad for every piece (the version plan's decision 4), never in the project file or online. «По страницам» is the
/// default (answer 1а); the size is kept for each shape of the screen, as the roll's drawer keeps its height
/// (RollDrawerHeight): «По ширине» in both until the player chooses another (the kit «Полка», «Книжная ориентация»; in
/// landscape Andrei, 2026-12-25), «Две рядом» in landscape alone, one of the two beside a panel; the player chooses it in
/// «Ещё», «Размер» (`PolkaPieceMore`; Andrei, 2026-12-17). The score's page applies it
/// (Scripts/score/page-turn.ts, ipad-page/page-turning.ts); «Половина страницы заранее» (spec §4.1, v1.7 e-5) is one
/// choice for both shapes, off until the player turns it on (Andrei, 2026-11-29, v1.7.1: a page turns whole), and works
/// with a page whole and across the width, not with two side by side (Andrei, 2026-12-17).
/// Sight-reading (concert mode) is not kept: it is `PageViewModel`'s, for the piece open now (brief 4.2.11).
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

    /// What the score's page is told for the screen's shape (`motiff.pageView`): with `ahead`, one page (whole, or at its
    /// last screen across the width) turns first to the next one's top half over it.
    struct Shown: Equatable, Sendable {
        var turning: Turning
        var size: Size
        var ahead = false
        /// The sheet stands over the falling notes, two lines of it (page-fall-sheet.ts); nil: it does not.
        var fall: Fall?

        /// Which screen they are on: on a tall one the sheet is always as wide as it.
        enum Fall: String { case wide, tall }

        var page: [String: Any] {
            var told: [String: Any] = ["turning": turning.rawValue, "size": size.rawValue, "ahead": ahead]
            if let fall { told["fall"] = fall.rawValue }
            return told
        }

        /// Whether a half page ahead can come in this view: the pages turning one view at a time, one page to a view, so
        /// at «Целиком» and «По ширине», never «Лентой» or «Две рядом» (the page's rule, page-turning.ts `aheadPart`).
        var aheadComes: Bool { turning == .pages && size != .two }
    }

    var turning: Turning = .pages
    var portraitSize: Size = .width
    var landscapeSize: Size = .width
    /// «Половина страницы заранее»: off by default since 1.7.1, a page turning whole, never by halves (Andrei, 2026-11-29).
    var ahead = false

    static let turningKey = "motiff.pageView.turning"
    /// Since 1.7.1 (its default now off): 1.7 kept «on» under `motiff.pageView.ahead` with every other choice, so that key
    /// is not read and an iPad updated from 1.7 turns whole pages too, until the player turns the half on here.
    static let aheadKey = "motiff.pageView.halfAhead"

    /// The size kept for a shape of the screen. Version 2.0's own keys: what 1.19 kept under `motiff.pageView.size.*`
    /// was chosen in its «Вид страницы», which «Полка» does not have, so it is not read (ADR 0041: no compatibility
    /// with the old interface) and an iPad updated from 1.19 opens at «Полка»'s sizes.
    static func sizeKey(landscape: Bool) -> String {
        landscape ? "motiff.polka.pageSize.landscape" : "motiff.polka.pageSize.portrait"
    }

    /// The sizes offered for the screen's shape: «Две рядом» only in landscape.
    static func sizes(landscape: Bool) -> [Size] {
        landscape ? Size.allCases : [.page, .width]
    }

    /// The size chosen for the screen's shape.
    func size(landscape: Bool) -> Size {
        landscape ? landscapeSize : portraitSize
    }

    /// What the page is told; `beside` a panel two pages have no room, and one shows, as large as each of them. «Лентой» lays every page
    /// at its own size, whatever size is kept for the pages that turn, as they do `atSight` whatever is chosen.
    func shown(landscape: Bool, beside panel: Bool = false, atSight: Bool = false) -> Shown {
        let turning = atSight ? .pages : turning
        let size = size(landscape: landscape)
        return Shown(turning: turning, size: turning == .scroll || panel && size == .two ? .page : size, ahead: ahead)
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
        return settings
    }

    func keep(in defaults: UserDefaults = .standard) {
        defaults.set(turning.rawValue, forKey: Self.turningKey)
        defaults.set(portraitSize.rawValue, forKey: Self.sizeKey(landscape: false))
        defaults.set(landscapeSize.rawValue, forKey: Self.sizeKey(landscape: true))
        defaults.set(ahead, forKey: Self.aheadKey)
    }
}

/// The one owner of «Вид страницы» on this iPad (CLAUDE.md rule 3): every view of every piece reads `settings`, and only
/// the menu's choices (`choose`) change it, each kept on the device at once. Sight-reading (`concert`) is its own too,
/// not kept.
@MainActor
final class PageViewModel: ObservableObject {
    static let shared = PageViewModel()

    @Published private(set) var settings: PageViewSettings
    /// «Игра с листа» (concert mode: only the pages and the player's marks, a touch only turns them) on the piece open
    /// now. Never kept on the device (brief 4.2.11, the owner's answer 3 of 7.22): a piece opened from the library, and
    /// the app opened again, start in the normal view.
    @Published private(set) var concert = false
    /// The piece being opened is read at sight as it comes: the next of the stack (PolkaSightInTurn, which sets it).
    var nextAtSight = false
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

    /// «Игра с листа» on (the piece screen's «Ещё») or off (its exit slider, VoiceOver's action, Esc or Cmd+.).
    func choose(concert on: Bool) {
        if !on { nextAtSight = false }
        guard on != concert else { return }
        concert = on
    }

    /// The piece on the screen gave way to the library or to another piece (`LibraryModel.piece`): sight-reading is off
    /// for the next one, but goes on through the stack (instruction of 30 December, part 11; `nextAtSight`).
    func pieceClosed() {
        choose(concert: nextAtSight)
    }

    private func keep(_ next: PageViewSettings) {
        guard next != settings else { return }
        settings = next
        next.keep(in: defaults)
    }
}
