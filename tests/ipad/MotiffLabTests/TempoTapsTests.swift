import XCTest

@testable import MotiffLab

/// «Настучать темп» of a PDF's metronome (PD-12; E-pdf-29).
final class TempoTapsTests: XCTestCase {
    func testEvenTapsGiveTheirTempoFromTheThird() {
        XCTAssertEqual(tempi([0, 0.5, 1, 1.5]), [nil, nil, 120, 120])
        XCTAssertEqual(tempi([0, 0.52, 0.99, 1.5]).last, 120, "the mean of uneven fingers")
    }

    func testATempoThatDriftsIsFollowed() {
        var times = [0.0]
        for gap in Array(repeating: 1.0, count: 6) + Array(repeating: 0.75, count: 6) { times.append((times.last ?? 0) + gap) }
        XCTAssertEqual(tempi(times).last, 80)
    }

    func testAPauseOrATapOffTheBeatBeginsAnother() {
        XCTAssertEqual(tempi([0, 0.5, 1, 9, 10, 11]), [nil, nil, 120, nil, nil, 60])
        XCTAssertEqual(tempi([0, 1, 2, 2.5, 3, 3.5]), [nil, nil, 60, nil, 120, 120], "from the last tap on the beat")
    }

    func testTheTempoIsOneTheMetronomeHas() {
        XCTAssertEqual(tempi([0, 0.1, 0.2]).last, 240)
        XCTAssertEqual(tempi([0, 2.2, 4.4]).last, 30)
        XCTAssertEqual(tempi([5, 5, 5]), [nil, nil, nil], "no time between them")
    }

    private func tempi(_ times: [Double]) -> [Int?] {
        var taps = TempoTaps()
        return times.map { taps.tap(at: $0) }
    }
}
