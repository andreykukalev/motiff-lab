import SwiftUI
import XCTest

@testable import MotiffLab

/// What stands over the library's list (PolkaLibraryTop; canvas L2-01, L2-02, L2-04, B-59, B-143): one row of plates at the
/// ordinary text size, scrolled sideways where a filter's name is long, more rows where the text is larger
/// (E-polka-library-8).
@MainActor
final class PolkaLibraryTopTests: XCTestCase {
    /// The list's width on the 11-inch iPad in landscape (beside the column), in portrait and in half the screen, and on
    /// the mini in portrait.
    private let landscape: CGFloat = 1194 - PolkaSize.librarySidebar - 2 * PolkaSpace.xxl
    private let portrait: CGFloat = 834 - 2 * PolkaSpace.lg
    private let mini: CGFloat = 744 - 2 * PolkaSpace.lg
    private let half: CGFloat = 590 - 2 * PolkaSpace.lg

    private func top(_ query: LibraryQuery = LibraryQuery(), wide: Bool, narrow: Bool = false, language: String) throws -> PolkaLibraryTop {
        let name = "PolkaLibraryTop"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let library = LibraryModel(language: language, folder: { folder }, defaults: defaults)
        library.query = query
        let text = UIText.of(language)
        return PolkaLibraryTop(library: library, browser: PolkaLibraryBrowser(library: library, defaults: defaults), wide: wide, narrow: narrow,
                               title: text["polkaLibrary.all"], count: 214, text: text,
                               sections: {}, add: {}, ask: { _ in })
    }

    /// The row is one line where the canvas draws it so, with room left for «Выбрать», which an empty library lacks.
    func testTheRowIsOneLineOnEveryBoard() throws {
        for language in ["ru", "en"] {
            let choose = Button(UIText.of(language)["polkaLibrary.choose"]) {}.buttonStyle(PolkaOvalStyle())
            let taken = OfferedSize.of(choose, width: nil).width + PolkaSpace.sm
            for (width, wide, narrow) in [(landscape, true, false), (portrait, false, false), (mini, false, false), (half, false, true)] {
                let bar = try top(wide: wide, narrow: narrow, language: language)
                XCTAssertEqual(OfferedSize.of(bar, width: width - taken).height, OfferedSize.of(bar, width: 2 * width).height,
                               accuracy: 1, "\(language) in \(width)")
            }
        }
    }

    /// The bar of the search and «+ Добавить» beside the title as L2-02 and L2-04 draw it; the search under the title where
    /// a third of the screen leaves the title no room (E-polka-library-11).
    func testTheTitleKeepsItsRoomInANarrowWindow() throws {
        for (width, narrow) in [(portrait, false), (mini, false), (half, true), (375 - 2 * PolkaSpace.lg, true)] {
            let size = OfferedSize.of(try top(wide: false, narrow: narrow, language: "ru"), width: width)
            XCTAssertLessThanOrEqual(size.width, width + 1, "\(width)")
        }
    }

    /// A long composer, a tag with «Только PDF без нот» and a playlist, at every text size and down to a third of the
    /// screen: the row grows in height, never past its room.
    func testNothingInTheRowGoesPastItsRoom() throws {
        let query = LibraryQuery(composer: "Николай Андреевич Римский-Корсаков", tag: "разучиваю", playlist: "Концерт 22 марта", withoutNotes: true)
        let third: CGFloat = 375 - 2 * PolkaSpace.lg
        for size in [DynamicTypeSize.large, .xxxLarge, .accessibility1, .accessibility3] {
            for (width, wide, narrow) in [(landscape, true, false), (mini, false, false), (third, false, true)] {
                let bar = try top(query, wide: wide, narrow: narrow, language: "ru")
                XCTAssertLessThanOrEqual(OfferedSize.of(bar, width: width, at: size).width, width + 1, "\(width) at \(size)")
            }
        }
    }

    /// Filters that find no room, on the mini upright and in a low window 700 wide, leave the row one line.
    func testARowWithNoRoomForItsFiltersStaysOneLine() throws {
        let query = LibraryQuery(composer: "Николай Андреевич Римский-Корсаков", tag: "разучиваю", playlist: "Концерт 22 марта")
        for (width, wide) in [(mini, false), (landscape, true), (700, true)] {
            let bar = try top(query, wide: wide, language: "ru")
            XCTAssertEqual(OfferedSize.of(bar, width: width).height, OfferedSize.of(bar, width: 4 * width).height, accuracy: 1, "\(width)")
        }
    }

    /// A word no piece has, with a filter on: «Искать без фильтров» stands there though the search alone finds nothing
    /// either, for no other button takes the filter off (E-polka-library-7).
    func testNothingFoundWithAFilterAlwaysLeadsBack() {
        func height(_ withoutFilters: Int?) -> CGFloat {
            let query = LibraryQuery(search: "ъъ", tag: withoutFilters == nil ? nil : "учу")
            return OfferedSize.of(PolkaLibraryNothingFound(query: query, withoutFilters: withoutFilters, text: UIText.of("ru"), clearFilters: {}), width: landscape).height
        }
        XCTAssertEqual(height(0), height(2), accuracy: 1)
        XCTAssertGreaterThan(height(0), height(nil) + PolkaSize.controlCompact)
    }

    /// «Только PDF без нот» is the last of the tag's menu, so the tag's plate says it too; in «Отбор» it is a box of its own.
    func testTheTagsOvalSaysWhatItsMenuNarrowsBy() {
        let text = UIText.of("ru")
        XCTAssertEqual(PolkaLibraryFilters.tagValue(LibraryQuery(), text), "все")
        XCTAssertEqual(PolkaLibraryFilters.tagValue(LibraryQuery(tag: "учу"), text), "учу")
        XCTAssertEqual(PolkaLibraryFilters.tagValue(LibraryQuery(withoutNotes: true), text), "только PDF без нот")
        XCTAssertEqual(PolkaLibraryFilters.tagValue(LibraryQuery(tag: "учу", withoutNotes: true), text), "учу, только PDF без нот")
        XCTAssertEqual(PolkaLibraryFilters.tagValue(LibraryQuery(tag: "учу", withoutNotes: true), listed: true, text), "учу")
    }

    /// A long title keeps its second line in a third of the screen, where a list offers the row less height than it takes
    /// too; a short one takes the row's own height, and the open piece's mark no more (E-polka-library-12).
    func testALongTitleIsNotCutInANarrowRow() {
        func row(_ title: String, open: Bool = false) -> some View {
            let entry = LibraryEntry(url: URL(fileURLWithPath: "/pieces/minuet.motiff.json"), title: title, composer: "Кристиан Петцольд", tags: ["барокко"], modified: .now)
            return PolkaLibraryRow(entry: entry, compact: true, place: PolkaLibraryRowPlace(), open: open, text: UIText.of("ru"), act: {}, more: [])
                .environmentObject(PolkaLibraryFacts(language: "ru"))
        }
        let width = 375 - 2 * PolkaSpace.lg
        let long = row("Менуэт соль мажор, BWV Anh. 114, из нотной тетради Анны Магдалены Бах")
        let whole = OfferedSize.of(long, width: width).height
        XCTAssertGreaterThan(whole, PolkaSize.libraryRow)
        XCTAssertEqual(OfferedSize.of(long, width: width, height: whole / 2).height, whole, accuracy: 1)
        for open in [false, true] {
            XCTAssertEqual(OfferedSize.of(row("Менуэт", open: open), width: width).height, PolkaSize.libraryRow, accuracy: 1)
        }
    }

    /// The column of sections beside the list is counted: a low window 700 wide has compact rows, the 11″ iPad its columns.
    func testTheRowsAreCompactWhereTheColumnLeavesThemNoRoom() {
        for (width, height, compact) in [(1210.0, 834.0, false), (834, 1210, false), (744, 1133, false), (1133, 744, false), (700, 600, true), (900, 700, true), (600, 834, true)] {
            XCTAssertEqual(PolkaLibraryScreen.narrowList(CGSize(width: width, height: height)), compact, "\(width)×\(height)")
        }
    }
}
