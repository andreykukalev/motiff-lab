import Foundation

/// A choice of the list «Тактов в строке» (canvas NE-31).
enum LinesChoice: Hashable, Sendable {
    case now, source, usual
    case bars(Int)

    /// The choice as `lines.set` takes it.
    var fields: [String: Any] {
        switch self {
        case .now: ["choice": "now"]
        case .source: ["choice": "source"]
        case .usual: ["choice": "usual"]
        case .bars(let bars): ["choice": "bars", "barsInLine": bars]
        }
    }

    init(_ answer: LinesAnswer) {
        self = switch answer.choice {
        case .now: .now
        case .source: .source
        case .usual: .usual
        case .bars: .bars(answer.barsInLine ?? 0)
        }
    }
}

/// «Тактов в строке» and «Такты» of the piece on the screen (brief 4.2.7, decision record 0047): what music-core keeps of
/// them with the piece, and which numbers of bars in a line its notes leave room for. It only asks and tells: the notes are
/// laid out again by the screen (`PolkaPieceSession.choose`).
@MainActor
final class PieceLinesModel: ObservableObject {
    /// The piece's lines as music-core last answered them; nil until «Ещё» read them.
    @Published private(set) var answer: LinesAnswer?
    /// The numbers offered, and whether the notes keep apart at each; none until they are measured.
    @Published private(set) var numbers: [PieceLayout.Number] = []
    /// Where the view is while the notes are laid out on other lines.
    let place = KeptPlace<(place: ViewAnchor?, zoom: Double, left: Double)>()
    private var piece: Int32?

    var chosen: LinesChoice? { answer.map(LinesChoice.init) }

    /// Another piece: nothing of the last one's is kept.
    func open() {
        answer = nil
        numbers = []
        piece = nil
    }

    /// Reads the piece's lines, then measures its notes for the numbers; asked as «Ещё» opens, so both are of the notes as
    /// they are now. Nothing for a piece only shown over another, which has no choice of its own.
    func read(_ piece: OpenPiece) async {
        guard !piece.shownOnly else { return open() }
        self.piece = piece.id
        let read = await PieceCore(piece: piece.id).lines().value
        guard self.piece == piece.id else { return }
        answer = read
        let id = piece.id, title = piece.title
        let measured = await MusicCore.run { PieceLayout.numbers(piece: id, title: title, language: AppLanguage.current) }
        guard self.piece == piece.id else { return }
        numbers = measured
    }

    /// Other lines, kept with the piece at once; false when they are the ones shown, when the notes would run together on
    /// them, and when music-core refuses them.
    func choose(_ choice: LinesChoice, on piece: Int32) async -> Bool {
        guard let answer, choice != LinesChoice(answer) else { return false }
        if case .bars(let bars) = choice, !numbers.contains(where: { $0.bars == bars && $0.fits }) { return false }
        return await set(choice.fields, on: piece)
    }

    /// «Ровные» or «Плотные», kept with the piece at once; false as for its lines.
    func choose(_ spacing: LinesAnswer.Spacing, on piece: Int32) async -> Bool {
        guard answer?.spacing != spacing else { return false }
        return await set(["spacing": spacing.rawValue], on: piece)
    }

    private func set(_ fields: [String: Any], on piece: Int32) async -> Bool {
        guard let set = await PieceCore(piece: piece).setLines(fields).value else { return false }
        if self.piece == piece { answer = set }
        return true
    }
}
