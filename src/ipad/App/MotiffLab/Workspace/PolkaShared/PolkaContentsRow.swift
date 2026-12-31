import SwiftUI

/// A row of the list of bookmarks (NT-05; a recording's, ZV-34): the number and the name in the musician's hand, the bars
/// (a recording's: the time) under the name or, with no name, alone; the chosen one on `band` with an `edge` stripe at its start; «•••» at its
/// end where there is what to do with it.
struct PolkaContentsRow: View {
    struct Menu {
        let text: UIText
        let rename: () -> Void
        let delete: () -> Void
    }

    var number: String?
    var name = ""
    let detail: String
    /// What VoiceOver says of it; nil: the words as shown.
    var spoken: String?
    var chosen = false
    var menu: Menu?
    let touch: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: touch) { face }
                .buttonStyle(PolkaPressStyle(cornerRadius: 0))
                .accessibilityLabel(spoken ?? detail)
                .polkaSelected(chosen)
                .accessibilityActions {
                    if let menu {
                        Button(menu.text["polkaPiece.bookmark.rename"], action: menu.rename)
                        Button(menu.text["polkaPiece.bookmark.delete"], action: menu.delete)
                    }
                }
            if let menu {
                PolkaRowMenu(name: menu.text["polkaPiece.bookmark.more"], of: spoken ?? detail, iconSize: PolkaBarMeasure.icon,
                             target: PolkaBookmarkMeasure.more) { close in
                    PolkaMoreItem(title: menu.text["polkaPiece.bookmark.rename"], sign: .icon(.pencil), close: close, action: menu.rename)
                    PolkaRule(colour: PolkaColor.hair)
                    PolkaMoreItem(title: menu.text["polkaPiece.bookmark.delete"], sign: .icon(.trash), close: close, action: menu.delete)
                }
                .padding(.trailing, PolkaSpace.xs)
            }
        }
        .background(chosen ? PolkaColor.band : Color.clear)
        .background(PolkaColor.paper)
        .overlay(alignment: .leading) {
            if chosen { Rectangle().fill(PolkaColor.edge).frame(width: PolkaBookmarkMeasure.stripe).allowsHitTesting(false) }
        }
        .overlay(alignment: .bottom) { PolkaRule(colour: PolkaColor.hair) }
    }

    private var face: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(number ?? "").polkaText(PolkaType.handPlace).foregroundStyle(PolkaColor.pencil).lineLimit(1).fixedSize()
                .frame(minWidth: PolkaMeasure.phraseRowNumber, alignment: .leading)
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                if !name.isEmpty { Text(name).polkaText(PolkaType.handPlace).foregroundStyle(PolkaColor.pencil).lineLimit(2) }
                Text(detail)
                    .polkaText(name.isEmpty ? PolkaType.label.sized(PolkaBookmarkMeasure.barsAlone) : PolkaType.caption.sized(PolkaBookmarkMeasure.bars))
                    .foregroundStyle(name.isEmpty ? PolkaColor.ink : PolkaColor.textMuted).monospacedDigit()
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.leading, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.sm)
        .frame(maxWidth: .infinity, minHeight: PolkaBookmarkMeasure.row, alignment: .leading)
        .contentShape(Rectangle())
    }
}
