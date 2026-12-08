import SwiftUI
import XCTest

@testable import MotiffLab

/// A tap outside an open popover only closes it (E-popover-1, the lead's decision 6 of v1.17; PopoverShield.swift): the
/// strips' popovers say they are open, and the room's shield, shown while any is, closes every one. The tap itself on the
/// notes beside «Вид» is walked by the journey `popover-tap-outside` (MotiffLabScreens).
final class PopoverShieldTests: XCTestCase {
    func testWithNoPopoverOpenTheRoomIsNotShielded() {
        XCTAssertFalse(OpenPopovers().any, "with nothing open the notes take every touch as before")
        var gathered = OpenPopoversKey.defaultValue
        OpenPopoversKey.reduce(value: &gathered) { OpenPopovers() }
        XCTAssertFalse(gathered.any)
    }

    func testTheShieldsTouchClosesEveryPopoverTheStripsSayIsOpen() {
        var tempo = true
        var view = true
        var gathered = OpenPopoversKey.defaultValue
        OpenPopoversKey.reduce(value: &gathered) { OpenPopovers(UUID()) { tempo = false } }
        OpenPopoversKey.reduce(value: &gathered) { OpenPopovers() }
        OpenPopoversKey.reduce(value: &gathered) { OpenPopovers(UUID()) { view = false } }
        XCTAssertTrue(gathered.any, "a popover open from either strip shields the room")
        gathered.closeAll()
        XCTAssertFalse(tempo)
        XCTAssertFalse(view)
    }

    func testClosingSetsTheControlsIsPresentedFalse() {
        var open = true
        let isPresented = Binding(get: { open }, set: { open = $0 })
        OpenPopovers(UUID()) { isPresented.wrappedValue = false }.closeAll()
        XCTAssertFalse(open)
    }

    func testAnotherPopoverOpenedAsOneClosesIsAChangeTheShieldHears() {
        let first = UUID()
        XCTAssertEqual(OpenPopovers(first) {}, OpenPopovers(first) {}, "the same control's popover still open: no change")
        XCTAssertNotEqual(OpenPopovers(first) {}, OpenPopovers(UUID()) {}, "another's in its place: the new one is the one to close")
        XCTAssertNotEqual(OpenPopovers(first) {}, OpenPopovers())
    }
}
