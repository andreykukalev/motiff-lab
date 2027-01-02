import Combine
import CoreGraphics

/// How high «Падающие ноты» stand (behavior.md, 4.4.9): over them exactly the two lines on the screen, from the finger on as high as it left them. It owns
/// that height and the finger on the panel's edge. What the lines need, and how large the sheet is in what room, the notes' page tells (ipad-page/page-fall-sheet.ts);
/// while the finger leads, the page is laid out once and carried by the frame (`PolkaFrameFoot.Held`).
@MainActor
final class PolkaFallHeight: ObservableObject {
    /// The notes' whole room, and what stands in it over them (a take's plaque, other notes' line).
    struct Room: Equatable {
        var size = CGSize.zero
        var above: CGFloat = 0
    }

    /// The finger leads the edge now.
    @Published private(set) var held: PolkaFrameFoot.Held?
    /// As the screen tells it (`stands`).
    @Published private(set) var room = Room()
    /// What the page told of its lines last; nil before it has.
    @Published private var sheet: PolkaFallSheet?
    /// The height the musician gave it; nil: the two lines' own.
    @Published private var chosen: CGFloat?
    /// The screen lies: the sheet may be narrower than it. Turned, the panel is at two lines again.
    @Published var landscape = true {
        didSet {
            guard landscape != oldValue else { return }
            chosen = nil
            dropFinger()
        }
    }

    private let page: any ScorePage
    /// The height the edge would have with the finger where it touched it, and where it is now.
    private var finger: (from: CGFloat, at: CGFloat)?
    /// The page keeps its layout for the finger.
    private var pageHeld = false

    init(page: any ScorePage) {
        self.page = page
    }

    // MARK: - How high

    /// Its height over a place for the notes as large as `size`.
    func height(in size: CGSize) -> CGFloat {
        let limits = limits(in: size)
        return min(max(chosen ?? sheet.map { size.height - room.above - $0.two * size.width } ?? 0, limits.lowerBound), limits.upperBound).rounded(.down)
    }

    /// Its share of the notes' room, for VoiceOver.
    var percent: String { room.size.height > 0 ? Double(height(in: room.size) / room.size.height).formatted(.percent.precision(.fractionLength(0))) : "" }

    /// Whether the finger leads the edge.
    var led: Bool { finger != nil }

    /// From the lowest, which leaves no more than two lines need, to the highest, which leaves one.
    func limits(in size: CGSize) -> ClosedRange<CGFloat> {
        let free = size.height - room.above
        guard let sheet else { return min(PolkaLaneMeasure.panelLeast, free)...min(PolkaLaneMeasure.panelLeast, free) }
        let least = landscape ? max(free - sheet.most * size.width, PolkaSize.fallHeader + PolkaLaneMeasure.keysMost) : PolkaLaneMeasure.panelLeast
        let lowest = max(min(least, free), 0)
        return lowest...max(lowest, free - sheet.line * size.width)
    }

    // MARK: - What the screen and the panel tell

    /// The notes' room as the screen has it.
    func stands(in now: Room) {
        if now != room { room = now }
    }

    /// The panel opens: at the two lines on the screen now, or from the one with `tick`.
    func fit(at tick: Double? = nil) async {
        dropFinger()
        let told = try? await page.call(.fallLines, tick.map { ["at": $0] } ?? [:] as [String: Any])
        if let told = PolkaFallSheet(told) { sheet = told }
        chosen = nil
    }

    /// The panel stands, and the two lines on the screen are asked for again: by two touches of its edge it is at them, whatever height it had; after the
    /// iPad was turned or the notes engraved anew (`keeps`) as high as the finger left it. Where the height is the same, the page is to stand them there, or only to give them their size.
    func fitAgain(keeps: Bool = false) async {
        let was = height(in: room.size)
        let told = PolkaFallSheet(try? await page.call(.fallLines, [:] as [String: Any]))
        guard let told, finger == nil else { return }
        sheet = told
        if !keeps { chosen = nil }
        if height(in: room.size) == was { await page.send(.fallHold, ["on": false, "stand": !keeps]) }
    }

    /// The panel goes: a finger on its edge leads it no more, and the page waits for it no longer if it had not come yet.
    func goesAway(came: Bool) {
        letGo()
        if !came { Task { [page] in await page.send(.fallHold, ["on": false]) } }
    }

    /// VoiceOver's step or an arrow key's: higher (1) or lower (-1).
    func step(_ by: Int) {
        let now = height(in: room.size), limits = limits(in: room.size)
        chosen = min(max(now + CGFloat(by) * PolkaLaneMeasure.heightStep, limits.lowerBound), limits.upperBound)
    }

    /// The finger on the edge is `down` lower than where it touched it. The first time it takes the panel where that is, and the page is asked to keep its layout.
    func lead(by down: CGFloat) {
        if finger == nil {
            let now = height(in: room.size)
            finger = (now + down, now)
            hold()
        }
        guard let from = finger?.from else { return }
        finger?.at = from - down
        show()
    }

    /// The finger is up, or its touch was taken away: the panel stays there, and the notes are laid out over it.
    func letGo() {
        guard let finger else { return }
        let limits = limits(in: room.size)
        chosen = min(max(finger.at, limits.lowerBound), limits.upperBound)
        dropFinger()
        // Once the notes have the room over the new height: before it the page would take the room under the finger for its own.
        Task { [weak self, page] in
            try? await Task.sleep(for: PolkaFrameMotion.patience)
            if self?.finger == nil { await page.send(.fallHold, ["on": false]) }
        }
    }

    private func dropFinger() {
        finger = nil
        held = nil
        pageHeld = false
    }

    private func hold() {
        Task { [weak self, page] in
            let told = PolkaFallSheet(try? await page.call(.fallHold, ["on": true]))
            guard let self, finger != nil else { return }
            if let told { sheet = told }
            pageHeld = true
            show()
        }
    }

    private func show() {
        guard pageHeld, let finger else { return }
        let size = room.size, limits = limits(in: size)
        let height = min(max(finger.at, limits.lowerBound), limits.upperBound)
        held = PolkaFrameFoot.Held(height: height, lowest: limits.lowerBound, notes: carried(over: height, in: size))
    }

    /// The notes laid out as the finger took the edge, as they are seen over a panel `height` high: smaller or larger round the middle of their upper edge.
    private func carried(over height: CGFloat, in size: CGSize) -> PolkaPageMove {
        guard landscape, let sheet, size.width > 0 else { return PolkaPageMove(scale: 1, move: .zero) }
        let scale = sheet.share(in: (size.height - room.above - height) / size.width) / sheet.share
        return PolkaPageMove(scale: scale, move: CGPoint(x: size.width / 2 * (1 - scale), y: room.above * (1 - scale)))
    }
}

/// The notes' sheet over the falling notes, as its page tells it (page-contract.ts `FallSheet`), in shares of the room's width.
struct PolkaFallSheet: Equatable {
    struct Stop: Equatable {
        let room: CGFloat
        let share: CGFloat
    }

    /// How high the highest line is, the two shown, and the highest room two lines have use of.
    let line: CGFloat
    let two: CGFloat
    let most: CGFloat
    /// The sheet's width now.
    let share: CGFloat
    /// How wide it is in what room, straight from one to the next.
    let stops: [Stop]

    init?(_ answer: Any?) {
        func number(_ value: Any?) -> CGFloat? { (value as? NSNumber).map { CGFloat($0.doubleValue) } }
        guard let told = answer as? [String: Any], let line = number(told["line"]), let two = number(told["two"]), let most = number(told["most"]),
              let share = number(told["share"]), share > 0 else { return nil }
        let stops = (told["stops"] as? [[String: Any]] ?? []).compactMap { stop in
            number(stop["room"]).flatMap { room in number(stop["share"]).map { Stop(room: room, share: $0) } }
        }
        guard !stops.isEmpty else { return nil }
        (self.line, self.two, self.most, self.share, self.stops) = (line, two, most, share, stops)
    }

    /// The sheet's share of the width in a room `room` high, as the page lays it out (fall-sheet.ts `shareIn`): under the finger the app draws it between.
    func share(in room: CGFloat) -> CGFloat {
        guard let next = stops.firstIndex(where: { $0.room >= room }) else { return stops[stops.count - 1].share }
        guard next > 0 else { return stops[0].share }
        let (low, high) = (stops[next - 1], stops[next])
        return low.share + (high.share - low.share) * (room - low.room) / (high.room - low.room)
    }
}
