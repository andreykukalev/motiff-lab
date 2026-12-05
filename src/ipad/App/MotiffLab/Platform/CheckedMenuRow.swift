import SwiftUI

/// A row of a list that shows its choice (the bar's mode, `ModeButton`; the switch of views, `SourcesViewMenu`; a draft's
/// choices, `DraftSheet`): the icon, the name with what follows it (a tag), the line under it, and the chosen row tinted
/// with a check. A menu insets its rows `s-1` from its edges.
struct CheckedMenuRow<Tag: View>: View {
    /// The row's icon; nil for none.
    let icon: String?
    let name: String
    /// The line under the name; nil or empty for none.
    let detail: String?
    let on: Bool
    let action: () -> Void
    @ViewBuilder let tag: () -> Tag

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: CGFloat.ds("s-3")) {
                if let icon { Icon(name: icon).foregroundStyle(Color.ds("ink-2")) }
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    HStack(spacing: CGFloat.ds("s-2")) {
                        Text(name).dsType(.bodyStrong).foregroundStyle(Color.ds("ink"))
                        tag()
                    }
                    if let detail, !detail.isEmpty {
                        Text(detail).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if on {
                    Icon(name: "check", size: CGFloat.ds("icon-s")).foregroundStyle(Color.ds("accent"))
                }
            }
            .padding(.horizontal, CGFloat.ds("s-3"))
            .padding(.vertical, CGFloat.ds("s-2"))
            .frame(minHeight: CGFloat.ds("h-touch"))
            .background(on ? Color.ds("accent-tint") : .clear, in: RoundedRectangle(cornerRadius: CGFloat.ds("r-s")))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

extension CheckedMenuRow where Tag == EmptyView {
    init(icon: String?, name: String, detail: String?, on: Bool, action: @escaping () -> Void) {
        self.init(icon: icon, name: name, detail: detail, on: on, action: action) { EmptyView() }
    }
}
