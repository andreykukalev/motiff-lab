import SwiftUI

/// The piece screen's top bar (kit rules, «Лист на пюпитре»: «назад (значок), название, «ещё»»; canvas PS-01, P-01,
/// R-01; `topbar` high): the way back as an icon, named for VoiceOver and a pointer; the piece's title in `title-page`
/// in the middle of the room between the back button and the controls, on `paper` over a `hair` line; and the controls
/// at its end (`trailing`: «Ещё», on a recording of a piece with notes the source before it; the pencil comes with the
/// phrases' stage). Nothing else of the piece stands here: its composer, key, metre and tempo are in «Сведения о
/// пьесе» (Andrei's answer 7 of 21.12). A title longer than its room is cut, the title alone and never a control's
/// name, whole for VoiceOver and a pointer (E-pupitr-top-1). A recording's screen says so before the title (`badge`,
/// «Запись» in `paper` on an `ink` plate, as the kit's current letter of the index, so the dark theme turns it light on
/// the dark page), in the middle with it; the notes' screen tells there that the place's notes are hidden (`plate`).
struct PolkaPieceTopBar<Trailing: View>: View {
    let title: String
    var badge: String?
    /// A state of the notes told before the title, light (canvas B-09, O-04: «Ноты спрятаны», «Фраза 3 спрятана»):
    /// `ink` on a `surface-3` plate, in the middle with the title.
    var plate: String?
    let back: PolkaAction
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            Button(action: back.perform) {
                PolkaIcon(.left, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(back.title)
            .help(back.title)
            HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                if let badge {
                    Text(badge).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.paper).lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, PolkaSpace.sm)
                        .padding(.vertical, PolkaSpace.xs)
                        .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRadius.xs))
                }
                if let plate {
                    Text(plate).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.ink).lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, PolkaSpace.md)
                        .padding(.vertical, PolkaSpace.xs)
                        .background(PolkaColor.surface3, in: Capsule())
                        .accessibilityIdentifier("ml-notes-plate")
                }
                Text(title).polkaText(PolkaType.titlePage).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .help(title)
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
