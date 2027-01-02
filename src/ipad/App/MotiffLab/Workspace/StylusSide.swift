import Combine
import Foundation

/// The side of the screen that what stands for the stylus keeps, opposite the hand that writes (behavior.md, 4.11.9; canvas ST-02, ST-19):
/// the pencil's sign with «назад» and «вперёд», and the palette's arc. The hand is what the musician said in «Настройки», else what the
/// stylus's lean told last, kept on this iPad. The side never changes while it is seen: it is taken as the pencil is turned on (`settle`)
/// and as the musician chooses.
@MainActor
final class StylusSide: ObservableObject {
    static let leftHandKey = "motiff.stylus.leftHand"

    /// What stands for the stylus is at the right: the left hand writes.
    @Published private(set) var onRight: Bool
    private var leans: Bool
    private var choosing: AnyCancellable?
    private let defaults: UserDefaults
    var leftHand: Bool { WritingHand.chosen(in: defaults).isLeft ?? leans }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        leans = defaults.bool(forKey: Self.leftHandKey)
        onRight = WritingHand.chosen(in: defaults).isLeft ?? leans
        choosing = NotificationCenter.default.publisher(for: WritingHand.changed).sink { [weak self] _ in Task { self?.settle() } }
    }

    /// The stylus writes, leaning so (`InkGesture.lean`): a right hand holds its barrel to the right of its tip.
    func writes(leaning lean: Double) {
        guard abs(lean) >= InkGesture.leansFrom, leans != (lean < 0) else { return }
        leans = lean < 0
        defaults.set(leans, forKey: Self.leftHandKey)
    }

    func settle() {
        if onRight != leftHand { onRight = leftHand }
    }
}
