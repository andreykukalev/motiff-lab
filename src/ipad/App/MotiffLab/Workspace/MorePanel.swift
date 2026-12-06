import SwiftUI

/// More, from the bar: what went wrong, if anything did, then actions only (v1.12, the lead's decision 4): Check for a piece
/// with flags, Sources, Piece DNA, the question about the piece and the Circle (in the bar until v1.11, plan item 1),
/// «Жесты» (v1.12, `GesturesSheet`) and Settings. No switch: the layers of marks are «Вид»'s alone since v1.11 (the lead's
/// decision 3), «Мои правки» too since v1.12 (`ScoreBar`, `EditsLayerSection`), and the credits are Settings · About's (`Licences`).
struct MorePanel: View {
    /// Check, for More's way to it.
    @ObservedObject var checkModel: CheckModel
    let text: UIText
    let problem: String?
    let openCheck: () -> Void
    /// Sources; nil on a view shown over the piece, which has none.
    let openVersions: (() -> Void)?
    let openSettings: () -> Void
    let openDna: () -> Void
    let askAboutPiece: () -> Void
    /// The Reference's circle of fifths; nil where there is none.
    let openReference: (() -> Void)?
    /// «Жесты»: the gestures of the notes and the first hints again.
    let openGestures: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            if let problem {
                Text(problem)
                    .dsType(.label)
                    .foregroundStyle(Color.ds("danger"))
            }
            if checkModel.check.hasEntries {
                let word = checkModel.check.open > 0 ? text.count("check.toReview", checkModel.check.openBars.count) : text["check.title"]
                MoreItem(icon: "check", word: word, action: openCheck)
                Rectangle().fill(Color.ds("hairline")).frame(height: 1)
            }
            // The piece's sources (0030): its originals and the notes read from them.
            if let openVersions {
                MoreItem(icon: "sources", word: text["sources.title"], action: openVersions)
            }
            // Piece DNA, the map of the whole piece, and the assistant on the whole piece (testing items 22, 23).
            MoreItem(icon: "dna", word: text["dna.title"], action: openDna)
            MoreItem(icon: "note", word: text["ask.aboutPiece"], action: askAboutPiece)
            // The Circle, the circle with a sharp: the circle of fifths and the keys.
            if let openReference {
                MoreItem(icon: "keysig", word: text["reference.open"], action: openReference)
                    .accessibilityHint(text["reference.openHint"])
            }
            MoreItem(icon: "info", word: text["gestures.title"], action: openGestures)
            Rectangle().fill(Color.ds("hairline")).frame(height: 1)
            MoreItem(icon: "settings", word: text["settings.all"], action: openSettings)
        }
        .padding(CGFloat.ds("s-4"))
        .frame(width: ScoreScreen.popoverWidth, alignment: .leading)
        .presentationCompactAdaptation(.popover)
    }
}
