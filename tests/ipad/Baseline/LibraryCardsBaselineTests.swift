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

    /// LIB-03 with LIB-01: «Недавние» and a playlist's «По дате открытия» order by the same date, the last opened first,
    /// a piece whose file says none by its file's date.
    func off_testLIB03ThePiecesOpenedLastComeFirstByTheDateTheirFilesSay() throws {
        let earlier = try line("Ноктюрн", ["hasNotes": true, "lastOpened": "2026-11-15T08:00:00.0000000+00:00"]).line
        let later = try line("Урок", ["hasNotes": true, "lastOpened": "2026-11-20T08:00:00.0000000+00:00"]).line
        let never = try line("Этюд", ["hasNotes": true]).line
        var query = LibraryQuery()
        query.sort = .recent
        let order = LibraryShelf.apply([earlier, never, later], query, locale: Locale(identifier: "ru")).map(\.url.lastPathComponent)
        XCTAssertEqual(order, ["Урок.motiff.json", "Ноктюрн.motiff.json", "Этюд.motiff.json"])
    }
}
