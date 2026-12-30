import SwiftUI

/// A notice above the shelf (kit, «Уведомление»; «Весь холст в виде «Лист на пюпитре»»: two to four words): what
/// changed, and what explains it folded into the notice's (i) (`detail`); a new place, the place cleared or a bar added
/// has the way back, and a new place the cursor where it stood before it (`cursor`), which the way back puts back too.
/// A notice of something else may offer one action of its own (`offer`).
struct PolkaSessionNotice: Equatable {
    /// What a notice's button does where it is not a place's way back: the screen that shows the notice does it.
    enum Offer: Equatable {
        /// An edit of the musician's phrases was told: «Отменить», the phrases' own Undo.
        case undoPhrases
        /// A label taken off a place («Метка снята»): «Вернуть», which puts the label back.
        case putLabelBack
        /// A place taken out of the bookmarks: «Вернуть», which puts it back with its name.
        case putBookmarkBack
        /// A conversation with the assistant deleted: «Вернуть» (brief 4.14.5).
        case putConversationBack
        /// A suggestion's digits are the musician's own now («Оставить как свои»): «Вернуть», which takes that step
        /// back (`ScoreFingering.undoKept`).
        case undoKeptFingers
        /// «Место не выбрано» with what the cursor stands in, in the words the screen gives (`title`): «Выбрать фразу N»
        /// or «Выбрать строку N–M», which makes these ticks the place. The one button that notice has (Andrei's answer 6
        /// of 23.12).
        case choosePlace(Range<Double>, title: String)
        /// «Повтор» with no place over the piece's PDF: «Открыть ноты», where one is chosen (canvas PD-20).
        case openNotes

        /// The words on its button.
        func title(_ text: UIText) -> String {
            switch self {
            case .undoPhrases: text["polkaPiece.pencil.undo"]
            case .putLabelBack, .putBookmarkBack, .putConversationBack, .undoKeptFingers: text["polkaPiece.bringBack"]
            case .choosePlace(_, let title): title
            case .openNotes: text["polkaPdf.openNotes"]
            }
        }
    }

    var text: String
    var detail: String?
    /// What VoiceOver is told in place of the words and their explanation where those write bars in numerals («Добавлен
    /// 15.» is said «Добавлен такт 15»; kit, «Такты числами»); nil: the words as shown.
    var spoken: String?
    var bringsBack = false
    var cursor: Double?
    /// The way back's words where they are not «Вернуть»: what it takes back («Убрать 9.», for VoiceOver `backSpoken`,
    /// «Убрать такт 9»), a recording's segment's own key for the same word (kit rules, «Запись: отрезок, курсор,
    /// скорость»; «Вернуть» since 21.12).
    var backTitle: String?
    var backSpoken: String?
    /// VoiceOver's words for the button of its own (`offer`) where those on it are numerals («Выбрать строку, где курсор: такты 9–17»).
    var offerSpoken: String?
    /// The place the way back takes back, as Play takes it: once the place is another (an edge or a handle moved, another
    /// place), the way back would undo that step instead, so the notice goes (`playRangeChanged`, E-addbar-4).
    var made: Range<Double>?
    var offer: Offer?
    /// What it says must not be lost when a place's notice takes its place at once («Ускорение остановилось: 75 %»): that
    /// one says it too, behind its (i) (`saying`).
    var saidOn = false
    /// It answers nothing the musician did, so with the panels away it is not laid over the notes but waits for them (kit
    /// rules, «Сообщения (BP-08)»; `PolkaTold.panels`).
    var waits = false
    /// It is of the piece's labels: while «Метка приёма» is open it stands in that window (PolkaPieceLabelPicker).
    var ofLabels = false
    var id = UUID()

    /// What VoiceOver is told as it is shown.
    var said: String { spoken ?? [text, detail].compactMap { $0 }.joined(separator: ". ") }

    /// This notice with `other` said after its own explanation, for VoiceOver too.
    func saying(_ other: String) -> PolkaSessionNotice {
        func after(_ own: String) -> String { [own, other].map { $0.hasSuffix(".") ? $0 : $0 + "." }.joined(separator: " ") }
        var both = self
        both.detail = detail.map(after) ?? other
        both.spoken = spoken.map(after)
        return both
    }

    /// What «Место не выбрано» offers to choose: the ticks it makes the place, and the words of its button.
    struct Choice {
        let ticks: Range<Double>
        let title: String
        let spoken: String
    }

    /// «Место не выбрано», told by the shelf's «Повтор»; with nothing to `choose`, how a place is chosen.
    static func noPlace(_ text: UIText, choose: Choice?) -> PolkaSessionNotice {
        PolkaSessionNotice(text: text["polkaPiece.strip.noPlace"], detail: choose == nil ? text["polkaPiece.strip.noPlace.how"] : nil,
                           offerSpoken: choose?.spoken, offer: choose.map { .choosePlace($0.ticks, title: $0.title) })
    }
}

/// How long a piece screen's notice stays, the notes' or the recording's: posted to VoiceOver as it is shown, it goes
/// after the kit's time (`PolkaNotice.shownFor`: never while VoiceOver or Switch Control runs), but not while its (i)
/// is open: the wait stops for as long as the explanation is read and starts anew when the (i) is closed
/// (E-pupitr-rest-1, as the library's E-pupitr-lib-1). A new notice takes the place of the one before and its wait.
@MainActor
final class PolkaNoticeWait {
    private var shown: (id: UUID, over: @MainActor () -> Void)?
    private var ends: Task<Void, Never>?

    /// Whether the notice shown is on its way out; false while its (i) is open, with no notice, and for VoiceOver.
    var runs: Bool { ends != nil }

    /// Announces `notice` and starts its wait, after which `over` is called for the screen to take it off.
    func begin(_ notice: PolkaSessionNotice, over: @escaping @MainActor () -> Void) {
        UIAccessibility.post(notification: .announcement, argument: notice.said)
        shown = (notice.id, over)
        restart()
    }

    /// The (i) of the notice `id` opened (`read`) or closed: the wait stops, or starts from its beginning.
    func setRead(_ read: Bool, of id: UUID) {
        guard shown?.id == id else { return }
        ends?.cancel()
        ends = nil
        if !read { restart() }
    }

    private func restart() {
        ends?.cancel()
        ends = nil
        guard let shown, let seconds = PolkaNotice.shownFor else { return }
        ends = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.ends = nil
            shown.over()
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

    /// A notice above the shelf for the kit's time (or until closed while VoiceOver runs), and VoiceOver told it.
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

    /// The panels went (`away`) or are back: the notice shows in another place, its (i) closed, so its wait goes on; one that
    /// waits for the panels goes with them and is shown as they are back, after an answer that still shows.
    func panels(away: Bool) {
        self.away = away
        if away, let shown = notice, shown.waits {
            waiting = shown
            notice = nil
        }
        if let notice, !wait.runs { wait.setRead(false, of: notice.id) }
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

    /// The (i) of the notice `id` opened (`read`) or closed: it stays while its explanation is read.
    func setRead(_ read: Bool, of id: UUID) {
        wait.setRead(read, of: id)
    }
}
