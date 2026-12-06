import SwiftUI

/// More, from the bar: Check for a piece with flags, Sources, Piece DNA, the question about the piece and the Circle (in the
/// bar until v1.11, plan item 1), «Жесты» (v1.12, `GesturesSheet`), «Мои правки», Settings, what the app owes the piano, the guitar (v1.9) and the engraving
/// (CC BY 3.0 asks for the piano's credit wherever it plays), and what went wrong, if anything did. The layers of marks
/// are «Вид»'s alone since v1.11 (the lead's decision 3).
struct MorePanel: View {
    /// Check, for More's way to it and «Мои правки».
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
            // «Мои правки» (version 0.5): the player's corrections laid over the notes or left out, once there are some.
            if checkModel.editsLayer?.shows == true {
                EditsLayerSection(checkModel: checkModel, text: text)
                Rectangle().fill(Color.ds("hairline")).frame(height: 1)
            }
            MoreItem(icon: "settings", word: text["settings.all"], action: openSettings)
            Rectangle().fill(Color.ds("hairline")).frame(height: 1)
            Text(credit)
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink-2"))
                .tint(Color.ds("accent"))
        }
        .padding(CGFloat.ds("s-4"))
        .frame(width: ScoreScreen.popoverWidth, alignment: .leading)
        .presentationCompactAdaptation(.popover)
    }

    private var credit: AttributedString {
        let markdown = "\(text["credit.piano"]) [Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3) \(text["credit.by"]) Alexander Holm, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), \(text["credit.shortened"]) \(text["credit.guitar"]) Steel String Guitar \(text["credit.from"]) [MuseScore_General](https://ftp.osuosl.org/pub/musescore/soundfont/MuseScore_General/), \(text["credit.samples"]) FluidR3, \(text["credit.authors"]) Frank Wen, Michael Cowgill, S. Christian Collins, [MIT](https://opensource.org/license/mit), \(text["credit.shortened"]) \(text["credit.engraving"]) [Verovio](https://www.verovio.org) 6.3.0, [LGPL 3.0](https://www.gnu.org/licenses/lgpl-3.0.html), [\(text["credit.source"])](https://github.com/rism-digital/verovio/tree/version-6.3.0)."
        return (try? AttributedString(markdown: markdown)) ?? AttributedString(markdown)
    }
}
