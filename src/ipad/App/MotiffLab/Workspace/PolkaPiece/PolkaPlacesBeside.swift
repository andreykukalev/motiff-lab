import Foundation

/// The two places that stand side by side over the notes, two of the musician's phrases or parts (PolkaPieceCompare) or
/// two places of a label (PolkaPieceLabelCompare): the screen's, and the one owner of which.
@MainActor
final class PolkaPlacesBeside: ObservableObject {
    enum Shown: Equatable {
        /// In the piece's order.
        case phrases([PhrasePlace])
        case labelled(PolkaLabelPair)
    }

    /// nil while the notes show.
    @Published var shown: Shown?

    init(_ shown: Shown? = nil) {
        self.shown = shown
    }
}
