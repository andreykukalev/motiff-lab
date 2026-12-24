import SwiftUI

/// The pencil's line at the foot of the clean paper the first time the panels go, «Коснитесь пустой бумаги, чтобы
/// вернуть» (kit rules, «Скрыть панели»; brief 4.2.16): for `paperHint` seconds, then never again on this iPad
/// (`ViewStates.takePaperHint`), though the panels came back sooner. Built as they go and gone with them; a touch goes
/// through it to the paper. VoiceOver is told that the panels are away in its own words (PolkaPanelsFollow) and brings them
/// back by the sheet's first action, so it does not read this line. It has the page's white under it: beside a
/// PDF's page the ground is dark in the dark theme.
struct PolkaPaperHint: View {
    let text: UIText
    @State private var shown = false

    var body: some View {
        VStack {
            Spacer()
            if shown {
                Text(text["polkaPiece.panels.hint"]).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, PolkaSpace.sm)
                    .background(PolkaColor.page, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                    .padding(PolkaSpace.xl)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .task {
            guard ViewStates.takePaperHint() else { return }
            shown = true
            try? await Task.sleep(for: .seconds(PolkaMeasure.paperHint))
            shown = false
        }
    }
}
