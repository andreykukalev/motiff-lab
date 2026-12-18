import SwiftUI

/// The piece screen's top bar (kit rules, «Области»: 52 high; canvas B-01, B-62, P-01): «Библиотека» back, the piece's
/// title in `title-page` and what is known of it beside it in `caption`, `text-muted`, in the middle of the room between
/// the back button and the controls, on `paper` over a `hair` line. The controls at its end are the later stages' (the
/// notes' source, the pencil, «Ещё»): `trailing` holds them. A recording's screen says so before the title (`badge`,
/// «Запись» in `paper` on an `ink` plate, canvas B-10, B-145; as the kit's current letter of the index, so the dark
/// theme turns it light on the dark page, the stage 2 screens check S12), in the middle with it.
struct PolkaPieceTopBar<Trailing: View>: View {
    let title: String
    let subtitle: String?
    var badge: String?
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
                if let badge {
                    Text(badge).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.paper).lineLimit(1)
                        .padding(.horizontal, PolkaSpace.sm)
                        .padding(.vertical, PolkaSpace.xs)
                        .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
                }
                Text(title).polkaText(PolkaType.titlePage).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(PolkaTempoMark.line(subtitle, PolkaType.caption)).polkaText(PolkaType.caption)
                        .foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                }
            }
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            trailing
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(.leading, PolkaSpace.xs)
        .padding(.trailing, PolkaSpace.sm)
        .frame(height: PolkaSize.topbar)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) {
            Rectangle().fill(PolkaColor.hair).frame(height: PolkaSize.lineWidth)
        }
    }
}
