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
        /// A conversation with the assistant deleted: «Вернуть» (brief 4.14.5).
        case putConversationBack
        /// A suggestion's digits are the musician's own now («Оставить как свои»): «Вернуть», which takes that step
        /// back (`ScoreFingering.undoKept`).
        case undoKeptFingers
        /// «Место не выбрано» with what the cursor stands in, in the words the screen gives (`title`): «Выбрать фразу N»
        /// or «Выбрать строку N–M», which makes these ticks the place. The one button that notice has (Andrei's answer 6
        /// of 23.12).
        case choosePlace(Range<Double>, title: String)

        /// The words on its button.
        func title(_ text: UIText) -> String {
            switch self {
            case .undoPhrases: text["polkaPiece.pencil.undo"]
            case .putLabelBack, .putConversationBack, .undoKeptFingers: text["polkaPiece.bringBack"]
            case .choosePlace(_, let title): title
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
    /// The place the way back takes back, as Play takes it: once the place is another (an edge or a handle moved, another
    /// place), the way back would undo that step instead, so the notice goes (`playRangeChanged`, E-addbar-4).
    var made: Range<Double>?
    var offer: Offer?
    /// What it says must not be lost when a place's notice takes its place at once («Ускорение остановилось: 75 %»): that
    /// one says it too, behind its (i) (`saying`).
    var saidOn = false
    var id = UUID()

    /// This notice with `other` said after its own explanation, for VoiceOver too.
    func saying(_ other: String) -> PolkaSessionNotice {
        func after(_ own: String) -> String { [own, other].map { $0.hasSuffix(".") ? $0 : $0 + "." }.joined(separator: " ") }
        var said = self
        said.detail = detail.map(after) ?? other
        said.spoken = spoken.map(after)
        return said
    }

    /// «Своих фраз нет», told by what needs the musician's own phrases where there are none (the shelf's arrows): the
    /// words alone, no button (kit rules 108 name none for it; the rule of Andrei's answer 2 of 22.12).
    static func noOwnPhrases(_ text: UIText) -> PolkaSessionNotice {
        PolkaSessionNotice(text: text["polkaPiece.noOwnPhrases"])
    }

    /// «Место не выбрано», told by the shelf's «Повтор» while a panel keeps the strip thin, with the button the strip
    /// would have (`choose`: the ticks it makes the place and its words; nil: nothing to choose).
    static func noPlace(_ text: UIText, choose: (ticks: Range<Double>, title: String)?) -> PolkaSessionNotice {
        PolkaSessionNotice(text: text["polkaPiece.strip.noPlace"], offer: choose.map { .choosePlace($0.ticks, title: $0.title) })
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
        UIAccessibility.post(notification: .announcement, argument: notice.spoken ?? [notice.text, notice.detail].compactMap { $0 }.joined(separator: ". "))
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

    /// A notice above the shelf for the kit's time (or until closed while VoiceOver runs), and VoiceOver told it.
    /// A place's notice says on what the one it takes the place of had to say (`saidOn`).
    func show(_ given: PolkaSessionNotice) {
        let before = notice.flatMap { $0.saidOn && given.bringsBack ? $0.text : nil }
        let shown = before.map(given.saying) ?? given
        notice = shown
        wait.begin(shown) { [weak self] in
            if self?.notice?.id == shown.id { self?.notice = nil }
        }
    }

    /// The notice taken away.
    func close() {
        notice = nil
    }

    /// The (i) of the notice `id` opened (`read`) or closed: it stays while its explanation is read.
    func setRead(_ read: Bool, of id: UUID) {
        wait.setRead(read, of: id)
    }
}
