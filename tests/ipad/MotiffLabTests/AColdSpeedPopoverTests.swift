import SwiftUI
import XCTest

@testable import MotiffLab

/// What the speed's popover builds the first time in a run of the app (#1262), part by part: the first class of the
/// suite, so each part is made for the first time here. It prints the times and asserts nothing.
@MainActor
final class AColdSpeedPopoverTests: XCTestCase {
    private let text = UIText.of("ru")

    func testTheFirstTimeOfEachPart() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert
        defer { window.isHidden = true }
        window.isHidden = false
        func shown(_ name: String, _ view: some View) {
            for pass in 1...2 {
                let took = ContinuousClock().measure {
                    window.rootViewController = UIHostingController(rootView: view.frame(width: 440))
                    window.layoutIfNeeded()
                    CATransaction.flush()
                }
                print("OPEN-AND-ENGRAVE cold \(name) \(pass): \(took)")
            }
        }
        shown("nothing", Color.clear)
        shown("words", Text("70 %").polkaText(PolkaType.speedValue).monospacedDigit())
        shown("mark", Text(PolkaTempoMark.line("Темп пьесы: ♪ = 144 · в нотах ♩ = 72", PolkaType.label)).polkaText(PolkaType.label))
        shown("scroll", ScrollView { Text("70") })
        shown("button", Button("Ввести свой") {}.buttonStyle(.polka(.normal, place: .panel)))
        shown("presets", PolkaPresets(name: "", options: TempoReading.steps.map { PolkaOption(value: $0, title: String($0)) }, selection: .constant(100)))
        shown("slider", PolkaSlider(name: "", range: TempoReading.percentRange, value: .constant(100), step: 5, marks: TempoReading.sliderMarks) { String($0) })
        let raw = ContinuousClock().measure { _ = UISwitch() }
        print("OPEN-AND-ENGRAVE cold UISwitch() 1: \(raw)")
        shown("switch", PolkaSwitch(isOn: .constant(false), name: "", hint: nil).fixedSize())
        shown("toggle", PolkaToggle(title: text["polkaPiece.ramp"], detail: text["polkaPiece.ramp.detail"], isOn: .constant(false)))
        shown("menu", Menu("70 %") { Button("80") {} })
        shown("dropdown", PolkaDropdown(caption: "от", options: [70, 80].map { PolkaOption(value: $0, title: String($0)) }, selection: .constant(70)))
        shown("ramp", PolkaRampNumbers(tempo: TempoSetting(), text: text))
        let popover = Popover(text: text)
        for pass in 1...2 {
            window.rootViewController = UIHostingController(rootView: popover)
            window.layoutIfNeeded()
            CATransaction.flush()
            let took = ContinuousClock().measure {
                popover.open.isOpen = true
                window.layoutIfNeeded()
                CATransaction.flush()
                RunLoop.main.run(until: Date())
            }
            print("OPEN-AND-ENGRAVE cold popover \(pass): \(took)")
            popover.open.isOpen = false
        }
    }

    private final class Open: ObservableObject {
        @Published var isOpen = false
    }

    private struct Popover: View {
        @ObservedObject var open = Open()
        let text: UIText

        var body: some View {
            PolkaSpeedControl(percent: .constant(100), text: text, isOpen: $open.isOpen) { _ in
                PolkaToggle(title: text["polkaPiece.ramp"], detail: text["polkaPiece.ramp.detail"], isOn: .constant(false))
                PolkaRampNumbers(tempo: TempoSetting(), text: text)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .polkaPopoverHost()
        }
    }
}
