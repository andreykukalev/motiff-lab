import Combine
import Foundation

/// The sheet of one chord (brief 4.7.17; canvas B-18): the one owner of the bar it is of, of what sounds there and what the app says of it
/// (`sheet`), and of the chord the musician puts together (`chosen`). Nothing stands in the piece until they set it; what they set is kept as
/// theirs (PolkaOwnReading), and the app's reading comes back at their word.
@MainActor
final class PolkaOwnChord: ObservableObject {
    struct Bar: Equatable {
        let address: BarSpan
        let ticks: Range<Double>
    }

    @Published private(set) var bar: Bar?
    /// nil until it is read.
    @Published private(set) var sheet: OwnChordAnswer?
    @Published var chosen: ChordChoice?
    private let piece: OpenPiece
    private let player: Player
    private let own: PolkaOwnReading
    private var reading: Task<Void, Never>?
    /// The sheet being read opens anew, also where another reading takes the place of the one that was to open it.
    private var opensAnew = false
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece, player: Player, own: PolkaOwnReading) {
        self.piece = piece
        self.player = player
        self.own = own
        // On the next turn: the key is set by then. What was being put together is named in the key before.
        player.$sound.map(\.semitones).removeDuplicates().dropFirst().receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.read(anew: true) }.store(in: &following)
        own.$changes.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.read(anew: false) }.store(in: &following)
    }

    /// The musician's chord in the bar is the one put together.
    var stands: Bool { sheet?.own != nil && sheet?.own?.chord == chosen }

    /// «Am» as it is put together; empty until the sheet is read.
    var symbol: String {
        guard let sheet, let chosen else { return "" }
        return PolkaChordParts.symbol(step: chosen.step, alter: chosen.alter, suffix: sheet.types.first { $0.type == chosen.type }?.suffix)
    }

    /// The sheet of the bar printed `number`.
    func open(bar number: Int) {
        let address = BarSpan(number, number)
        guard let ticks = player.barBeats.ticks(of: address) else { return }
        bar = Bar(address: address, ticks: ticks)
        sheet = nil
        chosen = nil
        read(anew: true)
    }

    /// Reads the bar's sheet; `anew` opens it with the chord that stands there, or the app's.
    private func read(anew: Bool) {
        guard let bar else { return }
        reading?.cancel()
        opensAnew = opensAnew || anew
        reading = Task { [weak self, calls = HarmonyCalls(core: PieceCore(piece: piece.id)), semitones = player.sound.semitones] in
            let answer = await calls.chord(at: bar.ticks, semitones: semitones)
            guard let self, !Task.isCancelled, let answer else { return }
            sheet = answer
            if opensAnew || chosen == nil { chosen = answer.first }
            opensAnew = false
        }
    }

    /// The chord put together set in the bar. Changes the musician's own reading.
    func put() {
        guard let bar, let chosen else { return }
        put(chosen, at: bar.ticks)
    }

    /// `chord` set at a place, as at one with the same notes. Changes the musician's own reading.
    func put(_ chord: ChordChoice, at place: Range<Double>) {
        change(["chord": ["places": [HarmonyCalls.fields(place)], "step": chord.step, "alter": chord.alter, "type": chord.type],
                "now": ISO8601DateFormatter().string(from: Date())])
    }

    /// «Вернуть прочтение приложения». Changes the musician's own reading.
    func clear() {
        guard let bar else { return }
        change(["clearChord": HarmonyCalls.fields(bar.ticks)]) { [weak self] in
            // The sheet opens anew with what the app reads.
            self?.read(anew: true)
        }
    }

    private func change(_ fields: [String: Any], then: @escaping () -> Void = {}) {
        guard piece.triesChange() else { return }
        Task { [own] in
            if await own.editChord(fields) { then() }
        }
    }
}

/// A chord's symbol by its parts, as the musician puts one together: the same in every language.
enum PolkaChordParts {
    private static let letters = ["C", "D", "E", "F", "G", "A", "B"]
    private static let accidentals = [0: "", 1: "♯", -1: "♭"]

    /// The roots from C.
    static let roots = letters.enumerated().map { PolkaOption(value: $0, title: $1) }

    @MainActor static func signs(_ text: UIText) -> [PolkaOption<Int>] {
        [0, 1, -1].map { PolkaOption(value: $0, title: $0 == 0 ? text["polkaDraft.chord.sign.none"] : accidentals[$0] ?? "") }
    }

    /// «Am», «E♭7».
    static func symbol(step: Int, alter: Int, suffix: String?) -> String {
        (letters.indices.contains(step) ? letters[step] : "") + (accidentals[alter] ?? "") + (suffix ?? "")
    }
}
