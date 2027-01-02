import SwiftUI

/// «О приложении» of «Настройки» (canvas B-138): the app and which build it is, what it is built on (`PolkaCredits`), and how the
/// stylus's last stroke ended (`LastStroke`), for the musician to say what an iPad with a real stylus did.
struct PolkaAboutPage: View {
    let text: UIText
    private let build = BuildInfo.bundled
    private let stroke = LastStroke.saved

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.lg) {
            HStack(spacing: PolkaFormMeasure.inset) {
                if let icon = Self.icon {
                    Image(uiImage: icon).resizable()
                        .frame(width: PolkaMeasure.aboutIcon, height: PolkaMeasure.aboutIcon)
                        .clipShape(RoundedRectangle(cornerRadius: PolkaRadius.md))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    Text(AppIdentity.name).polkaText(PolkaType.titlePanel).foregroundStyle(PolkaColor.ink)
                    Text(version).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
            Text(text["polkaSettings.about.builtOn"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(PolkaCredits.Group.allCases, id: \.self) { group in
                    if group != PolkaCredits.Group.allCases.first { PolkaRule() }
                    PolkaCreditsRow(group: group, text: text)
                }
            }
            .polkaRaised()
            PolkaSettingsRow(title: text["polkaSettings.about.stroke"], detail: Self.line(stroke, text)) {}
                .polkaPlate()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-settings-about")
    }

    /// The app's own icon, as the Home Screen has it; nil in a bundle that names none.
    private static var icon: UIImage? {
        let icons = (Bundle.main.infoDictionary?["CFBundleIcons~ipad"] ?? Bundle.main.infoDictionary?["CFBundleIcons"]) as? [String: Any]
        let files = (icons?["CFBundlePrimaryIcon"] as? [String: Any])?["CFBundleIconFiles"] as? [String]
        return files?.last.flatMap { UIImage(named: $0) }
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
