import SwiftUI

/// The stack's sign at the start of a piece's row (kit rules, «Строка», «Список под названием»; canvas SP-01, SP-03): on the stack
/// or not, `size.stack-sign` wide and as high as the row; a touch puts the piece on the stack or takes it off. A piece whose file
/// cannot be read now is not put there (`able`).
struct PolkaStackSign: View {
    let title: String
    let held: Bool
    var able = true
    let text: UIText
    let toggle: () -> Void

    var body: some View {
        let words = text.format(held ? "polkaStack.remove" : "polkaStack.put", title)
        Button(action: toggle) {
            PolkaIcon(held ? .stopkaLezhit : .stopkaDobavit, size: PolkaStackMeasure.icon)
                .foregroundStyle(held ? PolkaColor.edge : able ? PolkaColor.textMuted : PolkaColor.nodata)
                .frame(width: PolkaSize.stackSign)
                .frame(minHeight: PolkaSize.touchMin, maxHeight: .infinity)
        }
        .buttonStyle(PolkaPressStyle())
        .disabled(!held && !able)
        .accessibilityLabel(words)
        .help(words)
    }
}

/// A piece in the list under the title (canvas SP-01, SP-02): the stack's sign, the title with its composer under it and where the
/// piece was left, which open it, and at the end what the list gives (its grip). The open one stands on `on-soft` with «Открыта».
struct PolkaStackRow<End: View>: View {
    let entry: LibraryEntry
    let held: Bool
    let open: Bool
    let place: PolkaLibraryFactsWords.Place
    let text: UIText
    let toggle: () -> Void
    let press: () -> Void
    @ViewBuilder let end: End
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 0) {
            PolkaStackSign(title: entry.title, held: held, text: text, toggle: toggle)
            Button(action: press) {
                HStack(spacing: PolkaSpace.sm) {
                    words
                    Spacer(minLength: 0)
                    PolkaLibraryPlace(place: place, text: text).layoutPriority(1)
                }
                .padding(.vertical, PolkaSpace.xs)
                .padding(.trailing, PolkaSpace.sm)
                .frame(maxWidth: .infinity, minHeight: PolkaStackMeasure.row, maxHeight: .infinity)
            }
            .buttonStyle(PolkaPressStyle())
            .accessibilityLabel([entry.title, entry.composer ?? "", PolkaLibraryFactsWords.spoken(place, text: text)].filter { !$0.isEmpty }.joined(separator: ", "))
            .accessibilityValue(open ? text["polkaLibrary.open"] : "")
            end
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(open ? PolkaColor.onSoft : Color.clear)
        .overlay(alignment: .bottom) { Rectangle().fill(PolkaColor.line).frame(height: PolkaSize.lineWidth) }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
            HStack(spacing: PolkaSpace.sm) {
                Text(entry.title).polkaText(PolkaType.cardTitle).foregroundStyle(PolkaColor.ink)
                if open { PolkaLibraryOpenPill(words: text["polkaLibrary.open"]) }
            }
            if let composer = entry.composer {
                Text(composer).polkaText(PolkaType.cardKey).foregroundStyle(PolkaColor.textMuted)
            }
        }
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        .multilineTextAlignment(.leading)
    }
}
