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

    /// How the stretch shown falls: a place round and round, a place once, or the whole piece with no place chosen.
    enum Course {
        case round, placeOnce, piece
    }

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
    private var course = Course.round
    /// The place sounded once to its end: the lanes stand there while the cursor is back at its start, until either goes on.
    private var atEnd = false
    /// The player's tick last told.
    private var last: Double = 0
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
        roll.playheadMoved = { [weak self] tick in self?.tapped(at: tick) }
        roll.playheadGestured = { [weak self] gesture in
            self?.led(gesture)
            moved()
        }
        player.ended.sink { [weak self] in self?.cameToEnd() }.store(in: &following)
        roll.keyPressed = { [weak self] pitch, down in self?.player.press(pitch, down: down) }
        roll.spacePressed = { [weak self] in self?.score.playPressed?() }
    }

    /// The notes loaded before the lanes are asked for, once the piece's own notes are on the screen.
    func prepare() {
        prepared = true
        load()
    }

    /// Shows the lanes of a place or of the whole piece, falling as `course` says; or none (nil).
    func show(_ stretch: Range<Double>?, _ course: Course = .round) {
        self.stretch = stretch
        self.course = course
        atEnd = false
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
        let names = notes.map { text.format("polkaPiece.lanes.octave.\($0.pitch / RollAnswer.octave)", NoteNaming.said($0.name, text)) }
        return text.format("polkaPiece.lanes.sounding", place, text.listed(names))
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
        let start = player.selection?.lowerBound ?? 0
        atEnd = atEnd && Self.stands(atEndWith: tick, playing: playing, last: last, start: start)
        last = tick
        guard !atEnd else { return }
        roll.position(RollPosition(tick: tick, playing: playing, at: CACurrentMediaTime()))
    }

    /// Whether the lanes still stand at the place's end: the sound does not play, and the cursor is where the sound left it
    /// or back at the place's `start`.
    nonisolated static func stands(atEndWith tick: Double, playing: Bool, last: Double, start: Double) -> Bool {
        !playing && (abs(tick - last) < 1 || abs(tick - start) < 1)
    }

    /// The sound stopped of itself: at the place's end, unless it went on past the place or notes heard in its stead ended.
    private func cameToEnd() {
        guard course == .placeOnce, !player.hearingAlone, let stretch, last <= stretch.upperBound else { return }
        atEnd = true
        roll.position(RollPosition(tick: stretch.upperBound, playing: false, at: CACurrentMediaTime()))
    }

    /// The sound goes where the lanes were tapped; to the place's start they come from its end though the cursor is there already.
    private func tapped(at tick: Double) {
        atEnd = false
        player.apply(course == .piece ? .place(tick) : .seekInLoop(tick))
        if abs(player.tick - tick) < 1 { tell(player.tick, playing: player.state == .playing) }
    }

    /// The lanes taken, led or let go. Led from the place's end, the sound goes there from its start without what lies between.
    private func led(_ gesture: PlayheadGesture) {
        guard atEnd, case .move(let tick) = gesture else { return player.handle(gesture) }
        atEnd = false
        player.handle(.place(tick))
    }

    /// The stretch comes down: the piece, or a place, with the bar before it where that sounds too («+1 перед местом»).
    /// The place begins where it was chosen: a note of the bar before it is not in it.
    private func fall(_ sounding: Range<Double>?) {
        guard let stretch else { return }
        tellTempo()
        guard course != .piece else { return roll.bind(stretch, once: true) }
        roll.bind(sounding ?? stretch, once: course == .placeOnce, from: stretch.lowerBound)
    }

    /// The tempo the stretch starts at, as it is played now; the lanes fit their scale to it at a bar line (`falling-notes.ts`).
    private func tellTempo() {
        guard let stretch, let pace = player.pace(at: stretch.lowerBound) else { return }
        roll.tempo(pace)
    }
}
