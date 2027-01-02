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
            PolkaIcon(held ? .stopkaLezhit : .stopkaDobavit, size: PolkaStackMeasure.icon, flat: !held && !able)
                .foregroundStyle(PolkaColor.nodata)
                .frame(width: PolkaSize.stackSign)
                .frame(minHeight: PolkaSize.touchMin, maxHeight: .infinity)
        }
        .buttonStyle(PolkaPressStyle())
        .disabled(!held && !able)
        .accessibilityLabel(words)
        .help(words)
    }

    /// What a touch of it did, for VoiceOver, whose row may be gone; `held` before the touch.
    static func say(_ edit: StackEdit, held: Bool, _ text: UIText) {
        guard case .done = edit else { return }
        UIAccessibility.post(notification: .announcement, argument: text[held ? "polkaStack.removed" : "polkaStack.added"])
    }
}

/// A piece in the list under the title (canvas SP-01, SP-02, SP-06): the stack's sign, the title with the composer,
/// the playlists and the tags in one line under it (`LibraryEntry.belongs`), which open it, and at the end what the list gives (its grip). The open one has «Открыта», and on the stack's card (`card`) stands on `on-soft`.
/// A long line is cut, the sign and the grip never.
struct PolkaStackRow<End: View>: View {
    let entry: LibraryEntry
    let held: Bool
    let open: Bool
    let card: Bool
    let text: UIText
    let toggle: () -> Void
    let press: () -> Void
    @ViewBuilder let end: End
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaStackSign(title: entry.title, held: held, able: entry.project != nil, text: text, toggle: toggle)
            Button(action: press) {
                words
                    .padding(.vertical, PolkaSpace.xs)
                    .frame(maxWidth: .infinity, minHeight: PolkaStackMeasure.row, maxHeight: .infinity, alignment: .leading)
            }
            .buttonStyle(PolkaPressStyle())
            .accessibilityLabel(([entry.title] + entry.belongs).joined(separator: ", "))
            .accessibilityValue(open ? text["polkaLibrary.open"] : "")
            end
        }
        .padding(.leading, PolkaSpace.xs)
        .fixedSize(horizontal: false, vertical: true)
        .background(open && card ? PolkaColor.onSoft : Color.clear)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
            HStack(spacing: PolkaSpace.sm) {
                Text(entry.title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                if open { PolkaLibraryOpenPill(words: text["polkaLibrary.open"], small: true).layoutPriority(1) }
            }
            if !entry.belongs.isEmpty {
                Text(entry.belongs.joined(separator: PolkaLibraryFactsWords.separator)).polkaText(PolkaType.cardKey).foregroundStyle(PolkaColor.textMuted)
            }
        }
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        .multilineTextAlignment(.leading)
    }
}

extension LibraryEntry {
    /// What tells one piece from another where it is picked: «Фредерик Шопен · Концерт в мае · вальс»; only what it has.
    var belongs: [String] { ([composer].compactMap(\.self) + playlists + tags).filter { !$0.isEmpty } }
}
