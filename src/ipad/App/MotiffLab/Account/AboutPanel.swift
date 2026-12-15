import SwiftUI

/// Settings · About: the version, the commit and the date of this build, and the environment the iPad works in;
/// «Написать о проблеме» (v1.17, `ProblemReportRow`); in Test, «Очистить всё»; «Для проверки» while it is shown
/// (`TestingSection`); last the licences (`Licences`).
struct AboutPanel<Testing: View>: View {
    @ObservedObject var account: Account
    let text: UIText
    var build = BuildInfo.bundled
    /// Opened to set the scan server up (the PDF's «Настройте его в Настройках»): «Для проверки» shown, and kept so.
    var showTesting = false
    /// What «Для проверки» holds, composed by the sheet: the scan server's address and the engine.
    @ViewBuilder let testing: () -> Testing
    @AppStorage(TestingSection.key) private var testingShown = false

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
            // E-settings-9: a long press on the version shows «Для проверки» and another hides it (the lead's decision 4 of
            // 1.13); VoiceOver has the same as an action. The version's text gives way to the press: the commit says the build.
            row(text["about.version"], build.version, selectable: false)
                .frame(minHeight: CGFloat.ds("h-touch"))
                .contentShape(Rectangle())
                .onLongPressGesture { toggleTesting() }
                .accessibilityAction(named: text[testingShown ? "about.testingHide" : "about.testingShow"]) { toggleTesting() }
                .accessibilityIdentifier("ml-about-version")
            if !build.commit.isEmpty {
                row(text["about.commit"], build.commit)
            }
            if let built = build.builtText(text.language) {
                row(text["about.built"], built)
            }
            if account.isAvailable {
                HStack(spacing: CGFloat.ds("s-2")) {
                    row(text["about.environment"], text[account.environment.nameKey])
                    EnvironmentMark(account: account, text: text)
                }
            }
            // E-report-4: «Написать о проблеме» here only, under the build's lines.
            ProblemReportRow(text: text)
            if TestLibrary.offered(account) {
                TestLibraryPanel(account: account, text: text)
            }
            if testingShown {
                Rectangle().fill(Color.ds("hairline")).frame(height: 1)
                VStack(alignment: .leading, spacing: CGFloat.ds("s-4")) {
                    VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                        Text(text["about.testing"]).overline().accessibilityAddTraits(.isHeader)
                        Text(text["about.testingHint"])
                            .dsType(.caption)
                            .foregroundStyle(Color.ds("ink-2"))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    testing()
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("ml-about-testing")
            }
            Rectangle().fill(Color.ds("hairline")).frame(height: 1)
            Licences(text: text)
        }
        .onAppear { if showTesting { testingShown = true } }
    }

    private func toggleTesting() {
        withAnimation { testingShown.toggle() }
    }

    private func row(_ label: String, _ value: String, selectable: Bool = true) -> some View {
        HStack(spacing: CGFloat.ds("s-3")) {
            Text(label).dsType(.label).foregroundStyle(Color.ds("ink-2"))
            let shown = Text(value).dsType(.label).foregroundStyle(Color.ds("ink"))
            if selectable {
                shown.textSelection(.enabled)
            } else {
                shown
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// «Для проверки» in Settings · «О приложении» (v1.13 plan item 4, the lead's decision 4): what a tester changes and a player
/// never needs, the scan server's address and the engine, hidden until a long press on the version shows it; kept on this
/// iPad, so it stays shown until another long press hides it. Its one writer is `AboutPanel`.
enum TestingSection {
    static let key = "motiff.about.testing"
}
