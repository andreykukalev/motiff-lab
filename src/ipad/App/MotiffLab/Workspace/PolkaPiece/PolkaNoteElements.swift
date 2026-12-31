import SwiftUI

/// The musician's notes in words as VoiceOver has them (canvas B-67; behavior.md, 4.11.5): each in view a button over the bar it starts in,
/// beside the phrases' and the places' names («Заметка 2, такт 7: …»), which opens it as a touch of its sign on the margin does. None while the signs are
/// not shown. Built by PolkaPieceNotes among the notes' elements.
struct PolkaNoteElements: View {
    let session: PolkaPieceSession
    @ObservedObject var marks: MarksModel
    @ObservedObject private var eye: PolkaNotesOnly
    /// The bar in view that holds a tick; nil while it is out of view.
    let bar: @MainActor (Double) -> PolkaPieceNotes.SpokenBar?

    init(session: PolkaPieceSession, marks: MarksModel, bar: @escaping @MainActor (Double) -> PolkaPieceNotes.SpokenBar?) {
        self.session = session
        self.marks = marks
        self.bar = bar
        eye = session.sheet.eye
    }

    var body: some View {
        if !eye.on, !marks.hiddenLayers.contains("notes"), session.score.penRefusal == nil {
            ForEach(marks.marks.numbered()) { entry in
                if let bar = bar(entry.note.onset) { element(entry, over: bar) }
            }
        }
    }

    private func element(_ entry: NumberedNote, over bar: PolkaPieceNotes.SpokenBar) -> some View {
        let side = PolkaSize.touchMin
        // Right of the phrase's own element, of its part's and of the place's name; several on one bar one after another.
        let before = marks.marks.notes.prefix(entry.number - 1).filter { $0.onset >= bar.id }.count
        return Color.clear
            .frame(width: side, height: side)
            .offset(x: bar.frame.minX + 2 * side + CGFloat(1 + before) * side, y: bar.frame.minY - side)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(entry.spoken(session.text))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { marks.desk.open(entry.id) }
    }
}
