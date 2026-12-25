import SwiftUI

/// «Вид страницы» (ADR 0036 section 3, spec score-reading §4): how the pages turn and how large they show, chosen on this
/// iPad for every piece (the version plan's decision 4), never in the project file or online. «По страницам» is the
/// default (answer 1а); the size is kept for each shape of the screen, as the roll's drawer keeps its height
/// (RollDrawerHeight): «По ширине» in portrait (the kit «Полка», «Книжная ориентация»: upright the notes take the screen's
/// width; a page whole there is a thumbnail over a panel), «Две рядом» in landscape, which portrait does not offer; the
/// player chooses it in «Ещё», «Размер» (`PolkaPieceMore`; Andrei, 2026-12-17). The score's page applies it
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

        var page: [String: Any] { ["turning": turning.rawValue, "size": size.rawValue, "ahead": ahead] }

        /// As the page is told it over pages laid out for the screen («Ноты крупнее», spec §4.3): one page shows whatever size
        /// was chosen, which the menu dims meanwhile (E-score-19): across the width at «По ширине», else whole.
        func onScreenPages(_ screen: Bool) -> Shown {
            screen ? Shown(turning: turning, size: turning == .pages && size == .width ? .width : .page, ahead: ahead) : self
        }

        /// Whether a half page ahead can come in this view: the pages turning one view at a time, one page to a view, so
        /// at «Целиком» and «По ширине», never «Лентой» or «Две рядом» (the page's rule, page-turning.ts `aheadPart`).
        var aheadComes: Bool { turning == .pages && size != .two }
    }

    var turning: Turning = .pages
    var portraitSize: Size = .width
    var landscapeSize: Size = .two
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

    /// What «Ноты крупнее» lays the notes out by in a view: how many points wide an A4 page stands there at 100 %, which the
    /// per cent is of (E-score-30), and the page the larger notes are laid out on.
    struct LargerPage: Equatable, Sendable {
        var sheet: CGFloat
        var page: CGSize
    }

    /// The larger notes' page in `room` (`ScreenPage`) by the view chosen. The A4 page at 100 % is as score.css shows it
    /// (`--page-w`): across the room («По ширине», «Лентой» upright), else whole in its height, two side by side too, as
    /// every iPad's landscape room is wide enough for them. The page is the room's shape; in landscape across the width it
    /// is A4's, higher than the room as at 100 %, as a page as low as that room has no place for a system.
    func largerPage(in room: CGSize) -> LargerPage {
        let landscape = room.width > room.height
        let across = turning == .scroll ? !landscape : size(landscape: landscape) == .width
        guard across else { return LargerPage(sheet: min(room.width, room.height * 210 / 297), page: room) }
        return LargerPage(sheet: room.width, page: landscape ? CGSize(width: room.width, height: room.width * 297 / 210) : room)
    }

    func shown(landscape: Bool) -> Shown {
        Shown(turning: turning, size: size(landscape: landscape), ahead: ahead)
    }

    /// What sight-reading shows: the pages turn one view at a time, whatever was chosen, as its cover turns them by a tap or
    /// a swipe, and upright a page «По ширине» stands whole over the words under it, so one tap is one page (E-sight-5). In
    /// landscape a page across the width stays so: whole it would be half as large.
    func atSight(landscape: Bool) -> Shown {
        var view = shown(landscape: landscape)
        view.turning = .pages
        if !landscape { view.size = .page }
        return view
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
        guard on != concert else { return }
        concert = on
    }

    /// The piece on the screen gave way to the library or to another piece (`LibraryModel.piece`): sight-reading is off
    /// for the next one. The playlists' stage keeps it on for the next piece of a playlist (brief 4.2.11); there are no
    /// playlists to play through yet.
    func pieceClosed() {
        choose(concert: false)
    }

    private func keep(_ next: PageViewSettings) {
        guard next != settings else { return }
        settings = next
        next.keep(in: defaults)
    }
}
