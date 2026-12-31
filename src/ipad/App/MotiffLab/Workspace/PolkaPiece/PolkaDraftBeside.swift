import Combine
import Foundation

/// The piece's recording beside the draft (canvas DR-12, B-36; brief 4.10.8): the stretch where the place sounds, as a wave to check a try by ear,
/// or the notes recognised in it, which are a row of the sheet. The one owner of its sound: it goes round and as fast as the draft's rows do, and
/// one of the two sounds at a time. What it is and what of it shows is the draft's, so music-core keeps it (`drafts.beside`).
@MainActor
final class PolkaDraftBeside {
    /// What it asks of the piece.
    struct Ways {
        /// The recording's sound kept on this iPad.
        let file: (String) -> URL?
        /// Something of it changes, in the fields of `drafts.beside`.
        let change: ([String: Any]) -> Void
        /// «Открыть запись».
        let open: (String) -> Void
        /// What the piece itself plays stops: an answer's bars.
        let hush: () -> Void
        /// Why nothing happened, in words.
        let say: (String) -> Void
    }

    var ways: Ways?
    /// The sheet is to show it anew.
    var changed: (() -> Void)?
    var width: CGFloat = 0

    private let sheet: PolkaDraftSheet
    private let under: PolkaDraftSound
    private let text: UIText
    private var recording: DraftLanesAnswer.Recording?
    /// How loud the recording is, once its sound was read.
    private var wave: RecordingWave?
    /// The recording's sound; nil until it is played first.
    private var player: RecordingPlayer?
    /// It was asked to play while its sound was still being opened.
    private var wanted = false
    private var following: Set<AnyCancellable> = []
    private var telling: Task<Void, Never>?
    private var closed = false

    init(sheet: PolkaDraftSheet, under: PolkaDraftSound, text: UIText) {
        self.sheet = sheet
        self.under = under
        self.text = text
        under.$repeating.sink { [weak self] in self?.player?.turnCycle($0) }.store(in: &following)
        under.player.tempo.$share.sink { [weak self] in self?.player?.tempo.percent = TempoShare.percent($0) }.store(in: &following)
        under.$playing.filter { $0 }.sink { [weak self] _ in
            self?.pause()
            self?.ways?.hush()
        }.store(in: &following)
    }

    /// What the draft has beside now; its wave is read once.
    func take(_ next: DraftLanesAnswer.Recording?) {
        let another = next?.original != recording?.original
        recording = next
        if another {
            telling?.cancel()
            player?.shutdown()
            (player, wave) = (nil, nil)
            if let next { readWave(next.original) }
        }
        if next?.row != nil { pause() }
        holdStretch()
    }

    private func readWave(_ original: String) {
        guard let file = ways?.file(original) else { return }
        Task {
            guard let read = await RecordingWave.read(file), recording?.original == original else { return }
            wave = read
            changed?()
        }
    }

    // MARK: - What the sheet shows of it

    private var length: Int { (wave?.levels.count ?? 0) * (wave?.window ?? 0) }

    /// The stretch with some of the recording round it, so its edges have where to go; the whole of it while there is none.
    private func window() -> DraftSheetShown.Beside.Stretch {
        guard let stretch = recording?.ms else { return .init(from: 0, to: length) }
        let round = Int(Double(stretch.to - stretch.from) * Double(PolkaToolMeasure.besideRound))
        return .init(from: max(0, stretch.from - round), to: wave == nil ? stretch.to + round : max(stretch.to, min(length, stretch.to + round)))
    }

    /// nil with no recording beside.
    var shown: DraftSheetShown.Beside? {
        guard let recording else { return nil }
        let here = ways?.file(recording.original) != nil
        let title = text["polkaDraft.beside"]
        let detail = recording.ms.map { "\(SourceLayers.duration($0.from))–\(SourceLayers.duration($0.to))" } ?? text[here ? "polkaDraft.beside.none" : "polkaDraft.beside.away"]
        let shown = window()
        let columns = max(0, Int(width / PolkaToolMeasure.besideStep))
        return DraftSheetShown.Beside(
            title: title, detail: detail, spoken: "\(title), \(detail)", play: text["polkaDraft.beside.play"], pause: text["polkaDraft.beside.pause"], notes: recording.row != nil,
            views: .init(name: text["polkaDraft.beside.views"], sound: text["polkaDraft.beside.sound"], notes: text["polkaDraft.beside.notes"]),
            pro: recording.heard ? "" : text["polkaDraft.beside.pro"], open: text["polkaDraft.beside.open"],
            pick: recording.ms == nil && wave != nil ? text["polkaDraft.beside.pick"] : "", wave: wave?.columns(columns, from: shown.from, to: shown.to) ?? [],
            shown: shown, stretch: recording.ms.map { .init(from: $0.from, to: $0.to) },
            edges: .init(from: text["polkaDraft.beside.from"], to: text["polkaDraft.beside.to"], earlier: text["polkaDraft.beside.earlier"], later: text["polkaDraft.beside.later"]))
    }

    // MARK: - What is pressed in it

    func press(_ button: DraftEvent.Beside) {
        guard let recording, let ways else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        switch button {
        case .play: play(recording, ways)
        case .sound, .notes: ways.change(["show": button.rawValue])
        case .open: ways.open(recording.original)
        // The whole of it, whose edges the musician then moves.
        case .pick: if length > 0 { move(from: 0, to: length) }
        }
    }

    /// The stretch the musician set.
    func move(from: Int, to: Int) {
        player?.hold(segment: RecordingSegment(start: from, end: to))
        ways?.change(["ms": ["from": from, "to": to]])
    }

    // MARK: - Its sound

    private func holdStretch() {
        guard let player, let stretch = recording?.ms else { return }
        let segment = RecordingSegment(start: stretch.from, end: stretch.to)
        if player.segment != segment { player.hold(segment: segment) }
    }

    /// Plays it in the place of the draft's row, or stops it; the first time its sound is opened.
    private func play(_ recording: DraftLanesAnswer.Recording, _ ways: Ways) {
        if let player {
            if player.ready, player.state != .playing { silence(ways) }
            return player.apply(.press)
        }
        guard let file = ways.file(recording.original) else { return ways.say(text["polkaDraft.beside.away"]) }
        silence(ways)
        let opened = RecordingPlayer()
        (player, wanted) = (opened, true)
        Task {
            await opened.load(file)
            guard player === opened, !closed else { return opened.shutdown() }
            guard opened.ready else {
                player = nil
                return ways.say(text["polkaPiece.soundFailed"])
            }
            opened.turnCycle(under.repeating)
            opened.tempo.percent = TempoShare.percent(under.player.tempo.share)
            holdStretch()
            opened.$state.removeDuplicates().sink { [weak self] _ in self?.tellPlace() }.store(in: &following)
            // Something else was played while it opened: that one stays.
            if wanted { opened.apply(.press) }
        }
    }

    /// All that sounds over the draft but this.
    private func silence(_ ways: Ways) {
        under.pause()
        ways.hush()
    }

    func pause() {
        wanted = false
        if player?.state == .playing { player?.apply(.press) }
    }

    /// The draft goes out of sight, and its sound with it, or comes back.
    func rests(_ on: Bool) {
        if on { wanted = false }
        player?.stands(on)
    }

    /// The sheet is told where the sound is, now and while it plays.
    private func tellPlace() {
        telling?.cancel()
        telling = Task { [weak self] in
            while let self, let player, !Task.isCancelled {
                let playing = player.state == .playing
                sheet.listen(player.heard, playing: playing)
                guard playing else { return }
                try? await Task.sleep(for: DraftPage.listening)
            }
        }
    }

    /// The sheet goes, and the sound with it.
    func close() {
        closed = true
        following = []
        telling?.cancel()
        player?.shutdown()
        player = nil
    }
}
