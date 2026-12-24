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

    /// «страница 2 не прочитана», «страницы 2 и 5 не прочитаны», more of them counted, as the words of a sentence.
    static func words(_ pages: [Int], _ text: UIText) -> String {
        switch pages.count {
        case 1: text.format("polkaPdf.notes.page", String(pages[0]))
        case 2: text.format("polkaPdf.notes.pages", text.listed(pages.map(String.init)))
        default: text.count("polkaPdf.notes.unread", pages.count)
        }
    }

    // The flags of before `ScoreDoubts`, which SCAN-05 of the UX baseline alone still reads; they go with its new words (#1268).

    /// «Стр. 3 не распознана · её место перед тактом 9».
    func line(_ text: UIText) -> String {
        text.format(after ? "recognition.unreadAfter" : "recognition.unreadBefore", String(page), String(bar))
    }

    /// `flags` with each of `pages` marked at the bar beside its place: a flag of its own, or its words on the bar's flag.
    static func marked(_ flags: [[String: Any]], _ pages: [UnreadPage], _ text: UIText) -> [[String: Any]] {
        pages.reduce(into: flags) { all, page in
            if let index = all.firstIndex(where: { $0["bar"] as? Int == page.bar }) {
                all[index]["label"] = "\(all[index]["label"] as? String ?? "") · \(page.line(text))"
            } else {
                all.append(["bar": page.bar, "tick": page.tick, "label": page.line(text)])
            }
        }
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
