import SwiftUI

/// «Оформление» of «Настройки» (canvas B-133; brief 4.15.2; #1294): the app as the iPad is set, light or dark, each choice a small
/// picture of it. The page of notes is white in all three. «Тёплая бумага», which the board draws under them, is not approved.
struct PolkaAppearancePage: View {
    let text: UIText
    @ObservedObject private var settings = DeviceSettings.shared

    var body: some View {
        // Three beside each other on a line; one under another where a word would not fit, as at the largest sizes of text.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) { choices }
            VStack(spacing: PolkaSpace.md) { choices }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaSettings.appearance"])
        .accessibilityIdentifier("ml-settings-appearance")
    }

    private var choices: some View {
        ForEach(PolkaAppearance.allCases, id: \.self) { one in
            let chosen = one == settings.appearance
            Button { settings.appearance = one } label: {
                VStack(spacing: PolkaSpace.sm) {
                    picture(one)
                    Text(text["polkaSettings.appearance.\(one.rawValue)"]).polkaText(PolkaType.label).fixedSize()
                }
                .padding(PolkaSpace.md)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(PolkaFaceStyle(on: chosen))
            .polkaSelected(chosen)
            .accessibilityIdentifier("ml-settings-appearance-\(one.rawValue)")
        }
    }

    /// The white page on the app's ground in that appearance; for «Как у iPad» half in each.
    private func picture(_ one: PolkaAppearance) -> some View {
        HStack(spacing: 0) {
            ForEach(one.colorScheme.map { [$0] } ?? [.light, .dark], id: \.self) { scheme in
                PolkaColor.paper.environment(\.colorScheme, scheme)
            }
        }
        .frame(height: PolkaMeasure.appearancePicture)
        .overlay {
            GeometryReader { ground in
                Text(verbatim: "♪ A").font(PolkaType.titlePage.fixedFont).foregroundStyle(PolkaColor.ink)
                    .frame(width: ground.size.width * PolkaMeasure.appearancePageWidth, height: PolkaMeasure.appearancePageHeight)
                    .background(PolkaColor.page)
                    .border(PolkaColor.line, width: PolkaSize.lineWidth)
                    .position(x: ground.size.width / 2, y: ground.size.height / 2)
            }
            .environment(\.colorScheme, .light)
        }
        .clipShape(RoundedRectangle(cornerRadius: PolkaRadius.sm))
        .accessibilityHidden(true)
    }
}
