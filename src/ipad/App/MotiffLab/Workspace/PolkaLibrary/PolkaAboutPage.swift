import SwiftUI

/// «О приложении» of «Настройки» (canvas B-138): the app and which build it is, and how the stylus's last stroke ended
/// (`LastStroke`), for the musician to say what an iPad with a real stylus did. What it is built on comes at stage 10.
struct PolkaAboutPage: View {
    let text: UIText
    private let build = BuildInfo.bundled
    private let stroke = LastStroke.saved

    var body: some View {
        PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaSettingsRow(title: "Motiff Lab", detail: version) {}
                PolkaSettingsRow(title: text["polkaSettings.about.stroke"], detail: Self.line(stroke, text)) {}
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("ml-settings-about")
    }

    private var version: String {
        ([text.format("polkaSettings.about.version", build.version)] + [build.builtText(text.language)].compactMap { $0 }).joined(separator: " · ")
    }

    /// When the stroke was written and how far it came.
    static func line(_ stroke: LastStroke?, _ text: UIText) -> String {
        guard let stroke else { return text["polkaSettings.about.stroke.none"] }
        let format = Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: text.language))
        return text.format("polkaSettings.about.stroke.line", stroke.at.formatted(format), text["polkaSettings.about.stroke.\(stroke.step.rawValue)"])
    }
}
