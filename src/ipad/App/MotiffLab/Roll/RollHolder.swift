import SwiftUI
import WebKit

/// The roll's one web view, in the drawer or over the card in focus. Each place gets a holder of its own that the web view
/// fills at every layout, so it takes the place's size whenever the iPad turns (#338). Only the holder of the place shown
/// has the web view (RollPlace.holder, #495 BUG-01): Expand hands it from the drawer to the card once, while the drawer is
/// still sliding away, and no SwiftUI update moves it again. Before, each update of each holder took it: while the music
/// played (an update about thirty times a second) the drawer going and the card coming passed it back and forth on every
/// update, each move resizing the roll, refitting it and sending a new zoom, which updated both holders again.
struct ScoreRollView: UIViewRepresentable {
    @ObservedObject var roll: RollController
    let place: RollPlace

    func makeUIView(context: Context) -> RollHolder {
        let holder = RollHolder(roll: roll, place: place)
        holder.claim()
        return holder
    }

    func updateUIView(_ holder: RollHolder, context: Context) {
        holder.claim()
    }

    /// All the room it is offered, never the size the web view kept from its last place.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: RollHolder, context: Context) -> CGSize? {
        guard let width = proposal.width, let height = proposal.height, width.isFinite, height.isFinite else { return nil }
        return CGSize(width: width, height: height)
    }
}

/// A place the roll's web view fills: its bounds, on every layout. Of the holders, the newest of the place shown has the web
/// view; a holder that is going, or of another place, never takes it.
final class RollHolder: UIView {
    private static let all = NSHashTable<RollHolder>.weakObjects()
    /// How many holders were made: each one's number, so the newest of a place is known.
    private static var made = 0
    private weak var roll: RollController?
    private let webView: WKWebView
    private let place: RollPlace
    private let number: Int

    init(roll: RollController, place: RollPlace) {
        self.roll = roll
        webView = roll.webView
        self.place = place
        Self.made += 1
        number = Self.made
        super.init(frame: .zero)
        Self.all.add(self)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    /// Takes the web view when this is the holder of the place shown and does not have it yet; else changes nothing.
    func claim() {
        guard webView.superview !== self, let roll, Self.holder(of: roll) === self else { return }
        addSubview(webView)
        setNeedsLayout()
    }

    /// The place shown changed: its holder takes the web view, when it is made already; else it takes it as it is made.
    static func placeChanged(_ roll: RollController) {
        holder(of: roll)?.claim()
    }

    private static func holder(of roll: RollController) -> RollHolder? {
        let holders = all.allObjects.filter { $0.roll === roll }
        let newest = RollPlace.holder(for: roll.place, among: holders.map { (place: $0.place, made: $0.number) })
        return holders.first { $0.number == newest }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if webView.superview === self {
            webView.frame = bounds
        }
    }
}
