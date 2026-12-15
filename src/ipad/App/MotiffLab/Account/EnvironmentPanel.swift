import SwiftUI

/// The marks of the environment in the library (Andrei, 2026-11-12: always know which database): «Тест» beside the
/// library's name in Test, as the web test site's title starts with «Тест · », and in a version build a line saying
/// whether Main is read only. Nothing in a build from main working in Main.
struct EnvironmentMark: View {
    @ObservedObject var account: Account
    let text: UIText

    var body: some View {
        if account.environment == .test {
            Text(text["environment.mark"])
                .dsType(.label)
                .foregroundStyle(Color.ds("danger"))
                .padding(.horizontal, CGFloat.ds("s-2"))
                .padding(.vertical, CGFloat.ds("s-1"))
                .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-xs")).strokeBorder(Color.ds("danger")))
                .fixedSize()
                .accessibilityLabel(text["environment.markLabel"])
        }
    }
}

/// The line under the library's name in a version build working in Main: read only, or writing on.
struct MainEnvironmentLine: View {
    @ObservedObject var account: Account
    let text: UIText

    var body: some View {
        if account.environment == .main, account.isVersionBuild {
            Text(text[account.writes ? "environment.writing" : "environment.readOnly"])
                .dsType(.label)
                .foregroundStyle(account.writes ? Color.ds("danger") : Color.ds("ink-2"))
        }
    }
}

/// Settings' environment row (Andrei, 2026-11-12), in the Account section: «Окружение: Основное | Тестовое», each change
/// confirmed in a dialog that names where it goes and that the library changes; in a version build working in Main, the
/// read-only line and «Разрешить запись в Основное», confirmed too.
struct EnvironmentPanel: View {
    @ObservedObject var account: Account
    let text: UIText
    @State private var target: ServerEnvironment?
    @State private var allowing = false

    var body: some View {
        if account.offersEnvironmentChoice {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                HStack(spacing: CGFloat.ds("s-2")) {
                    Text(text["environment.title"]).dsType(.label).foregroundStyle(Color.ds("ink"))
                    EnvironmentMark(account: account, text: text)
                }
                SegmentedChoice(
                    options: ServerEnvironment.allCases.map { ($0, text[$0.nameKey]) },
                    chosen: account.environment,
                    label: text["environment.title"]
                ) { chosen in
                    if chosen != account.environment { target = chosen }
                }
                Text(text["environment.hint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                if account.environment == .main, account.isVersionBuild {
                    mainWrites
                }
            }
            .alert(text.format("environment.switchTitle", text[(target ?? .main).nameKey]), isPresented: Binding(get: { target != nil }, set: { if !$0 { target = nil } })) {
                Button(text["environment.switch"]) {
                    guard let chosen = target else { return }
                    target = nil
                    Task { await account.switchEnvironment(to: chosen) }
                }
                Button(text["common.cancel"], role: .cancel) { target = nil }
            } message: {
                Text(text[switchMessage])
            }
        }
    }

    private var switchMessage: String {
        guard target == .main else { return "environment.switchToTest" }
        return account.isVersionBuild && !account.mainWritesAllowed ? "environment.switchToMainReadOnly" : "environment.switchToMain"
    }

    /// Main in a version build: read only until the player allows writing for this build.
    private var mainWrites: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            Toggle(text["environment.allowWrites"], isOn: Binding(get: { account.mainWritesAllowed }, set: { on in
                if on { allowing = true } else { account.allowMainWrites(false) }
            }))
            .dsType(.label)
            .foregroundStyle(Color.ds("ink"))
            .tint(Color.ds("danger"))
            Text(text[account.writes ? "environment.writing" : "environment.readOnly"])
                .dsType(.caption)
                .foregroundStyle(account.writes ? Color.ds("danger") : Color.ds("ink-2"))
            if !account.writes {
                Text(text["environment.readOnlyHint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            }
        }
        .alert(text["environment.allowWritesTitle"], isPresented: $allowing) {
            Button(text["environment.allowWritesConfirm"], role: .destructive) { account.allowMainWrites(true) }
            Button(text["common.cancel"], role: .cancel) {}
        } message: {
            Text(text["environment.allowWritesMessage"])
        }
    }
}
