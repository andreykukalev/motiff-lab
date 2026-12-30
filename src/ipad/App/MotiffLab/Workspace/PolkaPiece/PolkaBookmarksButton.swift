import SwiftUI

private struct PolkaTopBarWidthKey: EnvironmentKey {
    static let defaultValue = CGFloat.infinity
}

extension EnvironmentValues {
    /// How wide the top bar is, for a control of it with a word (PolkaPieceTopBar sets it).
    var polkaTopBarWidth: CGFloat {
        get { self[PolkaTopBarWidthKey.self] }
        set { self[PolkaTopBarWidthKey.self] = newValue }
    }
}

/// «Закладки» in the notes' top bar (kit rules, «Верхняя строка»; canvas NT-01, NT-05): opens the list of the bookmarks at the right
/// and closes it, lit in a brass frame while it is open; under 1000 pt its sign alone. A third of the screen has no room for it (PD-10): there
/// the list is «Оглавление» of «Ещё».
struct PolkaBookmarksButton: View {
    let text: UIText
    /// The list is open.
    let open: Bool
    let press: () -> Void
    @Environment(\.polkaTopBarWidth) private var width

    var body: some View {
        if width >= PolkaBarMeasure.composerLeast {
            let worded = width >= PolkaBookmarkMeasure.wordLeast
            let title = text["polkaPiece.bookmarks"]
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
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
                .background(open ? PolkaColor.band : Color.clear, in: shape)
                .overlay { if open { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeEdge).allowsHitTesting(false) } }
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
