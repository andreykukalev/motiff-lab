import SwiftUI

/// A notice above the shelf (kit, «Уведомление»; «Весь холст в виде «Лист на пюпитре»»: two to four words): what
/// changed, and what explains it folded into the notice's (i) (`detail`); a new place, the place cleared or a bar added
/// has the way back, and a new place the cursor where it stood before it (`cursor`), which the way back puts back too.
struct PolkaSessionNotice: Equatable {
    var text: String
    var detail: String?
    var bringsBack = false
    var cursor: Double?
    /// The way back's words where they are not «Вернуть»: what it takes back («Убрать такт 9»), a recording's
    /// segment's own key for the same word (kit rules, «Запись: отрезок, курсор, скорость»; «Вернуть» since 21.12).
    var backTitle: String?
    /// The place the way back takes back, as Play takes it: once the place is another (an edge or a handle moved, another
    /// place), the way back would undo that step instead, so the notice goes (`playRangeChanged`, E-addbar-4).
    var made: Range<Double>?
    /// The notice tells an edit of the musician's phrases: its way back is «Отменить», the phrases' own Undo.
    var undoesPhrases = false
    var id = UUID()
}

extension PolkaSessionNotice {
    /// Posts the notice to VoiceOver as a piece screen shows it, the notes' or the recording's, and starts the wait of
    /// the kit's time for it, after which `over` is called for the screen to take it off. Returns that wait, nil when
    /// the notice stays until it is closed (`PolkaNotice.shownFor`).
    @MainActor
    func announce(thenExpireOver over: @escaping @MainActor () -> Void) -> Task<Void, Never>? {
        UIAccessibility.post(notification: .announcement, argument: [text, detail].compactMap { $0 }.joined(separator: ". "))
        guard let seconds = PolkaNotice.shownFor else { return nil }
        return Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            over()
        }
    }
}
