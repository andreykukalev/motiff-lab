import SwiftUI

/// The names of places that are no own phrase as VoiceOver has them (kit rules, «Имя места»; canvas F-18; #1433): each in view a
/// button over the bar it starts in, beside the phrases' own («Место «трудный поворот», такты 10–12»), which chooses the whole
/// place as a touch of the name in the notes does. Built by PolkaPieceNotes among the notes' elements.
struct PolkaPlaceNameElements: View {
    let bookmarks: PolkaPieceBookmarks
    /// Observed for the names given and taken away.
    @ObservedObject var kept: ContentsController
    /// The bar in view that holds a tick; nil while it is out of view.
    let bar: @MainActor (Double) -> PolkaPieceNotes.SpokenBar?

    var body: some View {
        ForEach(bookmarks.placeNames) { place in
            if let bar = bar(place.place.lowerBound) { element(place, over: bar) }
        }
    }

    private func element(_ place: PlaceNameSign, over bar: PolkaPieceNotes.SpokenBar) -> some View {
        let side = PolkaSize.touchMin
        return Color.clear
            .frame(width: side, height: side)
            // Right of the phrase's own element and of its part's.
            .offset(x: bar.frame.minX + 2 * side, y: bar.frame.minY - side)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(place.spoken)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { bookmarks.choose(place.place) }
    }
}
