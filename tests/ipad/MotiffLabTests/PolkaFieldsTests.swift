import SwiftUI
import XCTest

@testable import MotiffLab

/// The fields of the windows (instruction of 29 December, part 4, «Поле»; canvas B-119).
@MainActor
final class PolkaFieldsTests: XCTestCase {
    func testTheLineSaysWhatTheFieldIs() {
        XCTAssertEqual(edge(), .value, "a value that stands")
        XCTAssertEqual(edge(opensEmpty: true), .empty)
        XCTAssertEqual(edge(focused: true, opensEmpty: true), .focused)
        XCTAssertEqual(edge(focused: true, refused: true), .refused, "a refusal is seen while it is being mended")
        XCTAssertEqual(edge(contrast: .increased), .empty, "a quiet line is not enough with «Increase Contrast»")
    }

    func testNoStateChangesAFieldsSize() {
        let sizes = [(false, false), (true, false), (false, true)].map { focused, refused in
            size(of: Text(verbatim: "3/8").polkaField(focused: focused, refused: refused).polkaWindowTones())
        }
        XCTAssertEqual(Set(sizes.map(\.height)).count, 1)
        XCTAssertEqual(Set(sizes.map(\.width)).count, 1)
        XCTAssertEqual(sizes[0].height, PolkaSize.field, accuracy: 0.5)
    }

    /// The label's, the assistant's and the observation's fields did not change (part 4, «Где это на холсте»).
    func testAFieldBesideTheNotesKeepsItsHeight() {
        XCTAssertEqual(size(of: Text(verbatim: "3/8").polkaField(focused: false)).height, PolkaSize.touchMin, accuracy: 0.5)
    }

    func testANumberIsReadInItsRange() {
        XCTAssertEqual(PolkaTypedNumber("", in: 30...300), .unknown)
        XCTAssertEqual(PolkaTypedNumber("30", in: 30...300), .number(30))
        XCTAssertEqual(PolkaTypedNumber("300", in: 30...300), .number(300))
        XCTAssertEqual(PolkaTypedNumber("29", in: 30...300), .outside)
        XCTAssertEqual(PolkaTypedNumber("99999999999999999999", in: 30...300), .outside)
    }

    func testOnlyDigitsAreTyped() {
        XCTAssertEqual(PolkaTypedNumber.digits("♩ = 72", in: 30...300), "72")
        XCTAssertEqual(PolkaTypedNumber.digits("12000", in: 30...300), "120")
        XCTAssertEqual(PolkaTypedNumber.digits("٧٢", in: 30...300), "", "digits the number could not be read from")
    }

    func testVoiceOverSaysTheValueAndWhereItComesFrom() {
        XCTAssertEqual(polkaFieldSpoken("3/8", source: "из нот пьесы"), "3/8, из нот пьесы")
        XCTAssertEqual(polkaFieldSpoken("3/8", source: nil), "3/8")
        XCTAssertEqual(polkaFieldSpoken("", source: "из нот пьесы"), "из нот пьесы")
    }

    func testTwoInARowOnlyWhenTheWidestFitsItsHalf() {
        let gap = PolkaFormMeasure.columnGap
        XCTAssertTrue(PolkaFieldColumns.pairs([120, 200], room: 400 + gap))
        XCTAssertFalse(PolkaFieldColumns.pairs([120, 200], room: 399 + gap))
    }

    func testFieldsStandOneUnderAnotherInANarrowWindow() {
        let fields = PolkaFieldColumns {
            Color.clear.frame(minWidth: 200, idealWidth: 200, idealHeight: 48)
            Color.clear.frame(minWidth: 200, idealWidth: 200, idealHeight: 48)
        }
        XCTAssertEqual(size(of: fields, width: 500).height, 48, accuracy: 0.5)
        XCTAssertEqual(size(of: fields, width: 300).height, 48 * 2 + PolkaSpace.lg, accuracy: 0.5)
    }

    /// E-form-10: a long title and its composer stand one under another and wrap; the field stays in its room.
    func testAPiecesTitleInItsFieldIsNeverCut() {
        let ru = UIText.of("ru")
        let field = PolkaIntakePieceField(title: "Прелюдия и фуга до мажор из первого тома", detail: "Иоганн Себастьян Бах", text: ru) {}
        let own = OfferedSize.of(field, width: nil)
        XCTAssertEqual(own.height, PolkaSize.touchMin, accuracy: 1, "one line where there is room")
        let room = PolkaFormMeasure.noteLeast
        let narrow = OfferedSize.of(field, width: room)
        XCTAssertGreaterThan(narrow.height, own.height)
        XCTAssertLessThanOrEqual(narrow.width, room + 1)
    }

    /// E-form-8: a field in a window's foot stands beside the buttons, and over them where they need the width.
    func testAFieldInAWindowsFootGoesOverTheButtonsInANarrowWindow() {
        let foot = PolkaDialogButtons {
            Color.clear.frame(height: PolkaSize.field)
        } buttons: {
            Color.clear.frame(width: PolkaFormMeasure.noteLeast, height: PolkaSize.control)
        }
        let beside = OfferedSize.of(foot, width: 4 * PolkaFormMeasure.noteLeast)
        let over = OfferedSize.of(foot, width: 2 * PolkaFormMeasure.noteLeast)
        XCTAssertEqual(over.height - beside.height, min(PolkaSize.field, PolkaSize.control) + PolkaSpace.md, accuracy: 1)
    }

    private func edge(focused: Bool = false, refused: Bool = false, opensEmpty: Bool = false,
                      contrast: ColorSchemeContrast = .standard) -> PolkaFieldEdge {
        PolkaFieldEdge(focused: focused, refused: refused, opensEmpty: opensEmpty, contrast: contrast)
    }

    private func size(of view: some View, width: CGFloat = 400) -> CGSize {
        UIHostingController(rootView: view).sizeThatFits(in: CGSize(width: width, height: 1000))
    }
}
