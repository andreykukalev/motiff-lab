import SwiftUI

private struct PolkaBarHoldsBookmarksKey: EnvironmentKey {
    static let defaultValue = true
}

private struct PolkaTopBarWidthKey: EnvironmentKey {
    static let defaultValue = CGFloat.infinity
}

extension EnvironmentValues {
    /// How wide the top bar is, for a control of it with a word (PolkaPieceTopBar sets it).
    var polkaTopBarWidth: CGFloat {
        get { self[PolkaTopBarWidthKey.self] }
        set { self[PolkaTopBarWidthKey.self] = newValue }
    }

    /// Whether the top bar has room for «Закладки» now (PolkaPieceTopBar sets it).
    var polkaBarHoldsBookmarks: Bool {
        get { self[PolkaBarHoldsBookmarksKey.self] }
        set { self[PolkaBarHoldsBookmarksKey.self] = newValue }
    }
}

extension View {
    /// How a button of the top bar looks while what it turns on is on (canvas NT-05, NT-11): `band` in a frame of `edge`.
    func polkaBarLit(_ on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return background(on ? PolkaColor.band : Color.clear, in: shape)
            .overlay { if on { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeEdge).allowsHitTesting(false) } }
    }
}

/// The empty place of «Закладки» on a screen that has it not, as wide as the button on the notes, so that the title and the pair stand still
/// from one to the other (`PolkaBarPlace` is the place of a sign alone).
struct PolkaBookmarksPlace: View {
    let text: UIText

    var body: some View {
        PolkaBookmarksButton(text: text, open: false, press: {}).hidden()
    }
}

/// «Закладки» in the notes' top bar (kit rules, «Верхняя строка»; canvas NT-01, NT-05): opens the list of the bookmarks at the right
/// and closes it, lit in a brass frame while it is open; under 1000 pt, beside the pencil's capsule and in the
/// window «Падающие ноты» (`worded` false) its sign alone. A window narrower than a third of an 11″ screen
/// has no room for it beside the title (PD-09), nor a third beside the capsule: there the list is «Оглавление» of «Ещё».
struct PolkaBookmarksButton: View {
    let text: UIText
    /// The list is open.
    let open: Bool
    /// Whether the word stands beside the sign where the bar has room for it.
    var worded = true
    let press: () -> Void
    @Environment(\.polkaTopBarWidth) private var width
    @Environment(\.polkaBarHoldsBookmarks) private var held

    var body: some View {
        if held {
            let worded = worded && width >= PolkaBookmarkMeasure.wordLeast
            let title = text["polkaPiece.bookmarks"]
            Button(action: press) {
                HStack(spacing: PolkaSpace.sm) {
                    if open {
                        PolkaSign(.bookmarkOn, size: CGSize(width: PolkaBarMeasure.icon, height: PolkaBarMeasure.icon))
                    } else {
                        PolkaIcon(.bookmark, size: PolkaBarMeasure.icon)
                    }
                    if worded { Text(title).polkaText(PolkaType.label.sized(PolkaBarMeasure.word)).lineLimit(1).fixedSize() }
                }
                .padding(.leading, worded ? PolkaSpace.md : 0)
                .padding(.trailing, worded ? PolkaSpace.lg : 0)
                .frame(minWidth: PolkaSize.control, minHeight: PolkaSize.control)
                .polkaBarLit(open)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.lg))
            // As the bar's other words (E-pupitr-top-4).
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityLabel(title)
            .help(title)
            .polkaSelected(open)
            .accessibilityIdentifier("ml-bookmarks")
        }
    }
}
