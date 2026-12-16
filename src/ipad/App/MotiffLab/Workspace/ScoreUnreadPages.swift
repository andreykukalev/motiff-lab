import Foundation

/// A page of a scanned PDF no engine read, at its place in the notes (v1.5 i-7; the spec «Распознавание сканов четырьмя
/// движками в фоне», «Если страница засбоила»: «в пьесе на месте этой страницы стоит пометка»): the bar beside its place,
/// the first of the notes' page it comes before, or the last bar for a page at the end. Which PDF pages the notes have and
/// lack is kept with the notes since project file 18 (`check`'s "unreadPages" and "readPages"), and by this iPad's
/// recognition while it reads them (`RecognitionItem`); where the notes' pages start is music-core's (`check`'s
/// "pageStarts"). Nothing here decides what is read or sent.
struct UnreadPage: Equatable, Identifiable {
    /// The page of the PDF, from 1.
    let page: Int
    let bar: Int
    let tick: Double
    /// Its place is after `bar`, the notes' last, rather than before it.
    let after: Bool
    var id: Int { page }

    /// The pages `unread` of a PDF whose notes have its pages `read`, placed by the notes' pages as they start; none when
    /// those are not the notes read (other working notes, or as many pages as the notes have not).
    @MainActor
    static func of(unread: [Int], read: [Int], starts: [CheckPageStart]) -> [UnreadPage] {
        guard let last = starts.last, starts.count == read.count else { return [] }
        return unread.sorted().map { page in
            let place = ScanPageAgain.place(of: page, read: read)
            // E-scan-2: a page after every page the notes have is marked at their last bar.
            guard starts.indices.contains(place - 1) else { return UnreadPage(page: page, bar: last.lastBar, tick: last.lastTick, after: true) }
            return UnreadPage(page: page, bar: starts[place - 1].bar, tick: starts[place - 1].tick, after: false)
        }
    }

    /// «Стр. 3 не распознана · её место перед тактом 9».
    func line(_ text: UIText) -> String {
        text.format(after ? "recognition.unreadAfter" : "recognition.unreadBefore", String(page), String(bar))
    }

    /// The Check flags with each of `pages` marked, the amber flag a bar to check has (spec part 6: «тем же знаком»): its
    /// own at the bar beside its place, or its words added to the label of the flag that bar has already, so two never lie
    /// on one another. A tap opens Check.
    static func marked(_ flags: [[String: Any]], _ pages: [UnreadPage], _ text: UIText) -> [[String: Any]] {
        // E-scan-1: one flag on a bar, its label telling both.
        CheckModel.adding(pages.map { (bar: $0.bar, tick: $0.tick, label: $0.line(text)) }, to: flags)
    }
}

extension ScoreController {
    /// This piece's recognition on this iPad while it left pages of its PDF unread, or reads them again.
    var unreadRecognition: RecognitionItem? {
        guard let file = piece?.file, let item = RecognitionQueue.shared.status(of: file), item.unread != nil else { return nil }
        return item
    }

    /// The working notes' unread pages at their place: this iPad's recognition's while it has them (none while they are read
    /// again), else those kept with the notes (project file 18), so another iPad or a relaunch shows them too.
    var unreadPages: [UnreadPage] {
        if let item = unreadRecognition {
            guard item.state == .done, let unread = item.unread, let read = item.read else { return [] }
            return UnreadPage.of(unread: unread, read: read, starts: checkModel.check.pageStarts)
        }
        return UnreadPage.of(unread: checkModel.check.unreadPages, read: checkModel.check.readPages, starts: checkModel.check.pageStarts)
    }
}
