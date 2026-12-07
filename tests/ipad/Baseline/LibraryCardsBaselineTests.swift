import XCTest

@testable import MotiffLab

/// LIB-03 (docs/ux-baseline.md; the plan of 1.13 «Следом», item 2, Andrei's go of 2026-12-07 10:08 UTC; built in 1.13 by
/// library-cards, #949): a piece's line says when it was last opened as its project file says, in words, and quiet icons
/// say what it holds, only what music-core reads from that file: its PDF and notes, notes recognised from pages or a
/// recording, the player's marks and drafts, a guitar draft last; the same date orders the pieces opened last. Taken
/// through the library's lines over summaries as music-core answers `project.drafts` for a file, in Russian; the icons
/// drawn, the panel's rows, the cards of «Продолжить» and their long press are the device's.
@MainActor
final class LibraryCardsBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")
    /// When the file was saved on this iPad: long before it was opened anywhere.
    private let saved = Date(timeIntervalSince1970: 0)

    /// The library's line of the project file `name`, whose summary music-core answers with `project`'s fields and `drafts`.
    private func line(_ name: String, _ project: [String: Any], drafts: [[String: Any]] = []) throws -> (line: LibraryEntry, summary: PieceSummary) {
        let answer = try JSONSerialization.data(withJSONObject: ["project": project, "drafts": drafts])
        let summary = try XCTUnwrap(PieceSummary(answer: String(decoding: answer, as: UTF8.self)), name)
        return (LibraryEntry.of(file(name), summary), summary)
    }

    private func file(_ name: String) -> ProjectFiles.Entry {
        ProjectFiles.Entry(url: URL(fileURLWithPath: "/pieces/\(name).motiff.json"), modified: saved)
    }

    /// LIB-03: «Открыта» is when the piece was last opened as its file says (on this iPad or another), said in words, a time
    /// ahead of this iPad's clock as now; unread, the file's date. The icons are what the file says the piece holds, in
    /// their order, named for VoiceOver; nothing for what it does not hold.
    func testLIB03ALineSaysWhenThePieceWasOpenedAndWhatItHolds() throws {
        let scanned = try line("Ноктюрн", ["hasNotes": true, "origin": "scanned", "readFrom": "p_pdf", "marks": 2, "guitar": true,
                                           "lastOpened": "2026-11-15T08:00:00.0000000+00:00"],
                               drafts: [["id": "d_1"], ["id": "d_2", "guitar": ["level": "melody"]]])
        let opened = try XCTUnwrap(scanned.summary.opened, "the file says when it was opened")
        XCTAssertEqual(scanned.line.modified, opened, "when it was opened, not when its file was saved here")
        XCTAssertEqual(LibraryShelf.when(opened, russian, now: opened.addingTimeInterval(86_400)), "вчера")
        let now = Date()
        XCTAssertEqual(LibraryShelf.when(now.addingTimeInterval(7_200), russian, now: now), LibraryShelf.when(now, russian, now: now),
                       "another device's clock ahead: said as now, never «через 2 часа»")
        XCTAssertEqual(russian["library.colOpened"], "Открыта")

        XCTAssertEqual(scanned.line.sources, [.pdf, .notes, .scanned, .marks, .drafts, .guitar], "the guitar draft its own icon, last")
        XCTAssertEqual(SourceIcons.label(scanned.line.sources, russian),
                       "Источники: PDF, Ноты, Ноты распознаны со страниц, Ваши пометки, Черновики, Гитарный черновик")
        let heard = try line("Урок", ["hasNotes": true, "origin": "transcribed"])
        XCTAssertEqual(heard.line.sources, [.notes, .heard])
        XCTAssertEqual(LibrarySource.heard.label(russian), "Ноты распознаны по записи")
        XCTAssertEqual(try line("Этюд", ["hasNotes": true, "marks": 0]).line.sources, [.notes], "nothing marked, nothing shown")

        let unread = LibraryEntry.of(file("Вальс"), nil)
        XCTAssertEqual(unread.modified, saved, "a file music-core cannot read: its date")
        XCTAssertEqual(unread.sources, [], "and no icons")
    }

    /// LIB-03 with LIB-01: «Недавние» and a playlist's «По дате открытия» order by the same date, the last opened first,
    /// a piece whose file says none by its file's date.
    func testLIB03ThePiecesOpenedLastComeFirstByTheDateTheirFilesSay() throws {
        let earlier = try line("Ноктюрн", ["hasNotes": true, "lastOpened": "2026-11-15T08:00:00.0000000+00:00"]).line
        let later = try line("Урок", ["hasNotes": true, "lastOpened": "2026-11-20T08:00:00.0000000+00:00"]).line
        let never = try line("Этюд", ["hasNotes": true]).line
        var query = LibraryQuery()
        query.sort = .recent
        let order = LibraryShelf.apply([earlier, never, later], query, locale: Locale(identifier: "ru")).map(\.url.lastPathComponent)
        XCTAssertEqual(order, ["Урок.motiff.json", "Ноктюрн.motiff.json", "Этюд.motiff.json"])
        XCTAssertEqual(russian["library.orderRecent"], "Недавние")
        XCTAssertEqual(russian["library.orderOpened"], "По дате открытия")
    }
}
