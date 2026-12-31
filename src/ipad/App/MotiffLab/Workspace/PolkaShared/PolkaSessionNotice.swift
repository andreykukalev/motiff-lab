import SwiftUI

/// A message on the piece's line (kit, «Сообщение»; Andrei, 29.12): in one line what changed and, where the words alone leave the
/// musician not knowing what to do, that too (`detail`); an edge moved or a bar added has the way back (a new place and one cleared have the shelf's, and no notice).
/// A notice of something else may offer one action of its own (`offer`).
struct PolkaSessionNotice: Equatable {
    /// What a notice's button does where it is not a place's way back: the screen that shows the notice does it.
    enum Offer: Equatable {
        /// An edit of the musician's phrases was told: «Отменить», the phrases' own Undo.
        case undoPhrases
        /// The app's version of the sections was taken whole: «Отменить» (PolkaStructure).
        case undoSections
        /// A phrase taken away («Фраза 2 убрана»): «Вернуть», the same Undo.
        case putPhraseBack
        /// A label taken off a place («Метка снята»): «Вернуть», which puts the label back.
        case putLabelBack
        /// A place taken out of the bookmarks: «Вернуть», which puts it back with its name.
        case putBookmarkBack
        /// A conversation with the assistant deleted: «Вернуть» (brief 4.14.5).
        case putConversationBack
        /// «Повтор» with no place over the piece's PDF: «Открыть ноты», where one is chosen (canvas PD-20).
        case openNotes
        /// Other notes were made the main ones: «Вернуть», which makes those before them the main ones again (`PolkaMainNotes`).
        case bringMainBack
        /// A material of the piece removed: «Вернуть» (`PolkaMaterialsKeeping`), on whichever screen of the piece it is told.
        case bringMaterialBack
        /// A take deleted («Дубль 3 удалён»): «Вернуть», which puts it back in the list.
        case putTakeBack
        /// A note in words deleted («Заметка удалена»): «Вернуть», which puts it back where it was.
        case putNoteBack
        /// The drawings of a page rubbed out at once: «Вернуть» (behavior.md, 4.11.9).
        case putDrawingsBack
        /// A draft of the piece deleted: «Вернуть» (`PolkaDrafts`).
        case putDraftBack
        case putTryBack
        /// A try changed no longer fits the piece and left it («Проба больше не встаёт в пьесу…»): «Отменить», the change taken back (`PolkaDraftTries`).
        case undoTry
        /// A try put into the piece: «Открыть в нотах», where it stands.
        case openInNotes
        /// The assistant's offer put into the draft: «Отменить», which takes the try out again.
        case takeOfferOut

        /// The words on its button.
        func title(_ text: UIText) -> String {
            switch self {
            case .undoPhrases, .undoSections, .undoTry, .takeOfferOut: text["polkaPiece.pencil.undo"]
            case .putPhraseBack, .putLabelBack, .putBookmarkBack, .putConversationBack, .bringMainBack, .bringMaterialBack, .putDrawingsBack, .putTakeBack, .putNoteBack, .putDraftBack, .putTryBack: text["polkaPiece.bringBack"]
            case .openNotes: text["polkaPdf.openNotes"]
            case .openInNotes: text["polkaDraft.open"]
            }
        }
    }

    var text: String
    /// What the line says after the words: what to do, or what else went with it.
    var detail: String?
    /// What VoiceOver is told in place of the line: bars it writes in numerals («Добавлен 15.» is said «Добавлен такт 15»; kit,
    /// «Такты числами»), or what explains it, which the line has no room for; nil: the line as shown.
    var spoken: String?
    var bringsBack = false
    /// The way back's words where they are not «Вернуть»: what it takes back («Убрать 9.», for VoiceOver `backSpoken`,
    /// «Убрать такт 9»), a recording's segment's own key for the same word (kit rules, «Запись: отрезок, курсор,
    /// скорость»; «Вернуть» since 21.12).
    var backTitle: String?
    var backSpoken: String?
    /// The place the way back takes back, as Play takes it: once the place is another (an edge or a handle moved, another
    /// place), the way back would undo that step instead, so the notice goes (`playRangeChanged`, E-addbar-4).
    var made: Range<Double>?
    var offer: Offer?
    /// What it says must not be lost when a place's notice takes its place at once («Ускорение остановилось: 75 %»): that
    /// one says it too, after its own words (`saying`).
    var saidOn = false
    /// It answers nothing the musician did, so with the panels away it is not laid over the notes but waits for them (kit
    /// rules, «Сообщения (BP-08)»; `PolkaTold.panels`).
    var waits = false
    /// It is of the piece's labels: while «Метка приёма» is open it stands in that window (PolkaPieceLabelPicker).
    var ofLabels = false
    /// How long it stays where the design says another time than the kit's, in seconds.
    var lasts: TimeInterval?
    var id = UUID()

    /// The whole line.
    var words: String { detail.map { Self.sentences(text, $0) } ?? text }

    /// `words` and then `more`, a sentence of its own.
    static func sentences(_ words: String, _ more: String) -> String { (words.hasSuffix(".") ? words : words + ".") + " " + more }

    /// What VoiceOver is told as it is shown.
    var said: String { spoken ?? words }

    /// This notice with `other` said after its own words, for VoiceOver too.
    func saying(_ other: String) -> PolkaSessionNotice {
        func after(_ own: String) -> String { [own, other].map { $0.hasSuffix(".") ? $0 : $0 + "." }.joined(separator: " ") }
        var both = self
        both.detail = detail.map(after) ?? other
        both.spoken = spoken.map(after)
        return both
    }
}

/// How long a piece screen's notice stays, the notes' or the recording's: posted to VoiceOver as it is shown, it goes
/// after the kit's time or its own (`PolkaNotice.shownFor`: never while VoiceOver or Switch Control runs). A new notice takes the place of
/// the one before and its wait.
@MainActor
final class PolkaNoticeWait {
    private var ends: Task<Void, Never>?

    /// Announces `notice` and starts its wait, after which `over` is called for the screen to take it off.
    func begin(_ notice: PolkaSessionNotice, over: @escaping @MainActor () -> Void) {
        UIAccessibility.post(notification: .announcement, argument: notice.said)
        ends?.cancel()
        ends = nil
        guard let seconds = PolkaNotice.shownFor else { return }
        ends = Task {
            try? await Task.sleep(for: .seconds(notice.lasts ?? seconds))
            if !Task.isCancelled { over() }
        }
    }
}

/// The notice a piece screen shows now and how long it stays (PolkaNoticeWait): the one owner of both. The session
/// tells through it and the notices' view observes it, so a notice shown or gone draws nothing else again.
@MainActor
final class PolkaTold: ObservableObject {
    @Published private(set) var notice: PolkaSessionNotice?
    private let wait = PolkaNoticeWait()
    /// The panels are away, as their owner told last (`panels`), and the notice that waits for them.
    private var away = false
    private var waiting: PolkaSessionNotice?

    /// A notice on the piece's line for the kit's time (or until another while VoiceOver runs), and VoiceOver told it.
    /// A place's notice says on what the one it takes the place of had to say (`saidOn`).
    /// With the panels away one that `waits` is told to VoiceOver alone, and shown once they are back.
    func show(_ given: PolkaSessionNotice) {
        if away, given.waits {
            waiting = given
            UIAccessibility.post(notification: .announcement, argument: given.said)
            return
        }
        let before = notice.flatMap { $0.saidOn && given.bringsBack ? $0.text : nil }
        let shown = before.map(given.saying) ?? given
        notice = shown
        wait.begin(shown) { [weak self] in
            guard let self, self.notice?.id == shown.id else { return }
            self.notice = nil
            self.showWaiting()
        }
    }

    /// The panels went (`away`) or are back: the notice shows in another place for the rest of its time; one that waits for the panels goes with them and is shown as they are back, after an answer that still shows.
    func panels(away: Bool) {
        self.away = away
        if away, let shown = notice, shown.waits {
            waiting = shown
            notice = nil
        }
        showWaiting()
    }

    /// Shows what waited for the panels, once they are there and nothing else is shown.
    private func showWaiting() {
        guard !away, notice == nil, let waiting else { return }
        self.waiting = nil
        show(waiting)
    }

    /// The notice taken away. One that waits is shown on the main actor's next turn, unless another is told by then.
    func close() {
        notice = nil
        if waiting != nil { Task { showWaiting() } }
    }

    /// The notice that offers `offer` taken away, if it still shows.
    func close(offering offer: PolkaSessionNotice.Offer) {
        if notice?.offer == offer { close() }
    }
}

extension PolkaSessionNotice {
    /// A change is in the piece but could not be written into its file.
    static func unwritten(_ text: UIText) -> PolkaSessionNotice {
        PolkaSessionNotice(text: text["polkaRecording.saved.told.failed"], detail: text["polkaRecording.saved.told.failed.more"])
    }
}
