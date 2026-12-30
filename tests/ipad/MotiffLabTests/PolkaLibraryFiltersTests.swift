import SwiftUI
import XCTest

@testable import MotiffLab

/// The library's filters (kit rules, «Библиотека: плотный список»; canvas L2-07, L2-08, L2-10): what the pieces hold with a
/// composer and a tag, a saved filter that finds what comes later, and the two lists' width.
@MainActor
final class PolkaLibraryFiltersTests: XCTestCase {
    private func piece(_ title: String, _ composer: String, _ sources: [LibrarySource], tags: [String] = []) -> LibraryEntry {
        var entry = LibraryEntry(url: URL(fileURLWithPath: "/p/\(title).motiff.json"), title: title, composer: composer, tags: tags, modified: .now)
        entry.sources = sources
        return entry
    }

    private func found(_ shelf: [LibraryEntry], _ query: LibraryQuery) -> [String] {
        LibraryShelf.apply(shelf, query, locale: Locale(identifier: "ru")).map(\.title)
    }

    /// Each of the five narrows to the pieces whose row has its sign; with a composer and a tag all three narrow.
    func testTheFiltersAddUp() {
        let shelf = [
            piece("Ария", "Бах", [.notes, .pdf, .marks], tags: ["учу"]),
            piece("Вальс", "Шопен", [.pdf], tags: ["учу"]),
            piece("Гавот", "Бах", [.photos]),
            piece("Дождь", "Бах", [.recording]),
            piece("Жига", "Бах", [.notes, .drafts], tags: ["учу"])
        ]
        XCTAssertEqual(LibraryMaterial.signs.map { found(shelf, LibraryQuery(material: $0)) },
                       [["Ария", "Жига"], ["Ария", "Вальс", "Гавот"], ["Дождь"], ["Жига"], ["Ария"]])
        XCTAssertEqual(found(shelf, LibraryQuery(composer: "Бах", material: .pdf)), ["Ария", "Гавот"])
        XCTAssertEqual(found(shelf, LibraryQuery(composer: "Бах", tag: "учу", material: .pdf)), ["Ария"])
    }

    /// Test 14 of the plan: a filter saved finds a piece added after it; only the PDFs without notes tell what is checked.
    func testASavedFilterFindsAPieceAddedLater() throws {
        let saved = try XCTUnwrap(PolkaLibrarySelections.saving("С PDF", LibraryQuery(material: .pdf), in: []).first)
        let kept = try JSONDecoder().decode(PolkaLibrarySelection.self, from: JSONEncoder().encode(saved))
        var shelf = [piece("Ария", "Бах", [.notes, .pdf]), piece("Жига", "Бах", [.notes])]
        XCTAssertEqual(found(shelf, kept.query(sort: .title)), ["Ария"])
        shelf.append(piece("Вальс", "Шопен", [.pdf]))
        XCTAssertEqual(found(shelf, kept.query(sort: .title)), ["Ария", "Вальс"])
        let list = PolkaLibraryList.of(shelf, kept.query(sort: .title), locale: Locale(identifier: "ru"), now: .now, calendar: .current)
        XCTAssertNil(list.checked)
    }

    /// The list «Материалы» and «Отбор» stand within the width they are given, at every text size and in both languages.
    func testTheListsKeepTheirWidth() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PolkaLibraryFilters"))
        let library = LibraryModel(language: "ru", folder: { FileManager.default.temporaryDirectory }, defaults: defaults)
        let browser = PolkaLibraryBrowser(library: library, defaults: defaults)
        for language in ["ru", "en"] {
            let text = UIText.of(language)
            let materials = PolkaLibraryMaterialList(entries: [], checks: browser.checks, chosen: .readable, text: text) { _ in }
            let filters = PolkaLibraryFiltersPopover(library: library, browser: browser, text: text) {}
            for size in [DynamicTypeSize.large, .xxxLarge, .accessibility3] {
                XCTAssertLessThanOrEqual(OfferedSize.of(materials, width: PolkaLibraryMeasure.materialsList, at: size).width, PolkaLibraryMeasure.materialsList + 1)
                XCTAssertLessThanOrEqual(OfferedSize.of(filters, width: PolkaLibraryMeasure.filtersList, at: size).width, PolkaLibraryMeasure.filtersList + 1)
            }
        }
    }
}
