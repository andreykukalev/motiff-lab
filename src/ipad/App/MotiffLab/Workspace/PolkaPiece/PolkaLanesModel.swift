import Combine
import Foundation
import QuartzCore

/// The falling notes of the window «Падающие ноты» (brief 4.4.9; canvas IN-05 to IN-08): what sounds, coming down onto the keyboard. It owns the
/// lanes' page (RollController), made with the piece's session so that its notes are loaded before they are asked for, and
/// tells it what the player does: the stretch that sounds round and round, its tempo, the place with the time it was
/// there, and whether the notes' names show (`namesSetting`). What the musician does on the lanes goes to the player: led, tapped, a key
/// pressed. With one hand chosen on the shelf only its notes come down. Whether the lanes show is PolkaFallingWindow's.
@MainActor
final class PolkaLanesModel {
    /// Whether the notes' names are written on the lanes: one choice for every piece, kept on this iPad.
    nonisolated static let namesSetting = "roll.noteNames"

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
    /// Whose notes the lanes were last loaded with.
    private var handLoaded = PlayerHands.both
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
        // Told before the tempo changes, as the key is below.
        player.tempo.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.tellTempo() }.store(in: &following)
        // Told before the key changes: read on the next turn of the main queue.
        score.keyModel.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.notesChanged() }.store(in: &following)
        player.$sound.map(\.hands).combineLatest(player.$handsHeld).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.notesChanged() }.store(in: &following)
        DeviceSettings.shared.$values.sink { [weak self] values in self?.roll.showNames(values[Self.namesSetting] != "off") }.store(in: &following)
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

    /// The sound's position in words, and what sounds there, for VoiceOver: «4.1, звучат A большой
    /// октавы, D диез второй октавы»; the place alone where nothing does.
    func sounding(_ text: UIText) -> String {
        Self.spoken(at: player.barBeats.at(player.tick)?.text ?? "", roll.notes?.sounding(at: player.tick) ?? [], text)
    }

    nonisolated static func spoken(at place: String, _ notes: [RollAnswer.Sounding], _ text: UIText) -> String {
        guard !notes.isEmpty else { return place }
        let names = notes.map { text.format("polkaPiece.lanes.octave.\($0.pitch / RollAnswer.octave)", signSaid($0.name, text)) }
        return text.format("polkaPiece.lanes.sounding", place, text.listed(names))
    }

    /// A note's name with its sign as a word: «D диез».
    nonisolated private static func signSaid(_ name: String, _ text: UIText) -> String {
        let signs: [Character: String] = ["♯": "sharp", "♭": "flat", "𝄪": "doubleSharp", "𝄫": "doubleFlat"]
        guard let sign = name.last, let key = signs[sign] else { return name }
        return text.format("polkaPiece.lanes.\(key)", String(name.dropLast()))
    }

    private func load() {
        keyLoaded = score.semitonesShown
        handLoaded = hand
        roll.show(piece.id, semitones: keyLoaded, hand: handLoaded, dark: dark)
    }

    /// Whose notes come down: the hand chosen on the shelf, where the piece's notes tell the hands apart.
    private var hand: PlayerHands { PolkaPieceHands.sounding(player.sound.hands, apart: player.handsHeld.canSeparate) }

    /// The notes and their names in the key and of the hand chosen now, when either is another one.
    private func notesChanged() {
        guard prepared, score.semitonesShown != keyLoaded || hand != handLoaded else { return }
        load()
        fall(player.selection)
    }

    private func tell(_ tick: Double, playing: Bool) {
        guard stretch != nil else { return }
        roll.position(RollPosition(tick: tick, playing: playing, at: CACurrentMediaTime()))
    }

    /// The stretch that sounds comes down: the place with the bar before it where that sounds too («+1 перед местом»), else
    /// the piece, once. The place begins where it was chosen: a note of the bar before it is not in it.
    private func fall(_ sounding: Range<Double>?) {
        guard let stretch else { return }
        tellTempo()
        let span = sounding ?? stretch
        roll.bind(span, once: once && sounding == nil, from: once ? nil : stretch.lowerBound)
    }

    /// The tempo the stretch starts at, as it is played now; the lanes fit their scale to it at a bar line (`falling-notes.ts`).
    private func tellTempo() {
        guard let stretch, let pace = player.pace(at: stretch.lowerBound) else { return }
        roll.tempo(pace)
    }
}
