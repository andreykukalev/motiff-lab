import SwiftUI

/// The piece screen's top bar (kit rules, «Лист на пюпитре»: «назад (значок), название, «ещё»»; canvas PS-01, P-01,
/// R-01; `topbar` high): the way back as an icon, named for VoiceOver and a pointer; the piece's title in `title-page`
/// in the middle of the room between the back button and the controls, on `paper` over a `hair` line; and the controls
/// at its end (`trailing`: «Ещё», on the notes the pencil before it, on a recording of a piece with notes the source).
/// While the pencil's lens is on, its capsule stands in the title's place (`middle`), in the room between the back
/// button and the controls and never over them. Nothing else of the piece stands here: its composer, key, metre and tempo are in «Сведения о
/// пьесе» (Andrei's answer 7 of 21.12). A title longer than its room is cut, the title alone and never a control's
/// name, whole for VoiceOver and a pointer (E-pupitr-top-1); it grows with the text to the first accessibility size, what
/// the bar has the height for (E-pupitr-top-4). The screen's state stands before the title on a light
/// plate, in the middle with it (`plate`; kit rules, «Состояние экрана светлой плашкой»). While the panels are away
/// (PolkaPanelsAway) nothing of it is seen but the count before the music, where it always stands (kit rules, «Скрыть панели»).
struct PolkaPieceTopBar<Trailing: View>: View {
    let title: String
    /// The title for VoiceOver where it writes bars in numerals («5–8» is said «такты 5–8»); nil: the title as shown.
    var titleSpoken: String?
    /// The screen's state told before the title: «Крупно», «Два места рядом», «Запись», «Фраза 3 спрятана» (canvas B-08b,
    /// B-21, B-10, O-04): `ink` on a light `surface-3` plate, in the middle with the title.
    var plate: String?
    /// What stands in the title's place instead of it (the pencil's capsule), in the title's room alone.
    var middle: AnyView?
    /// The count before the music, whose beats lie over the title's room while it goes (PS-06); nil: none is counted here.
    var counting: PolkaCounting?
    let back: PolkaAction
    @ViewBuilder let trailing: Trailing
    @Environment(\.polkaPanelsAway) private var away

    var body: some View {
        HStack(spacing: PolkaSpace.xs) {
            Button(action: back.perform) {
                PolkaIcon(.left, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(back.title)
            .help(back.title)
            .polkaAway(away)
            HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                if let plate {
                    Text(plate).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.ink).lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, PolkaSpace.md)
                        .padding(.vertical, PolkaSpace.xs)
                        .background(PolkaColor.surface3, in: Capsule())
                        .accessibilityIdentifier("ml-notes-plate")
                }
                Text(title).polkaText(PolkaType.titlePage).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    .accessibilityLabel(titleSpoken ?? title)
                    .accessibilityAddTraits(.isHeader)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .help(title)
            .polkaAway(away || middle != nil)
            .overlay { middle.polkaAway(away) }
            .overlay { if let counting { PolkaCountCover(notes: counting.notes, take: counting.take) } }
            Group { trailing }.polkaAway(away)
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(.leading, PolkaSpace.xs)
        .padding(.trailing, PolkaSpace.sm)
        .frame(height: PolkaSize.topbar)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) {
            Rectangle().fill(PolkaColor.hair).frame(height: PolkaSize.lineWidth).opacity(away ? 0 : 1)
        }
    }
}
