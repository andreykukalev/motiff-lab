import Combine
import Foundation
import QuartzCore

/// The falling notes of «Крупно» (brief 4.4.9; canvas B-08): what sounds, coming down onto the keyboard. It owns the
/// lanes' page (RollController), made with the piece's session so that its notes are loaded before they are asked for, and
/// tells it what the player does: the stretch that sounds round and round, its tempo, the place with the time it was
/// there, and the reference notes' names in it. What the musician does on the lanes goes to the player: led, tapped, a key
/// pressed. Whether the lanes show is PolkaRhythmModel's.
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
    /// The place «Крупно» shows as lanes; nil while it shows none.
    private var place: Range<Double>?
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
        // Told before the tempo changes, as the key is below.
        player.tempo.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.tellTempo() }.store(in: &following)
        // Told before the key changes: read on the next turn of the main queue.
        score.keyModel.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.keyChanged() }.store(in: &following)
        roll.playheadMoved = { [weak self] tick in _ = self?.player.apply(.seekInLoop(tick)) }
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

    /// Shows a place's lanes, or none (nil).
    func show(_ place: Range<Double>?) {
        self.place = place
        guard place != nil else { return roll.bind(nil) }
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
        fall(player.selection)
    }

    private func tell(_ tick: Double, playing: Bool) {
        guard place != nil else { return }
        roll.position(RollPosition(tick: tick, playing: playing, at: CACurrentMediaTime()))
    }

    /// The stretch that sounds comes down: the place with the bar before it where that sounds too («+1 перед местом»).
    private func fall(_ sounding: Range<Double>?) {
        guard let place else { return }
        tellTempo()
        let span = sounding ?? place
        roll.bind(span)
        Task { await name(span) }
    }

    /// The reference notes of the stretch read from music-core (brief 4.5.9: only theirs are named), in the key shown.
    private func name(_ span: Range<Double>) async {
        let anchors = await PieceCore(piece: piece.id).anchors(of: span, moved: score.semitonesShown)
        // Another place chosen while music-core answered: its own answer names it.
        guard place != nil, span == (player.selection ?? place) else { return }
        roll.name(anchors)
    }

    /// The tempo the place starts at, as it is played now; the lanes fit their scale to it at a bar line (`falling-notes.ts`).
    private func tellTempo() {
        guard let place, let pace = player.pace(at: place.lowerBound) else { return }
        roll.tempo(pace)
    }
}
