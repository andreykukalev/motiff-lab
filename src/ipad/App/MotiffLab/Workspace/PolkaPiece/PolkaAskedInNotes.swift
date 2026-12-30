import Combine
import SwiftUI

/// The question's places and the notes (brief 4.14.10; canvas NT-14, NT-15): the place chosen in the notes is told to the
/// question (`AssistantPlaces` decides what of it stays), and while the assistant's panel is open its places are tinted there,
/// the chosen one, which has its own band, aside. Holds only whether the panel is open.
@MainActor
final class PolkaAskedInNotes {
    /// The assistant's panel is open, seen or behind the notes; PolkaAssistantMarking tells it.
    let open = CurrentValueSubject<Bool, Never>(false)
    private var following: Set<AnyCancellable> = []

    /// The places to tint in the notes.
    nonisolated static func tinted(_ places: AssistantPlaces, chosen: Range<Double>?, open: Bool) -> [Range<Double>] {
        open ? places.attached.filter { $0 != chosen } : []
    }

    /// Once, from the piece's tools. Changes what `desk`'s next question is about and tells `score`'s page what to tint
    /// (ipad-page/page-asked.ts), again to a page that shows anew; nothing is engraved again.
    func wire(_ desk: AssistantDesk, _ score: ScoreController) {
        let model = score.selectionModel
        let chosen = model.$selection.map { $0.map { $0.onset..<$0.end } }.removeDuplicates()
        chosen.sink { [weak desk] place in desk?.place { $0.chosen(place) } }.store(in: &following)
        model.chose.sink { [weak desk, weak model] in
            guard let place = model?.selection else { return }
            desk?.place { $0.marked(place.onset..<place.end) }
        }.store(in: &following)
        desk.$places.combineLatest(chosen, open, score.$shown)
            .map { places, chosen, open, shown in shown ? Self.tinted(places, chosen: chosen, open: open) : nil }
            .removeDuplicates()
            .sink { [weak score] tinted in
                guard let tinted else { return }
                score?.scorePage.post(.asked, ["places": tinted.map { ["start": $0.lowerBound, "end": $0.upperBound] }])
            }
            .store(in: &following)
    }
}

/// «Отметить в нотах» puts the assistant's panel away until a place is chosen in the notes, with which it comes back. The
/// assistant or another panel opened meanwhile, nothing waits for a place any more.
struct PolkaAssistantMarking: ViewModifier {
    let session: PolkaPieceSession
    @Binding var open: PolkaOpenPanel

    private var desk: AssistantDesk { session.tools.assistant.desk }

    func body(content: Content) -> some View {
        content
            .onReceive(desk.$places.map(\.marking).removeDuplicates().dropFirst()) { marking in
                if marking {
                    open.leave()
                } else if open.kept == .assistant, open.behind {
                    open.shown = .assistant
                }
            }
            .onChange(of: open.shown) { _, shown in if shown != nil { desk.place { $0.mark(false) } } }
            .onChange(of: open.kept == .assistant, initial: true) { _, now in session.tools.askedInNotes.open.send(now) }
    }
}
