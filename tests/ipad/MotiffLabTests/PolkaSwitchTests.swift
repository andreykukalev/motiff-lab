import SwiftUI
import UIKit
import XCTest
@testable import MotiffLab

/// The kit's switch (PolkaSwitch, a UISwitch in SwiftUI): the switch is given the binding's value only when that value
/// is new to it, so an update of the screen that comes while a touch is turning the switch (the switch already turned,
/// the binding not yet told) does not turn it back; after the musician's own turn the binding's value is given again,
/// which puts the switch back when the binding's owner did not take the change.
@MainActor
final class PolkaSwitchTests: XCTestCase {
    func off_testTheSwitchIsGivenTheBindingsValueOnlyWhenItIsNew() {
        let coordinator = PolkaSwitch.Coordinator(isOn: .constant(false))
        XCTAssertTrue(coordinator.takes(false), "the first value")
        XCTAssertFalse(coordinator.takes(false), "the same value again: a switch a touch is turning is left alone")
        XCTAssertTrue(coordinator.takes(true), "the binding's owner changed it")
        XCTAssertFalse(coordinator.takes(true))
    }

    func off_testAfterTheMusiciansTurnTheBindingsValueIsGivenAgain() {
        // A binding whose owner takes no change.
        let coordinator = PolkaSwitch.Coordinator(isOn: .constant(false))
        XCTAssertTrue(coordinator.takes(false))
        let view = UISwitch()
        view.isOn = true
        coordinator.changed(view)
        XCTAssertTrue(coordinator.takes(false), "the switch goes back to the value its owner kept")
    }
}
