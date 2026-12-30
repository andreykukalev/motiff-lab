import Combine
import UIKit

/// «Назад» and «вперёд» on the clean paper beside the notes, opposite the hand that writes (kit rules, «Стилус без панелей»;
/// behavior.md, 4.11.9; canvas ST-02, ST-03, ST-19): whether they show, at which side, and how far from their place, where a
/// margin note's sign or a bookmark stands there. The eraser's sign has its place under them. They come with a step of the
/// pen's (`show`) and go with the sound, another page and the kit's time after the last step; while VoiceOver runs they do not go with time.
/// They never move while they show. What they take back is the pen's (`PenModel.canUndo`), drawn by PolkaStylusMargin.
@MainActor
final class StylusMargin: ObservableObject {
    static let leftHandKey = "motiff.stylus.leftHand"

    /// The view of the notes: its size, and how far down in it «назад» has its place.
    struct Sheet: Equatable {
        let size: CGSize
        let middle: CGFloat
    }

    @Published private(set) var shows = false
    /// The margin they stand on: the right one for the left hand.
    @Published private(set) var onRight: Bool
    /// How far below their place they stand (above it under 0).
    @Published private(set) var shift: CGFloat = 0
    /// The notes' view and the height of the place of «назад» in it; nil before the view lays them out.
    private var sheet: Sheet?
    /// The first of the boxes, in the notes' view, that is clear of the page's signs.
    var clear: ([CGRect]) async -> Int = { _ in 0 }
    /// The hand of the last stroke that told one, kept on this iPad.
    private var leans: Bool
    /// The hand the musician writes with: what they said in «Настройки», else what the stylus told.
    var leftHand: Bool { WritingHand.chosen(in: defaults).isLeft ?? leans }
    private var choosing: AnyCancellable?
    /// The sheet went to a step taken back or done again since the stylus last wrote: another page is not the musician's turn.
    private(set) var went = false
    private var going: Task<Void, Never>?
    private let defaults: UserDefaults
    private let stays: TimeInterval

    init(defaults: UserDefaults = .standard, stays: TimeInterval = PolkaStylusMeasure.backStays) {
        self.defaults = defaults
        self.stays = stays
        leans = defaults.bool(forKey: Self.leftHandKey)
        onRight = WritingHand.chosen(in: defaults).isLeft ?? leans
        choosing = NotificationCenter.default.publisher(for: WritingHand.changed).sink { [weak self] _ in Task { await self?.place() } }
    }

    /// The stylus writes, leaning so (`InkGesture.lean`): a right hand holds its barrel to the right of its tip.
    func writes(leaning lean: Double) {
        went = false
        guard abs(lean) >= InkGesture.leansFrom, leans != (lean < 0) else { return }
        leans = lean < 0
        defaults.set(leans, forKey: Self.leftHandKey)
    }

    /// A step was made, taken back or done again: they show, for the kit's time from now.
    func show() async {
        if !shows {
            await place()
            shows = true
        }
        going?.cancel()
        going = Task { [weak self, stays] in
            try? await Task.sleep(for: .seconds(stays))
            if !Task.isCancelled, !UIAccessibility.isVoiceOverRunning { self?.shows = false }
        }
    }

    /// The sound starts: they go.
    func hide() {
        going?.cancel()
        shows = false
    }

    /// The sheet goes to the step taken back or done again.
    func sheetGoes() {
        went = true
    }

    /// Another page shows: they go, unless the sheet went there for them; the eraser's sign finds its place on it.
    func pageTurned() async {
        if !went { hide() }
        if !shows { await place() }
    }

    /// The notes' view was laid out, or has another size: they find their place on it.
    func lies(on sheet: Sheet) {
        guard sheet != self.sheet else { return }
        self.sheet = sheet
        Task { await place() }
    }

    /// The middle of the button `below` places under «назад», on a sheet: inside it whole.
    func place(_ below: CGFloat, on sheet: Sheet) -> CGPoint {
        CGPoint(x: onRight ? sheet.size.width - PolkaStylusMeasure.backEdge : PolkaStylusMeasure.backEdge,
                y: Self.height(shift, on: sheet) + below * PolkaStylusMeasure.backStep)
    }

    /// How far down the notes «назад» stands, for the hint beside it; nil before they are laid out.
    var beside: CGFloat? { sheet.map { Self.height(shift, on: $0) } }

    /// How far from «назад» the outer edges of the two beside it are.
    private static let reach = PolkaStylusMeasure.backStep + PolkaSize.touchMin / 2

    /// How far down the sheet «назад» stands, `shift` from its place: all three whole on it.
    private static func height(_ shift: CGFloat, on sheet: Sheet) -> CGFloat {
        min(max(sheet.middle + shift, reach), max(sheet.size.height - reach, reach))
    }

    /// Takes the side of the hand and the nearest place to theirs that is clear of the page's signs, the eraser's under them too.
    func place() async {
        onRight = leftHand
        guard let sheet else { return }
        let step = PolkaStylusMeasure.backStep
        let across = place(0, on: sheet).x - PolkaSize.touchMin / 2
        let shifts = [0, -step, step, -2 * step, 2 * step].filter { $0 == 0 || Self.height($0, on: sheet) == sheet.middle + $0 }
        let boxes = shifts.map { CGRect(x: across, y: Self.height($0, on: sheet) - Self.reach, width: PolkaSize.touchMin, height: 2 * Self.reach) }
        let found = await clear(boxes)
        shift = shifts.indices.contains(found) ? shifts[found] : 0
    }
}
