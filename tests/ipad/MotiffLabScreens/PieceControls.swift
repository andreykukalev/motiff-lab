import XCTest

/// What the journeys touch on the notes' screen by more than one word of its name: the shelf's hands, the phrases'
/// numbers on the sheet.
@MainActor
struct PieceControls {
    let walk: Walk

    /// The hand `name` on the shelf: «left», «both», «right» (PolkaPieceHands).
    func hand(_ name: String) -> XCUIElement {
        walk.element(id: "ml-hand-" + name)
    }

    /// The number of the own phrase on the sheet, not the shelf's «Фраза 1, такты 1–4. Взять в работу» of the phrase at
    /// the cursor.
    func number(ofPhrase number: Int) -> XCUIElement {
        walk.app.descendants(matching: .button)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT (label CONTAINS %@)", "Фраза \(number)", "Взять в работу")).firstMatch
    }
}
