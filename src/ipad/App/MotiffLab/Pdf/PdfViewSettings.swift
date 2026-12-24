import SwiftUI

/// How a PDF's pages show, chosen in its «Ещё» on this iPad for every PDF (canvas PD-06): apart from the notes' own
/// (PageViewSettings), whose pages are laid out by the app. How many pages are on the screen is kept for each shape of it.
struct PdfViewSettings: Equatable, Sendable {
    /// The sizes offered, of the page whole in its room: enlarged only, for that is the most of it that shows at once.
    static let percents = 100...200
    static let percentStep = 10

    var turning = PageViewSettings.Turning.pages
    var twoUpright = false
    var twoAcross = true
    /// «Полстраницы вперёд»: with one page on the screen, forward shows the next one's top over it first (canvas PD-11).
    var ahead = false
    var percent = PdfViewSettings.percents.lowerBound

    static let turningKey = "motiff.pdfView.turning"
    static let twoUprightKey = "motiff.pdfView.two.portrait"
    static let twoAcrossKey = "motiff.pdfView.two.landscape"
    static let aheadKey = "motiff.pdfView.halfAhead"
    static let percentKey = "motiff.pdfView.percent"
    static let keys = [turningKey, twoUprightKey, twoAcrossKey, aheadKey, percentKey]

    /// Whether a window `width` wide has one page at a time, whatever was chosen (kit rules, «PDF: все состояния», «Узко»).
    static func narrow(_ width: CGFloat) -> Bool { width < PolkaMeasure.pdfPairLeast }

    /// Whether two pages are chosen for the screen's shape.
    func two(landscape: Bool) -> Bool { landscape ? twoAcross : twoUpright }

    /// What the pages' view is told for the screen's shape; `alone`, one page whatever was chosen: beside a panel, which
    /// leaves the first of the two, and in a narrow window.
    func shown(landscape: Bool, alone: Bool = false) -> PageViewSettings.Shown {
        PageViewSettings.Shown(turning: turning, size: two(landscape: landscape) && !alone ? .two : .page, ahead: ahead)
    }

    /// The page's size as a share of the whole page's.
    var enlarged: CGFloat { CGFloat(percent) / 100 }

    /// The choices kept on the device, each one it does not know as its default.
    static func saved(in defaults: UserDefaults = .standard) -> PdfViewSettings {
        var settings = PdfViewSettings()
        if let turning = defaults.string(forKey: turningKey).flatMap(PageViewSettings.Turning.init(rawValue:)) { settings.turning = turning }
        if let two = defaults.object(forKey: twoUprightKey) as? Bool { settings.twoUpright = two }
        if let two = defaults.object(forKey: twoAcrossKey) as? Bool { settings.twoAcross = two }
        if let ahead = defaults.object(forKey: aheadKey) as? Bool { settings.ahead = ahead }
        if let percent = defaults.object(forKey: percentKey) as? Int, percents.contains(percent) { settings.percent = percent }
        return settings
    }

    func keep(in defaults: UserDefaults = .standard) {
        defaults.set(turning.rawValue, forKey: Self.turningKey)
        defaults.set(twoUpright, forKey: Self.twoUprightKey)
        defaults.set(twoAcross, forKey: Self.twoAcrossKey)
        defaults.set(ahead, forKey: Self.aheadKey)
        defaults.set(percent, forKey: Self.percentKey)
    }
}

/// The one owner of how a PDF's pages show on this iPad: every PDF reads `settings`, and only the choices of its «Ещё»
/// change them, each kept on the device at once.
@MainActor
final class PdfViewModel: ObservableObject {
    static let shared = PdfViewModel()

    @Published private(set) var settings: PdfViewSettings
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        settings = PdfViewSettings.saved(in: defaults)
    }

    /// «Страницами» or «Лентой».
    func choose(_ turning: PageViewSettings.Turning) {
        keep { $0.turning = turning }
    }

    /// Two pages on the screen or one, for the screen's shape.
    func choose(two: Bool, landscape: Bool) {
        keep { if landscape { $0.twoAcross = two } else { $0.twoUpright = two } }
    }

    func choose(ahead: Bool) {
        keep { $0.ahead = ahead }
    }

    /// The page's size `steps` steps larger or smaller, within what is offered.
    func resize(by steps: Int) {
        let sizes = PdfViewSettings.percents
        keep { $0.percent = min(max($0.percent + steps * PdfViewSettings.percentStep, sizes.lowerBound), sizes.upperBound) }
    }

    private func keep(_ change: (inout PdfViewSettings) -> Void) {
        var next = settings
        change(&next)
        guard next != settings else { return }
        settings = next
        next.keep(in: defaults)
    }
}
