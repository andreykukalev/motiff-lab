import SwiftUI

/// One PDF picked that made no piece (canvas PD-01, PD-02): it asks for a password, or is damaged. The file, what
/// happened, what to do, and «Выбрать другой файл», which opens the choice of a PDF again. Several files are told together
/// (PolkaNotAddedDialog).
struct PolkaPdfNotAddedDialog: View {
    let file: PolkaNotAdded.File
    let text: UIText
    let another: () -> Void
    let close: () -> Void

    private var key: String { file.reason == .locked ? "polkaLibrary.pdfNotAdded.locked" : "polkaLibrary.pdfNotAdded.damaged" }

    var body: some View {
        PolkaDialog(title: text[key], width: PolkaMeasure.pdfNotAddedWidth, close: close) {
            PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaCard(row: true) {
                    HStack(spacing: PolkaSpace.md) {
                        PolkaIcon(.pdf, size: PolkaMeasure.iconShelf)
                        PolkaTitleAndDetail(title: file.name, detail: size)
                    }
                    .frame(minHeight: PolkaSize.touchMin)
                }
                .accessibilityElement(children: .combine)
                Text(text[key + ".line"]).polkaText(PolkaType.body)
                Text(text[key + ".todo"]).polkaText(PolkaType.body)
            }
            .foregroundStyle(PolkaColor.ink)
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.pdfNotAdded.another"], action: another).buttonStyle(.polka(.main))
            }
        }
        .onAppear { UIAccessibility.post(notification: .announcement, argument: text[key + ".line"]) }
    }

    /// «1,2 МБ».
    private var size: String? {
        file.bytes.map { $0.formatted(.byteCount(style: .file).locale(Locale(identifier: text.language))) }
    }
}
