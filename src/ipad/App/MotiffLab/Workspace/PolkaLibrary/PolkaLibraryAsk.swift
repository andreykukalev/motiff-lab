import SwiftUI

/// A confirmation of the library (kit rules, «Опасное действие»: asked only when it cannot be undone): what goes, in
/// words, then «Отмена» and the action in `danger`. The library's dialog, narrow.
struct PolkaLibraryConfirm: View {
    let title: String
    let line: String
    let action: String
    let text: UIText
    let confirm: () -> Void
    let close: () -> Void

    var body: some View {
        PolkaDialog(title: title, width: PolkaMeasure.dialogNarrowWidth, close: close) {
            EmptyView()
        } content: {
            Text(line).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(action) {
                    close()
                    confirm()
                }
                .buttonStyle(.polka(.danger))
            }
        }
        .onAppear { UIAccessibility.post(notification: .announcement, argument: line) }
    }
}
