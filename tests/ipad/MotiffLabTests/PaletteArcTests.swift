import CoreGraphics
import XCTest

@testable import MotiffLab

/// Where the palette's arcs stand round the stylus' tip (PaletteArc; canvas ST-05, ST-14, ST-21).
final class PaletteArcTests: XCTestCase {
    private let size = CGSize(width: 1194, height: 640)
    private let most = PaletteArc.Most(outer: StylusPalette.Item.allCases.count, inner: 6)

    func testItStandsOnTheSideWithoutTheBarrel() {
        let tip = CGPoint(x: 600, y: 320)
        XCTAssertEqual(PaletteArc(tip: tip, barrel: 45, leftHand: false, in: size, most: most).centre, tip)
        XCTAssertEqual(PaletteArc(tip: tip, barrel: 45, leftHand: false, in: size, most: most).middle, 225)
        XCTAssertEqual(PaletteArc(tip: tip, barrel: nil, leftHand: false, in: size, most: most).middle, -135, "up to the left")
        XCTAssertEqual(PaletteArc(tip: tip, barrel: nil, leftHand: true, in: size, most: most).middle, -45, "up to the right")
    }

    /// Whatever the tip and the lean, every button of both arcs is whole on the sheet.
    func testEveryButtonIsOnTheSheetAtEveryEdgeAndCorner() {
        let sheet = CGRect(origin: .zero, size: size)
        for x in stride(from: 0, through: size.width, by: 199) {
            for y in stride(from: 0, through: size.height, by: 80) {
                for barrel in stride(from: CGFloat(0), to: 360, by: 30) {
                    let arc = PaletteArc(tip: CGPoint(x: x, y: y), barrel: barrel, leftHand: false, in: size, most: most)
                    for (ring, count) in [(PaletteArc.Ring.outer, most.outer), (.inner, 6)] {
                        for index in 0..<count {
                            let spot = arc.spot(index, of: count, on: ring), half = ring.button / 2
                            XCTAssertTrue(sheet.contains(CGRect(x: spot.x - half, y: spot.y - half, width: ring.button, height: ring.button)), "\(x) \(y) \(barrel)")
                        }
                    }
                }
            }
        }
    }

    func testAnotherToolsColoursMoveNothing() {
        let arc = PaletteArc(tip: CGPoint(x: 10, y: 10), barrel: 45, leftHand: false, in: size, most: most)
        XCTAssertEqual(arc.spot(1, of: 3, on: .inner), arc.spot(2, of: 5, on: .inner), "the middle one stands where the middle one does")
    }
}
