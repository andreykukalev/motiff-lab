import SwiftUI

/// The piece screen's top bar (kit rules, «Лист на пюпитре»: «назад (значок), название, «ещё»»; canvas PS-01, P-01,
/// R-01; `topbar` high): the way back as an icon, named for VoiceOver and a pointer; the piece's title in `title-page`
/// in the middle of the bar, whatever controls the view has, on `paper` over a `hair` line; and the controls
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
        PolkaTopBarRow {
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
            .accessibilityElement(children: .combine)
            .help(title)
            .polkaAway(away || middle != nil)
            ZStack {
                middle.polkaAway(away)
                if let counting { PolkaCountCover(notes: counting.notes, take: counting.take) }
            }
            HStack(spacing: PolkaSpace.xs) { trailing }.polkaAway(away)
        }
        .polkaCatches()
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

/// The top bar's row: the way back, the title, what stands over the title's room and the controls. The title is in the
/// middle of the whole bar, so it does not move with the controls (Andrei, 26.12, № 8); one too wide for that moves only as
/// far as its room between the way back and the controls asks, and is cut there. Controls that can be shorter (a recording's
/// name) leave it its width, or half of what the way back leaves.
struct PolkaTopBarRow: Layout {
    /// The title's left edge in a bar, for a title `width` wide in its room between `from` and `to`.
    static func title(_ width: CGFloat, middle: CGFloat, from: CGFloat, to: CGFloat) -> CGFloat {
        max(from, min(middle - width / 2, to - width))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        // What stands over the title's room takes none of its own.
        let width = [0, 1, 3].map { sizes[$0].width }.reduce(2 * PolkaSpace.xs, +)
        return CGSize(width: proposal.width ?? width, height: proposal.height ?? sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let from = bounds.minX + subviews[0].sizeThatFits(.unspecified).width + PolkaSpace.xs
        let both = max(bounds.maxX - PolkaSpace.xs - from, 0)
        let controls = ProposedViewSize(width: both - min(subviews[1].sizeThatFits(.unspecified).width, both / 2), height: bounds.height)
        let room = ProposedViewSize(width: max(both - subviews[3].sizeThatFits(controls).width, 0), height: bounds.height)
        let (to, title) = (from + (room.width ?? 0), subviews[1].sizeThatFits(room).width)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .unspecified)
        subviews[1].place(at: CGPoint(x: Self.title(title, middle: bounds.midX, from: from, to: to), y: bounds.midY), anchor: .leading, proposal: room)
        subviews[2].place(at: CGPoint(x: (from + to) / 2, y: bounds.midY), anchor: .center, proposal: room)
        subviews[3].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: controls)
    }
}
