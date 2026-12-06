import SwiftUI

/// What every sheet of the app may wear (moved out of `Import/AddPiece` in v1.12, its users being in several folders): the
/// close button at its top right and its height fitted to what it holds. A sheet's own content does not belong here.

/// The close button at the top right of a sheet, which closes it.
struct SheetCloseButton: View {
    let text: UIText
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button {
            dismiss()
        } label: {
            Icon(name: "close")
                .foregroundStyle(Color.ds("ink-2"))
                .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
        }
        .accessibilityLabel(text["library.close"])
    }
}

/// A sheet as tall as what it holds (v0.5.6, #533 sections 1 and 8): all of it in view the moment it opens, with no empty
/// space under it and nothing below the edge to drag up for; the full height stays one drag away for larger text. Put it
/// on the sheet's own content, inside any scroll view.
struct FittedSheet: ViewModifier {
    @State private var height: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .presentationDetents(height > 0 ? [.height(height), .large] : [.medium, .large])
    }
}

extension View {
    /// The sheet as tall as this content (`FittedSheet`).
    func fittedSheet() -> some View { modifier(FittedSheet()) }
}
