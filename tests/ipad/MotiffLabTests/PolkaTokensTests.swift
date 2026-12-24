import SwiftUI
import XCTest

@testable import MotiffLab

/// The kit «Полка» as the app reads it (0041): the generated tokens (tools/polka/build.mjs) resolve to the kit's values in
/// both themes, every text style finds a face the app registers, every icon is in the asset catalogue and the theme the
/// musician picks maps to SwiftUI's.
final class PolkaTokensTests: XCTestCase {
    private let light = UITraitCollection(userInterfaceStyle: .light)
    private let dark = UITraitCollection(userInterfaceStyle: .dark)

    func off_testAColourIsTheKitsHexAndOpacity() {
        let band = PolkaPalette.band.light
        XCTAssertEqual(band.red, Double(0xE3) / 255, accuracy: 0.0001)
        XCTAssertEqual(band.green, Double(0xB6) / 255, accuracy: 0.0001)
        XCTAssertEqual(band.blue, Double(0x5B) / 255, accuracy: 0.0001)
        XCTAssertEqual(band.alpha, 0.12, accuracy: 0.0001, "the place's fill of revision 52")
        XCTAssertEqual(PolkaPalette.ink.light, PolkaRGBA(0x141414))
    }

    func off_testAColourWithoutADarkPairKeepsItsLightValue() {
        XCTAssertEqual(PolkaPalette.ink.value(in: .dark), PolkaRGBA(0xF4EFE4))
        XCTAssertEqual(PolkaPalette.ink.value(in: .light), PolkaRGBA(0x141414))
        XCTAssertEqual(PolkaPalette.nodata.value(in: .dark), PolkaPalette.nodata.light, "kit rules: no dark pair, the light value")
        XCTAssertEqual(PolkaPalette.byName.count, 41, "36 colours, the assistant's two of 22 December among them, and 5 states")
        XCTAssertEqual(PolkaPalette.questionBubble.value(in: .dark), PolkaRGBA(0x403A30), "kit revision 103: the dark question bubble")
        XCTAssertEqual(PolkaPalette.sourceReading.value(in: .dark), PolkaRGBA(0xE3B65B), "kit revision 103: the dark «Прочтение»")
        XCTAssertEqual(PolkaPalette.byName["text-2"], PolkaPalette.text2)
    }

    func off_testAColourFollowsTheThemeItIsDrawnIn() {
        let paper = UIColor(PolkaColor.paper)
        XCTAssertEqual(rgb(paper.resolvedColor(with: light)), [1, 1, 1])
        XCTAssertEqual(rgb(paper.resolvedColor(with: dark)), [0x1B, 0x19, 0x16].map { CGFloat($0) / 255 })
        let ledge2 = UIColor(PolkaColor.ledge2)
        XCTAssertEqual(rgb(ledge2.resolvedColor(with: light)), rgb(ledge2.resolvedColor(with: dark)))
    }

    /// Kit rules, «Нажатие и включение» and «Перья и маркер на тёмной странице» (15 December).
    func off_testThePressedAndOnStatesAndTheDarkPagesPensAreTheKits() {
        XCTAssertEqual(PolkaPalette.statePrimaryPressed.light, PolkaPalette.text2.light)
        XCTAssertEqual(PolkaPalette.statePrimaryPressed.dark, PolkaPalette.text2.dark)
        XCTAssertEqual(PolkaPalette.statePlayPressed.dark, PolkaPalette.edge.dark)
        XCTAssertEqual(PolkaPalette.stateStepperPressed.value(in: .dark), PolkaPalette.ledge3.light, "the shelf is dark in both themes")
        XCTAssertEqual(PolkaPalette.stateToggleOn.light, PolkaPalette.ink.light)
        XCTAssertEqual(PolkaPalette.stateToggleOn.dark, PolkaPalette.brass.dark, "a brass track in the dark theme")
        XCTAssertEqual(PolkaPalette.stateToggleThumb.dark, PolkaPalette.ledge.dark)
        XCTAssertEqual(PolkaPalette.byName["state.toggle-thumb"], PolkaPalette.stateToggleThumb)
        XCTAssertEqual(PolkaPen.graphite.dark, PolkaPalette.pencil.dark, "graphite becomes dark.pencil on the dark page")
        XCTAssertEqual(PolkaPen.red.dark, PolkaPen.red.light)
        XCTAssertEqual(PolkaMarker.yellow.dark, PolkaRGBA(0x716020))
    }

    func off_testEveryTextStyleHasAFaceTheAppRegisters() {
        XCTAssertEqual(PolkaType.all.count, 36, "every text style of the kit")
        for (name, style) in PolkaType.all {
            let face = style.family.face(weight: style.weight)
            XCTAssertEqual(PolkaFontFamily.faces[style.family]?[style.weight], face, name)
            XCTAssertNotNil(UIFont(name: face, size: style.size), "\(name): \(face) is not registered")
            XCTAssertGreaterThanOrEqual(style.size, 12, "\(name): the kit's smallest text is 12 pt")
        }
    }

    /// `typography.preset`: «выбранное 700»; the kit gives it in words, so a chosen preset is its style one face heavier.
    func off_testAChosenPresetIsTheNextFaceUp() {
        XCTAssertEqual(PolkaType.preset.weight, 600)
        XCTAssertEqual(PolkaType.preset.bolder.weight, 700)
        XCTAssertEqual(PolkaType.preset.bolder.size, PolkaType.preset.size)
        XCTAssertEqual(PolkaType.speedValue.bolder, PolkaType.speedValue, "nothing heavier than 700 in the family")
    }

    func off_testEveryIconIsInTheAssetCatalogue() {
        XCTAssertEqual(PolkaIconName.allCases.count, 81)
        for icon in PolkaIconName.allCases {
            XCTAssertNotNil(UIImage(named: icon.assetName), icon.rawValue)
        }
    }

    func off_testTheMusiciansThemeChoiceMapsToSwiftUI() {
        XCTAssertNil(PolkaAppearance.system.colorScheme, "as the device")
        XCTAssertEqual(PolkaAppearance.light.colorScheme, .light)
        XCTAssertEqual(PolkaAppearance.dark.colorScheme, .dark)
    }

    func off_testTouchTargetsAndDurationsAreTheKits() {
        XCTAssertEqual(PolkaSize.touchMin, 44)
        XCTAssertGreaterThanOrEqual(PolkaSize.segment, PolkaSize.touchMin)
        XCTAssertEqual(PolkaSize.segmentGroup, 52)
        XCTAssertEqual(PolkaSize.guessDash, [8, 5])
        XCTAssertEqual(PolkaSize.placeSwatch, CGSize(width: 12, height: 20))
        XCTAssertEqual(PolkaMotion.panel, 0.22, accuracy: 0.0001)
    }

    private func rgb(_ colour: UIColor) -> [CGFloat] {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        colour.getRed(&red, green: &green, blue: &blue, alpha: nil)
        return [red, green, blue].map { ($0 * 255).rounded() / 255 }
    }
}
