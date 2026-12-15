import SwiftUI

/// The piece screen's top bar (kit rules, «Области»: 52 high; canvas B-01, B-62, P-01): «Библиотека» back, the piece's
/// title in `title-page` and what is known of it beside it in `caption`, `text-muted`, on `paper` over a `hair` line. The
/// controls at its end are the later stages' (the notes' source, the pencil, «Ещё»): `trailing` holds them.
struct PolkaPieceTopBar<Trailing: View>: View {
    let title: String
    let subtitle: String?
    let back: PolkaAction
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            Button(action: back.perform) {
                HStack(spacing: PolkaSpace.xxs) {
                    PolkaIcon(.left, size: PolkaMeasure.iconLarge)
                    Text(back.title).polkaText(PolkaType.label)
                }
                .padding(.trailing, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(surface: .paper))
            HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                Text(title).polkaText(PolkaType.titlePage).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                }
            }
            .padding(.leading, PolkaSpace.sm)
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            trailing
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(.leading, PolkaSpace.xs)
        .padding(.trailing, PolkaSpace.sm)
        .frame(height: PolkaSize.topbar)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) {
            Rectangle().fill(PolkaColor.hair).frame(height: PolkaMeasure.lineWidth)
        }
    }
}
