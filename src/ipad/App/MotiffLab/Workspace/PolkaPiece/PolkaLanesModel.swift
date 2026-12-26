import Combine
import Foundation
import QuartzCore

/// The falling notes of the window «Падающие ноты» (brief 4.4.9; canvas B-08): what sounds, coming down onto the keyboard. It owns the
/// lanes' page (RollController), made with the piece's session so that its notes are loaded before they are asked for, and
/// tells it what the player does: the stretch that sounds, round and round for a place, and where the sound is with the time it was there. What the musician does on the lanes goes to the player: led, tapped, a key pressed. Whether
/// the lanes show is PolkaFallingWindow's.
@MainActor
final class PolkaLanesModel {
    let roll = RollController()
    /// The dark theme, as the screen tells it: the lanes are drawn in it.
    var dark = false {
        didSet { if dark != oldValue, prepared { load() } }
    }

    private let piece: OpenPiece
    private let score: ScoreController
    private let player: Player
    private var prepared = false
    /// The semitones from the written notes the lanes were last loaded with.
    private var keyLoaded = 0
    /// The stretch shown; nil while the lanes show none.
    private var stretch: Range<Double>?
    /// It is the piece with no place chosen, which falls once.
    private var once = false
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, score: ScoreController, player: Player) {
        self.piece = piece
        self.score = score
        self.player = player
    }

    /// Follows the player and takes what the musician does on the lanes: `moved` is told after they were led, for the
    /// notes' page to draw the sound's cursor there. Once, with the session's own wiring.
    func wire(moved: @escaping @MainActor () -> Void) {
        player.$tick.sink { [weak self] tick in self?.tell(tick, playing: self?.player.state == .playing) }.store(in: &following)
        player.$state.removeDuplicates().sink { [weak self] state in
            guard let self else { return }
            self.tell(self.player.tick, playing: state == .playing)
        }.store(in: &following)
        player.$selection.removeDuplicates().sink { [weak self] sounding in self?.fall(sounding) }.store(in: &following)
        // Told before the key changes: read on the next turn of the main queue.
        score.keyModel.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.keyChanged() }.store(in: &following)
        roll.playheadMoved = { [weak self] tick in _ = self.map { $0.player.apply($0.once ? .place(tick) : .seekInLoop(tick)) } }
        roll.playheadGestured = { [weak self] gesture in
            self?.player.handle(gesture)
            moved()
        }
        roll.keyPressed = { [weak self] pitch, down in self?.player.press(pitch, down: down) }
        roll.spacePressed = { [weak self] in self?.score.playPressed?() }
    }

    /// The notes loaded before the lanes are asked for, once the piece's own notes are on the screen.
    func prepare() {
        prepared = true
        load()
    }

    /// Shows the lanes of a place, or of the piece with none chosen, which fall `once`; or none (nil).
    func show(_ stretch: Range<Double>?, once: Bool = false) {
        self.stretch = stretch
        self.once = once
        guard stretch != nil else { return roll.bind(nil) }
        prepare()
        tell(player.tick, playing: player.state == .playing)
        fall(player.selection)
    }

    /// The sound's position in words, and what sounds there, for VoiceOver: «4.1, звучат до второй
    /// октавы, ля большой октавы»; the place alone where nothing does.
    func sounding(_ text: UIText) -> String {
        Self.spoken(at: player.barBeats.at(player.tick)?.text ?? "", roll.notes?.sounding(at: player.tick) ?? [], text)
    }

    nonisolated static func spoken(at place: String, _ notes: [RollAnswer.Sounding], _ text: UIText) -> String {
        guard !notes.isEmpty else { return place }
        let names = notes.map { text.format("polkaPiece.lanes.octave.\($0.pitch / RollAnswer.octave)", $0.name) }
        return text.format("polkaPiece.lanes.sounding", place, text.listed(names))
    }

    private func load() {
        keyLoaded = score.semitonesShown
        roll.show(piece.id, semitones: keyLoaded, dark: dark)
    }

    /// The notes and their names in the key shown now, when it is another one.
    private func keyChanged() {
        guard prepared, score.semitonesShown != keyLoaded else { return }
        load()
    }

    private func tell(_ tick: Double, playing: Bool) {
        guard stretch != nil else { return }
        roll.position(RollPosition(tick: tick, playing: playing, at: CACurrentMediaTime()))
    }

    /// The stretch that sounds comes down: the place with the bar before it where that sounds too («+1 перед местом»).
    private func fall(_ sounding: Range<Double>?) {
        guard let stretch else { return }
        roll.bind(sounding ?? stretch, once: once && sounding == nil)
    }
}
