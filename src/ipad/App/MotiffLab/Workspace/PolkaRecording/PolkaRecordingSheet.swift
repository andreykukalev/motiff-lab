import Combine
import SwiftUI

/// The recording's wave as it stands on the screen (kit rules, «Запись: подбор на слух»): how close it is drawn, how far it is scrolled
/// and whether it goes with the playing sound. The one owner of that; the finger on the wave, the strip at its right, the map's frame
/// and a touch of the map all move it here, and nothing of it moves the cursor, the segment or the sound. The rows' arithmetic is
/// `RecordingWaveLayout`'s, the scroll view's place `PolkaScrollWatch`'s.
@MainActor
final class PolkaRecordingSheet: ObservableObject {
    /// How much closer than it opened: 1, then what a pinch made of it; kept while the screen is open.
    @Published private(set) var closer: Double = 1
    /// The wave as last laid out.
    @Published private(set) var layout = RecordingWaveLayout(length: 0, across: 0, height: 0, closer: 1)
    let scrolling = PolkaScrollWatch(stays: true)
    /// The wave goes with the playing sound, until the musician moves it by hand; the next Play sets it going again.
    private(set) var follows = true
    private weak var scroll: UIScrollView?
    private var moving: AnyCancellable?
    private var laying: AnyCancellable?
    /// Where the sheet is to stand once it is laid out as `layout` says.
    private var coming: Double?
    /// Where the sheet is on its way to, scrolled by itself.
    private var heading: Double?
    /// The moment to bring into view once there is a sheet.
    private var wanted: Int?
    /// The scale the pinch began at, the moment between its fingers, how far under its bars' top and down the view that stood.
    private var pinched: (from: Double, moment: Int, into: Double, at: Double)?

    init() {
        scrolling.byHand = { [weak self] in self?.led() }
        // A finger on the wave itself, which the scroll view knows from a sheet that was sent.
        moving = scrolling.$place.dropFirst().sink { [weak self] place in
            guard let self else { return }
            if scroll?.isDragging == true, pinched == nil { led() }
            if let heading, let place, abs(place.view.lowerBound - heading) < 1 { self.heading = nil }
        }
    }

    /// How far the sheet is scrolled down.
    var offset: Double { scrolling.place?.view.lowerBound ?? 0 }

    /// Where the sheet stands, or is about to.
    private var stands: Double { coming ?? heading ?? offset }

    /// What of the recording shows, in milliseconds; nil before its length is known.
    var shown: Range<Double>? { layout.rows.length > 0 ? layout.shown(at: coming ?? offset) : nil }

    // MARK: - Laid out

    /// The scroll view of the rows.
    func watch(_ scroll: UIScrollView) {
        guard scroll !== self.scroll else { return }
        self.scroll = scroll
        scrolling.watch(scroll)
        // At the layout itself, so that no frame shows the new rows at the old place.
        laying = scroll.publisher(for: \.contentSize).sink { [weak self] _ in self?.settle() }
    }

    /// The rows are laid out anew, another width, height or scale. What was between the pinching fingers stays there, else what was at the
    /// top, and the `cursor` in view if it was.
    func laid(_ now: RecordingWaveLayout, cursor: Int) {
        guard now != layout else { return }
        let was = layout, stood = stands
        layout = now
        heading = nil
        if let wanted {
            self.wanted = nil
            coming = now.offset(showing: wanted)
        } else if let pinched {
            coming = now.offset(keeping: pinched.moment, into: pinched.into, at: pinched.at)
        } else if was.rows.length > 0, now.rows != was.rows || now.foot != was.foot {
            let first = now.rows == was.rows ? min(stood, now.end) : now.offset(showing: Int(was.shown(at: stood).lowerBound))
            coming = was.shows(cursor, at: stood) && !now.shows(cursor, at: first) ? now.offset(showing: cursor) : first
        }
        DispatchQueue.main.async { [weak self] in self?.settle() }
    }

    /// Brings the sheet to where it is `coming`, once it has the height it is to have.
    private func settle() {
        guard let coming, let scroll, abs(scroll.contentSize.height - layout.content) < 1 else { return }
        self.coming = nil
        scrolling.go(to: coming)
    }

    // MARK: - Moved

    /// A moment's row comes into view, unless it shows; the cursor stays.
    func show(_ moment: Int) {
        guard scroll != nil, layout.rows.length > 0 else {
            wanted = moment
            return
        }
        guard !layout.shows(moment, at: stands) else { return }
        let to = layout.offset(showing: moment), animated = !UIAccessibility.isReduceMotionEnabled
        coming = nil
        heading = animated ? to : nil
        scrolling.go(to: to, animated: animated)
    }

    /// Play: the wave goes with the sound from here on.
    func follow(_ moment: Int) {
        follows = true
        show(moment)
    }

    /// The sound plays at a moment: its row comes into view while the wave follows it.
    func goes(with moment: Int) {
        if follows, pinched == nil { show(moment) }
    }

    /// The musician moves the wave by hand.
    private func led() {
        (follows, heading) = (false, nil)
    }

    /// The map's frame led to where it starts.
    func lead(to start: Double) {
        led()
        scrolling.go(to: layout.offset(from: start))
    }

    /// VoiceOver's step along the map: the rows after those that show, or before them.
    func turn(later: Bool) {
        guard let shown else { return }
        lead(to: later ? shown.upperBound : 2 * shown.lowerBound - shown.upperBound)
    }

    /// A row on or back, the keyboard's step.
    func step(later: Bool) {
        guard let shown else { return }
        let row = Double(layout.rows.rowLength)
        lead(to: max(0, shown.lowerBound + (later ? row : -row)))
    }

    // MARK: - Closer and farther

    /// Two fingers spread or brought together about a point of the view: the moment under it stays there.
    func pinch(by spread: Double, about point: CGPoint) {
        let held = pinched ?? hold(point)
        pinched = held
        // The scroll view does not scroll by the same two fingers.
        scroll?.isScrollEnabled = false
        let next = layout.kept(held.from * spread)
        if next != closer { closer = next }
    }

    private func hold(_ point: CGPoint) -> (from: Double, moment: Int, into: Double, at: Double) {
        let moment = layout.moment(x: point.x, y: point.y, at: offset)
        return (closer, moment, point.y + offset - layout.top(of: layout.rows.row(of: moment)), point.y)
    }

    func endPinch() {
        pinched = nil
        scroll?.isScrollEnabled = true
    }

    /// The way without the gesture: a row twice as close, or half; answers how many seconds it holds then.
    func scale(closer up: Bool) -> Int {
        PolkaSpeed.untilDrawn(PolkaSpeed.zoom)
        closer = layout.kept(up ? closer * 2 : closer / 2)
        return layout.seconds(at: closer)
    }
}
