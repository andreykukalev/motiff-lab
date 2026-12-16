import SwiftUI

/// A dialog of the library (kit rules, «Области»: in the middle, corners `radius.2xl`, `scrim` under it, the `dialog`
/// shadow; canvas B-26, B-61, B-139): a `paper` card with its title in `title-panel` and its close or «Готово» at the
/// header's end over a `line` rule, its content inside the kit's 20, and its footer. In portrait it narrows to the
/// screen's width with the kit's margins (plan, «Книжная ориентация»). A touch on the scrim closes it, as the canvas's
/// dimmed library under it suggests; VoiceOver reads it as modal and its escape closes it.
struct PolkaLibraryDialog<Trailing: View, Content: View, Footer: View>: View {
    let title: String
    let width: CGFloat
    let close: () -> Void
    @ViewBuilder let trailing: Trailing
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    /// The content's own height as last laid out; nil before that.
    @State private var insideHeight: CGFloat?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xxl)
        ZStack {
            PolkaColor.scrim
                .ignoresSafeArea()
                .onTapGesture(perform: close)
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                HStack(spacing: PolkaSpace.md) {
                    Text(title).polkaText(PolkaType.titlePanel).foregroundStyle(PolkaColor.ink).lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    trailing
                }
                .padding(.leading, PolkaSpace.xl)
                .padding(.trailing, PolkaSpace.sm)
                .frame(minHeight: PolkaSize.panelHeader)
                .overlay(alignment: .bottom) { PolkaRule() }
                // As high as its content, scrolling only when the room is lower than that: the screen, or what the
                // keyboard leaves of it. The same view either way, so a field typed in keeps the keyboard as the
                // keyboard takes the room (two views to choose from made the field anew, and it lost the keyboard).
                ScrollView {
                    inside.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { insideHeight = $0 }
                }
                .frame(maxHeight: insideHeight)
                .scrollBounceBehavior(.basedOnSize)
                footer
            }
            .frame(maxWidth: width)
            .background(PolkaColor.paper, in: shape)
            .clipShape(shape)
            .polkaShadow(PolkaShadow.dialog)
            .padding(PolkaSpace.xl)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, close)
        }
    }

    private var inside: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PolkaSpace.xl)
    }
}

/// The close button of a dialog's header: the cross in 44.
struct PolkaLibraryCloseButton: View {
    let title: String
    let close: () -> Void

    var body: some View {
        Button(action: close) {
            PolkaIcon(.x, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaSize.touchMin / 2))
        .accessibilityLabel(title)
    }
}
