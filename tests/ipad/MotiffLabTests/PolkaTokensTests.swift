import SwiftUI
import XCTest

@testable import MotiffLab

/// The kit «Полка» as the app reads it (0041): the generated tokens (tools/polka/build.mjs) resolve to the kit's values in
/// both themes, every text style finds a face the app registers, every icon is in the asset catalogue and the theme the
/// musician picks maps to SwiftUI's.
final class PolkaTokensTests: XCTestCase {
    private let light = UITraitCollection(userInterfaceStyle: .light)
    private let dark = UITraitCollection(userInterfaceStyle: .dark)

    func testAColourIsTheKitsHexAndOpacity() {
        let band = PolkaPalette.band.light
        XCTAssertEqual(band.red, Double(0xE3) / 255, accuracy: 0.0001)
        XCTAssertEqual(band.green, Double(0xB6) / 255, accuracy: 0.0001)
        XCTAssertEqual(band.blue, Double(0x5B) / 255, accuracy: 0.0001)
        XCTAssertEqual(band.alpha, 0.12, accuracy: 0.0001, "the place's fill of revision 52")
        XCTAssertEqual(PolkaPalette.ink.light, PolkaRGBA(0x141414))
    }

    func testAColourWithoutADarkPairKeepsItsLightValue() {
        XCTAssertEqual(PolkaPalette.ink.value(in: .dark), PolkaRGBA(0xF4EFE4))
        XCTAssertEqual(PolkaPalette.ink.value(in: .light), PolkaRGBA(0x141414))
        XCTAssertEqual(PolkaPalette.nodata.value(in: .dark), PolkaPalette.nodata.light, "kit rules: no dark pair, the light value")
        XCTAssertEqual(PolkaPalette.byName.count, 61, "the colours of 1 January 2027, their names of before, and 5 states")
        XCTAssertEqual(PolkaPalette.on.value(in: .dark), PolkaRGBA(0x5E4919), "what is on, open or chosen")
        XCTAssertEqual(PolkaPalette.sourceReading.value(in: .dark), PolkaRGBA(0xE3B65B), "kit revision 103: the dark «Прочтение»")
        XCTAssertEqual(PolkaPalette.byName["text-2"], PolkaPalette.text2)
    }

    func testAColourFollowsTheThemeItIsDrawnIn() {
        let paper = UIColor(PolkaColor.paper)
        XCTAssertEqual(rgb(paper.resolvedColor(with: light)), [0xF8, 0xF1, 0xEA].map { CGFloat($0) / 255 })
        XCTAssertEqual(rgb(paper.resolvedColor(with: dark)), [0x26, 0x20, 0x1B].map { CGFloat($0) / 255 })
        let ledge2 = UIColor(PolkaColor.ledge2)
        XCTAssertEqual(rgb(ledge2.resolvedColor(with: light)), rgb(ledge2.resolvedColor(with: dark)))
    }

    /// Kit rules, «Нажатие и включение» (15 December).
    func testThePressedAndOnStatesAreTheKits() {
        XCTAssertEqual(PolkaPalette.statePrimaryPressed.light, PolkaPalette.text2.light)
        XCTAssertEqual(PolkaPalette.statePrimaryPressed.dark, PolkaPalette.text2.dark)
        XCTAssertEqual(PolkaPalette.statePlayPressed.dark, PolkaPalette.edge.dark)
        XCTAssertEqual(PolkaPalette.stateStepperPressed.value(in: .dark), PolkaPalette.track.dark)
        XCTAssertEqual(PolkaPalette.stateToggleOn.light, PolkaPalette.edge.light, "on is always amber")
        XCTAssertEqual(PolkaPalette.stateToggleOn.dark, PolkaPalette.edge.dark)
        XCTAssertEqual(PolkaPalette.stateToggleThumb.dark, PolkaRGBA(0xFFFFFF), "white in both themes")
        XCTAssertEqual(PolkaPalette.byName["state.toggle-thumb"], PolkaPalette.stateToggleThumb)
    }

    func testEveryTextStyleHasAFaceTheAppRegisters() {
        XCTAssertEqual(PolkaType.all.count, 39, "every text style of the kit")
        for (name, style) in PolkaType.all {
            let face = style.family.face(weight: style.weight)
            XCTAssertEqual(PolkaFontFamily.faces[style.family]?[style.weight], face, name)
            XCTAssertNotNil(UIFont(name: face, size: style.size), "\(name): \(face) is not registered")
            XCTAssertGreaterThanOrEqual(style.size, 12, "\(name): the kit's smallest text is 12 pt")
        }
    }

    /// `typography.preset`: «выбранное 700»; the kit gives it in words, so a chosen preset is its style one face heavier.
    func testAChosenPresetIsTheNextFaceUp() {
        XCTAssertEqual(PolkaType.preset.weight, 600)
        XCTAssertEqual(PolkaType.preset.bolder.weight, 700)
        XCTAssertEqual(PolkaType.preset.bolder.size, PolkaType.preset.size)
        XCTAssertEqual(PolkaType.speedValue.bolder, PolkaType.speedValue, "nothing heavier than 700 in the family")
    }

    func testEveryIconIsInTheAssetCatalogue() {
        XCTAssertEqual(PolkaIconName.allCases.count, 126)
        for icon in PolkaIconName.allCases {
            XCTAssertNotNil(UIImage(named: icon.assetName), icon.rawValue)
        }
    }

    /// In the dark theme every sign was black on the dark ground once (1 January): its text's colour must reach it, and the stack's two keep their own.
    @MainActor
    func testAnIconTakesTheColourOfItsText() throws {
        for icon in PolkaIconName.allCases {
            XCTAssertEqual(try isWhite(PolkaIcon(icon).foregroundStyle(.white)), !icon.coloured, icon.rawValue)
        }
        XCTAssertTrue(try isWhite(PolkaIcon(.stopkaLezhit, flat: true).foregroundStyle(.white)), "one that cannot act")
    }

    /// Whether something is drawn and all of it is white, however thin.
    @MainActor
    private func isWhite(_ view: some View) throws -> Bool {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let drawn = stride(from: 0, to: bytes.count, by: 4).filter { bytes[$0 + 3] > 0 }
        return !drawn.isEmpty && drawn.allSatisfy { at in bytes[at..<(at + 3)].allSatisfy { Int($0) >= Int(bytes[at + 3]) - 8 } }
    }

    func testTheMusiciansThemeChoiceMapsToSwiftUI() {
        XCTAssertNil(PolkaAppearance.system.colorScheme, "as the device")
        XCTAssertEqual(PolkaAppearance.light.colorScheme, .light)
        XCTAssertEqual(PolkaAppearance.dark.colorScheme, .dark)
    }

    func testTouchTargetsAndDurationsAreTheKits() {
        XCTAssertEqual(PolkaSize.touchMin, 44)
        XCTAssertGreaterThanOrEqual(PolkaSize.segment, PolkaSize.touchMin)
        XCTAssertEqual(PolkaSize.segmentGroup, 52)
        XCTAssertEqual(PolkaSize.guessDash, [8, 5])
        XCTAssertEqual(PolkaSize.placeSwatch, CGSize(width: 12, height: 20))
        XCTAssertEqual(PolkaMotion.panel, 0.36, accuracy: 0.0001)
    }

    private func rgb(_ colour: UIColor) -> [CGFloat] {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        colour.getRed(&red, green: &green, blue: &blue, alpha: nil)
        return [red, green, blue].map { ($0 * 255).rounded() / 255 }
    }
}
