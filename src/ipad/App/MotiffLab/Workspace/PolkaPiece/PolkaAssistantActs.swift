import Foundation

/// What the assistant does in the open piece by the musician's words (ADR 0045, section 5; canvas B-24e): each action a
/// type of its own (`PolkaAct`), found by its tool's name; what one question had done is told in one line of the app's own
/// (`PolkaActWords`) and goes back in one step (`takeBack`). The one owner of what was done for which question and whether
/// it can go back, while the piece is open.
@MainActor
final class PolkaAssistantActs: ObservableObject, AssistantActing {
    /// «Вернуть как было» of a question's line.
    enum Back: Equatable {
        case offered
        /// Everything is as it was.
        case done
        /// Something the question changed is another by now, so nothing went back.
        case refused
    }

    /// What one question had done, and how the piece stood.
    private struct Asked {
        var deeds: [PolkaDeed] = []
        var sounding: PolkaActWords.Sounding?
        var changes = PolkaActChanges()
        /// Where the way back to the place left led before the first of them.
        let way: PolkaWayBack.Way
    }

    /// Only what the musician can do on the screens themselves.
    static let all: [String: any PolkaAct] = [
        "app.choose": PolkaChooseAct(),
        "app.goTo": PolkaGoToAct(),
        "app.play": PolkaPlayAct(),
        "app.stop": PolkaStopAct(),
        "app.speed": PolkaSpeedAct(),
        "app.repeat": PolkaRepeatAct(),
        "app.hands": PolkaHandsAct(),
        "app.sideBySide": PolkaSideBySideAct(),
        "mark.label": PolkaLabelAct(),
        "mark.bookmark": PolkaBookmarkAct(),
        "mark.boundary": PolkaBoundaryAct(),
    ]

    /// By the question's exchange; none for a question that changed nothing, or was asked before the piece opened.
    @Published private(set) var backs: [String: Back] = [:]
    /// The open piece; set with every question sent (`PolkaPieceAssistant.send`), gone as it closes.
    weak var session: PolkaPieceSession?
    /// What stands side by side over the notes, the screen's; set as it appears.
    weak var beside: PolkaPlacesBeside?
    /// Something was done that only the notes show, or a place of an answer shown in them; set by the piece's PDF (PolkaPdfBeside), which gives way to them.
    var toNotes: () -> Void = {}
    private var asked: [String: Asked] = [:]

    func act(_ tool: String, _ action: JSONValue, for question: String) async -> Bool {
        guard let session, let act = Self.all[tool] else { return false }
        let state = PolkaActState(session: session, beside: beside)
        var asked = self.asked[question] ?? Asked(way: session.wayBack.way)
        let before = state.now(act.changes)
        let deed: PolkaDeed = if let closed = state.closed { .couldNot(closed) } else { await act.perform(action, in: state) }
        let now = state.now(act.changes)
        asked.changes.note(before, now, cursor: before.cursor, cursorAsked: act.asksCursor)
        asked.deeds.append(deed)
        asked.sounding = state.sounding
        self.asked[question] = asked
        if case .couldNot = deed { return false }
        if act.seenInNotes { toNotes() }
        return true
    }

    func did(for question: String) -> Bool {
        asked[question]?.deeds.contains { if case .couldNot = $0 { false } else { true } } ?? false
    }

    func told(for question: String) -> SaidWords? {
        guard let session, let asked = asked[question] else { return nil }
        if asked.changes.any { backs[question] = .offered }
        return PolkaActWords(text: session.text).line(asked.deeds, sounding: asked.sounding)
    }

    /// «Вернуть как было»: everything the question changed goes back, unless some of it is another by now; then nothing
    /// does. Changes what the question's actions changed, and `backs`.
    func takeBack(_ question: String) async {
        guard backs[question] == .offered, let session, let asked = asked.removeValue(forKey: question) else { return }
        let state = PolkaActState(session: session, beside: beside)
        guard let before = asked.changes.toPutBack(state.now(asked.changes.parts).values), await state.putBack(before, cursor: asked.changes.cursor) else {
            backs[question] = .refused
            return
        }
        if before[.place] != nil { session.wayBack.takeBack(to: asked.way) }
        backs[question] = .done
    }
}
