import SwiftUI

/// The three hints of the first minutes on Für Elise (v1.12 plan item 5, the lead's decision 2), in their order, one at a
/// time: a tap where to listen from, then Play; a drag in Select; Insights on what was selected. Since v1.14 (plan item 5)
/// one more, apart from the three, on the first draft's view: a tap on a place's label opens its card.
enum FirstHint: String, CaseIterable, Sendable {
    case play, select, insights
    case place

    /// Für Elise's three, in their order; the draft's hint is not one of them.
    static let onExample: [FirstHint] = [.play, .select, .insights]

    var icon: String {
        switch self {
        case .play: "play"
        case .select: "select"
        case .insights: "insight"
        // The selection's «Черновик»'s icon: the hint is the draft's.
        case .place: "assemble"
        }
    }

    /// Its words, which point at the control or gesture.
    func words(_ text: UIText) -> String {
        switch self {
        case .play: text["hints.play"]
        case .select: text["hints.select"]
        case .insights: text["hints.insights"]
        case .place: text["hints.place"]
        }
    }
}

/// The one owner of which first hints are gone on this iPad (CLAUDE.md rule 3): each goes for good once its ✕ is pressed
/// or the player does what it says, whether it was the one shown or not; «Показать подсказки снова» in «Жесты»
/// (`GesturesSheet`) brings all three back, and the draft's (v1.14). Kept in the device's settings, never in a project file
/// or online. The three show only on the example piece (`onExample`), never on the player's own pieces, the draft's on
/// any draft's view (`DraftAssemblyPill`); the strip that shows them is `FirstHintStrip`.
@MainActor
final class FirstHints: ObservableObject {
    static let shared = FirstHints()
    /// The hints gone, by name (the walk launches with all of them here, so only its hints' journey sees them).
    static let doneKey = "motiff.firstHints.done"

    @Published private(set) var done: Set<FirstHint>
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        done = Set((defaults.stringArray(forKey: Self.doneKey) ?? []).compactMap(FirstHint.init(rawValue:)))
    }

    /// Für Elise's hint to show now: the first of the three not gone; nil once all three are.
    var current: FirstHint? {
        current(in: FirstHint.onExample)
    }

    /// The hint of `order` to show now: the first not gone; nil once all of them are.
    func current(in order: [FirstHint]) -> FirstHint? {
        order.first { !done.contains($0) }
    }

    /// The hint gone for good, kept on this iPad at once.
    func finish(_ hint: FirstHint) {
        guard !done.contains(hint) else { return }
        done.insert(hint)
        defaults.set(FirstHint.allCases.filter(done.contains).map(\.rawValue), forKey: Self.doneKey)
    }

    /// «Показать подсказки снова»: all three come back, from the first, on the example piece, and the draft's.
    func showAgain() {
        done = []
        defaults.removeObject(forKey: Self.doneKey)
    }

    /// Whether the piece is the example piece as the app gives it: its notes imported from the app's own Für Elise, known
    /// by the file's name (`OpenPiece.exampleFileName`) and its size in bytes (music-core gives the imported file's length,
    /// no fingerprint), from no folder, opened as itself, not a view shown over it, a PDF or a recording. So a demo opened
    /// before v1.12 or on another iPad has them too, and a piece the player brought never does, even a file of theirs
    /// named as the example's (E-first-5).
    static func onExample(_ piece: OpenPiece) -> Bool {
        guard !piece.shownOnly, piece.draft == nil, !piece.isDocument, piece.recording == nil, let own = piece.own,
              let bytes = exampleBytes else { return false }
        return own.originals.contains { original in
            original.id == OriginalEntry.sourceFileId && original.fileName == OpenPiece.exampleFileName && original.folder == nil
                && original.bytes == bytes
        }
    }

    /// The size of the example the app carries, read once: the screen asks at every render.
    private static let exampleBytes: Int64? = OpenPiece.example.map { Int64($0.data.count) }
}
