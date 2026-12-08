import SwiftUI
import XCTest

@testable import MotiffLab

/// VIEW-23 (docs/ux-baseline.md; the plan of 1.17 «Перед 2.0», item 4а and the lead's decision 6, Andrei's «поищи ещё, что
/// осталось, и доделай» of 2026-12-08 09:28 UTC; built by the lane fixes, #974): a touch beside an open popover of the strips
/// only closes it. Taken through the rule the room's shield follows (`OpenPopovers`, `PopoverShield`): with none open the
/// room is not shielded, so the notes take every touch as before (PLAY-06, SEL-02); with one open from either strip it is,
/// and its touch closes every one. The tap on the notes beside «Вид» is the walk's journey `popover-tap-outside`.
final class PopoverBaselineTests: XCTestCase {
    func testVIEW23ATouchBesideAnOpenPopoverOnlyClosesIt() {
        var none = OpenPopoversKey.defaultValue
        OpenPopoversKey.reduce(value: &none) { OpenPopovers() }
        XCTAssertFalse(none.any, "nothing open: no shield, the notes take the touch")

        var view = true
        var key = true
        var open = OpenPopoversKey.defaultValue
        OpenPopoversKey.reduce(value: &open) { OpenPopovers(UUID()) { view = false } }
        OpenPopoversKey.reduce(value: &open) { OpenPopovers(UUID()) { key = false } }
        XCTAssertTrue(open.any, "«Вид» in the top strip or the key on the shelf open: the room is shielded")
        open.closeAll()
        XCTAssertFalse(view, "the touch closes «Вид»")
        XCTAssertFalse(key, "and the key's popover")
    }
}
