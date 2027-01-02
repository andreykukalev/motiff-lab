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

/// A piece in the list under the title (canvas SP-01, SP-02, SP-06): the stack's sign, the title with the composer under it, which open it,
/// and at the end what the list gives (its grip). On the stack's card (`place`) where the piece was left follows the composer, and the open
/// one stands on `on-soft`; it has «Открыта» everywhere. A long title is cut, the sign and the grip never.
struct PolkaStackRow<End: View>: View {
    let entry: LibraryEntry
    let held: Bool
    let open: Bool
    /// Where the piece was left, on the stack's card; nil: in «Недавние» and in what is found.
    let place: PolkaLibraryFactsWords.Place?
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
            .accessibilityLabel([entry.title, entry.composer ?? "", PolkaLibraryFactsWords.spoken(place ?? .nowhere, text: text)].filter { !$0.isEmpty }.joined(separator: ", "))
            .accessibilityValue(open ? text["polkaLibrary.open"] : "")
            end
        }
        .padding(.leading, PolkaSpace.xs)
        .fixedSize(horizontal: false, vertical: true)
        .background(open && place != nil ? PolkaColor.onSoft : Color.clear)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
            HStack(spacing: PolkaSpace.sm) {
                Text(entry.title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                if open { PolkaLibraryOpenPill(words: text["polkaLibrary.open"], small: true).layoutPriority(1) }
            }
            if let under { under.polkaText(PolkaType.cardKey).foregroundStyle(PolkaColor.textMuted) }
        }
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        .multilineTextAlignment(.leading)
    }

    /// «Фредерик Шопен · т. 26–29».
    private var under: Text? {
        let place = place ?? .nowhere
        var shown = Text(PolkaLibraryFactsWords.placeWords(place, text: text))
        // The musician's own name of a place in their hand.
        if case .own(_, _?, _) = place { shown = PolkaLibraryFactsWords.placeText(place, text: text) }
        guard let composer = entry.composer else { return place == .nowhere ? nil : shown }
        return place == .nowhere ? Text(composer) : Text(composer) + Text(PolkaLibraryFactsWords.separator) + shown
    }
}
