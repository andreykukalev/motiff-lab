import Combine
import Foundation

/// «Запись и вы» (canvas ZV-27, ZV-28; behavior.ru.md, the recording): the musician records themselves at the segment while the recording is silent, and then
/// the segment and their own playing sound one after the other, over and over, until stopped. The takes are the notes' own machinery (`PolkaTakes`)
/// with a list of this recording's own; the recording's half is its player's. Nothing is compared or rated, and nothing leaves this iPad.
/// Here is whose turn it is and what ends the two: a stop, a touch of the wave, another segment, a call, the take deleted, the screen left.
@MainActor
final class PolkaRecordingTurns: ObservableObject {
    enum Turn {
        case recording, you
    }

    let takes = PolkaTakes()
    /// Who sounds now of the two; nil while they do not sound by turns.
    @Published private(set) var turn: Turn?
    /// The earlier take chosen to be heard with the recording; nil: the newest.
    @Published private var chosen: String?
    /// The screen's panel is to open: a take was made, or something went wrong.
    let opens = PassthroughSubject<Void, Never>()
    /// The take being made is to sound with the recording once it is kept; not after the app left meanwhile.
    private var goesOn = false
    /// «Цикл» as the musician has it, put back after the two.
    private var cycle = false
    private let player: RecordingPlayer
    private let sounds: PolkaRecordingSounds
    private let text: UIText
    weak var screen: PolkaRecordingPlacing?
    private var following: Set<AnyCancellable> = []

    init(player: RecordingPlayer, sounds: PolkaRecordingSounds, text: UIText) {
        self.player = player
        self.sounds = sounds
        self.text = text
        takes.stopNotes = { [player] in
            if player.state == .playing { player.apply(.press) }
        }
        takes.playNotes = { [weak self] _ in self?.hear(from: .recording) }
        takes.tell = { [weak self] _ in
            guard let self else { return }
            screen?.show(PolkaSessionNotice(text: self.text["polkaRecording.turns.removed"], offer: .putTakeBack))
        }
        follow()
    }

    /// The takes of the recording `original` of the piece. Once.
    func wire(_ original: String, of piece: OpenPiece) {
        takes.wire(recording: original, of: piece, segment: { [player] in player.segment?.whole })
    }

    /// What ends the two or goes on with them; each is read on the next turn of the main queue, once the change is made.
    private func follow() {
        takes.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &following)
        player.$halt.compactMap { $0 }.receive(on: DispatchQueue.main).sink { [weak self] halt in self?.halted(halt) }.store(in: &following)
        player.$segment.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.segmentChanged() }.store(in: &following)
        takes.sound.$playing.filter { $0 == nil }.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.takeSilent() }.store(in: &following)
        takes.$made.compactMap { $0 }.filter(\.kept).receive(on: DispatchQueue.main).sink { [weak self] made in self?.kept(made.take) }.store(in: &following)
        takes.$problem.compactMap { $0 }.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.opens.send() }.store(in: &following)
        takes.run.$stage.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.stood() }.store(in: &following)
    }

    // MARK: - The takes

    /// The segment the two are of.
    private var stretch: Range<Int>? { player.segment?.whole }

    /// The takes of the segment, the newest first; with none every take of the recording. An edge moved a little later leaves a segment its
    /// takes: those that share half of the longer of the two with it.
    var own: [Take] { Self.takes(takes.list.all, of: stretch) }

    nonisolated static func takes(_ all: [Take], of stretch: Range<Int>?) -> [Take] {
        guard let stretch else { return all }
        return all.filter { take in
            guard let moments = take.moments else { return false }
            return 2 * moments.clamped(to: stretch).count >= max(moments.count, stretch.count)
        }
    }

    /// The take heard with the recording; nil with no segment, or none recorded at it.
    var you: Take? {
        guard stretch != nil else { return nil }
        let own = own
        return own.first { $0.id == chosen } ?? own.first
    }

    /// The other takes.
    var earlier: [Take] {
        let you = you
        return own.filter { $0.id != you?.id }
    }

    /// A take is about to begin or on: the recording is silent, and all but the time and «Стоп» goes.
    var recording: Bool { takes.run.stage != .none }

    // MARK: - Recording

    /// Why the musician cannot record themselves: the sound, a piece only shown, or no whole segment.
    var recordWaits: String? {
        screen?.soundWaits ?? (takes.piece == nil ? text["polkaPiece.takes.shownOnly"] : stretch == nil ? text["polkaRecording.turns.noSegment"] : nil)
    }

    /// «Записать себя»: the plate of one sound goes, the recording falls silent and the take begins, with no count.
    func record() {
        guard recordWaits == nil, !recording else { return }
        sounds.close()
        end()
        goesOn = true
        takes.toggleRecording()
    }

    /// «Стоп»: the take is kept, the panel opens and the two sound by turns. Before the first moment recorded it calls the take off.
    func stop() {
        let made = takes.recording
        takes.stopOnPlaque()
        if made { opens.send() }
    }

    private func kept(_ take: Take) {
        guard takes.made?.take.id == take.id else { return }
        takes.closeMade()
        chosen = nil
        if goesOn { hear(from: .recording) }
    }

    /// A call took the microphone: the take ends there and is kept, and nothing sounds by itself after it.
    private func stood() {
        guard takes.paused else { return }
        takes.toggleRecording()
        opens.send()
    }

    // MARK: - By turns

    /// The recording's segment and the take one after the other, begun with `first`. Changes what plays; «Цикл» is off meanwhile.
    func hear(from first: Turn) {
        guard let stretch, let you, !recording else { return end() }
        if turn == nil { cycle = player.cycle }
        turn = first
        switch first {
        case .recording:
            takes.stopPlaying()
            player.playOnce(RecordingSegment(start: stretch.lowerBound, end: stretch.upperBound))
            guard player.state != .playing else { return }
            end()
            screen?.tellBusy()
        case .you:
            takes.compare(you)
        }
    }

    /// «Слушать по очереди с записью» of an earlier take.
    func hear(with take: Take) {
        chosen = take.id
        hear(from: .recording)
    }

    /// Play while the panel is open: starts the two, or stops them. False where it is the recording's own.
    func press() -> Bool {
        if turn != nil {
            stopSounding()
            return true
        }
        guard takes.listed, you != nil, player.state != .playing else { return false }
        hear(from: .recording)
        return true
    }

    /// The two stop where they are.
    func stopSounding() {
        guard turn != nil else { return }
        if player.state == .playing { player.apply(.press) }
        end()
    }

    /// An earlier take's Play: it sounds by itself, or stops.
    func hearAlone(_ take: Take) {
        let sounds = turn == nil && takes.playing == take.id
        stopSounding()
        if sounds { takes.stopPlaying() } else { takes.play(take) }
    }

    /// «Удалить»; the two of which it is one stop.
    func remove(_ take: Take) {
        if take.id == you?.id { stopSounding() }
        takes.remove(take)
    }

    /// No more by turns: the take is silent, a recording that sounds goes on as before the two, with «Цикл» as it was.
    func end() {
        takes.stopPlaying()
        guard turn != nil else { return }
        turn = nil
        player.turnCycle(cycle)
    }

    /// The plate «Один звук» opens, and the two sound no more.
    func listenByOne() {
        end()
        sounds.show()
    }

    /// The screen went or the app left it: a take on is kept, and nothing sounds on.
    func leave() {
        goesOn = false
        stopSounding()
        takes.leave()
    }

    private func halted(_ halt: RecordingHalt) {
        guard turn == .recording, player.halt == halt else { return }
        if halt == .ended { hear(from: .you) } else { end() }
    }

    /// The segment is another one, or none.
    private func segmentChanged() {
        chosen = nil
        end()
    }

    /// A take ended with nothing after it: it was stopped, deleted, taken by a call or could not be read.
    private func takeSilent() {
        if turn == .you, takes.playing == nil { end() }
    }
}
