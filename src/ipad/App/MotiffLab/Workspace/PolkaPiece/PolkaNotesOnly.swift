import Combine
import SwiftUI

/// The eye of the notes' top bar (kit behaviour, «Только ноты»; canvas NT-10…NT-12): closed, everything the app added goes from the
/// notes, and the notes, the handwriting, the shading and the musician's own finger digits stay (the page's `notesOnly`; it hides them by style and
/// engraves nothing). Nothing is taken off: the place, the repeat and the sound go on. It lasts while the piece is open, whatever the
/// panels do (PolkaPanelsAway), and opens by itself with what has to be seen there: a place chosen, a boundary set, an answer
/// or a tool's mark shown. The one owner of whether it is closed.
@MainActor
final class PolkaNotesOnly: ObservableObject {
    /// The eye is closed: only the notes and what the musician wrote show.
    @Published private(set) var on = false
    private var following: Set<AnyCancellable> = []

    /// The button of the top bar.
    func press() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        on.toggle()
    }

    /// Something is to be seen in the notes.
    func open() {
        if on { on = false }
    }

    /// Tells the page, again when it shows anew, and follows what opens the eye. Once, from the session's `wire`.
    func wire(score: ScoreController, tools: PolkaPieceTools) {
        $on.removeDuplicates().combineLatest(score.$shown.removeDuplicates()).filter { $1 }
            .sink { [weak score] on, _ in Task { await score?.scorePage.send(.notesOnly, ["on": on]) } }.store(in: &following)
        // The card of a stretch worked at goes with the lines under the notes, which stay for the eye's opening.
        $on.filter { $0 }.sink { [weak tools] _ in tools?.trace.closeCard() }.store(in: &following)
        for shows in Self.chosen(score.selectionModel) + Self.pencil(score) + Self.marks(score, tools) {
            shows.sink { [weak self] in self?.open() }.store(in: &following)
        }
    }

    private typealias Shows = AnyPublisher<Void, Never>

    /// A place chosen, the one that was chosen already too, or changed, none that a tool took by itself (PolkaToolsLine); a boundary set, moved or taken back.
    private static func chosen(_ selection: SelectionModel) -> [Shows] {
        let place = selection.$selection.map { [weak selection] now -> Range<Double>? in now.flatMap { selection?.took($0) == true ? nil : $0.onset..<$0.end } }
            .removeDuplicates().dropFirst()
        return [selection.chose.eraseToAnyPublisher(), begins(place.map { $0 != nil }),
                selection.$phraseSteps.map(\.done.count).removeDuplicates().dropFirst().map { _ in () }.eraseToAnyPublisher()]
    }

    /// The pencil's tools that work by the app's marks, what the stylus' next movement does, and a note picked for a finger's digit.
    private static func pencil(_ score: ScoreController) -> [Shows] {
        let fingers = score.fingering.model
        return [begins(score.phraseSigns.$tool.removeDuplicates()), begins(score.penModel.$pen.map { $0.filling != nil || $0.placing }.removeDuplicates()), begins(fingers.$taking.map { $0 == .tool }.removeDuplicates()),
                begins(fingers.$picked.map { $0 != nil }), begins(score.marksModel.desk.$draft.map { $0 != nil }.removeDuplicates())]
    }

    /// What the musician asked a tool to show in the notes.
    private static func marks(_ score: ScoreController, _ tools: PolkaPieceTools) -> [Shows] {
        let reading = score.reading.model
        return [begins(reading.$namesOn), begins(reading.$fingersOn), begins(reading.$chosenSign.map { $0 != nil }), begins(tools.chords.$on.removeDuplicates()),
                begins(tools.rhythm.$counting), begins(tools.trace.$shown), begins(tools.window.$open.removeDuplicates()),
                begins(tools.hiding.closed.$shown.map { !$0.isEmpty })]
    }

    /// Each time `on` says that something shows.
    private static func begins<P: Publisher<Bool, Never>>(_ on: P) -> Shows {
        on.filter { $0 }.map { _ in () }.eraseToAnyPublisher()
    }
}

/// The eye between «Закладки» and the pencil (canvas NT-11): closed, it is lit as an open list's button is, and VoiceOver says
/// that only the notes show.
struct PolkaEyeButton: View {
    let text: UIText
    @ObservedObject var eye: PolkaNotesOnly

    var body: some View {
        let name = text["polkaPiece.notesOnly"]
        Button(action: eye.press) {
            PolkaIcon(eye.on ? .eyeoff : .eye, size: PolkaBarMeasure.icon)
                .frame(width: PolkaSize.control, height: PolkaSize.control)
                .polkaBarLit(eye.on)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(name)
        .accessibilityHint(text["polkaPiece.notesOnly.hint"])
        .help(name)
        .polkaSelected(eye.on)
        .accessibilityIdentifier("ml-eye")
    }
}

/// What the app draws over the notes, there while the eye is open.
struct PolkaEyeOpen<Content: View>: View {
    @ObservedObject var eye: PolkaNotesOnly
    @ViewBuilder let content: Content

    var body: some View {
        if !eye.on { content }
    }
}
