import SwiftUI

/// The PDF's overflow: Sources and the Circle (in the bar until v1.11, plan item 1, as on the notes' More), and Download the
/// PDF (the bytes as added, through the share sheet). Recognise notes is in the bar.
struct PdfMore: View {
    @ObservedObject var pdf: PdfController
    let text: UIText
    /// Sources over the pages; nil where the PDF has none (a PDF linked in Files, or read before Sources).
    let openSources: (() -> Void)?
    /// The Reference's circle of fifths.
    let openReference: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            if let openSources {
                MoreItem(icon: "sources", word: text["sources.title"], action: openSources)
            }
            MoreItem(icon: "keysig", word: text["reference.open"], action: openReference)
                .accessibilityHint(text["reference.openHint"])
            if let url = pdf.shareable {
                Rectangle().fill(Color.ds("hairline")).frame(height: 1)
                ShareLink(item: url) {
                    HStack(spacing: CGFloat.ds("s-2")) {
                        Icon(name: "export")
                        Text(text["pdf.download"])
                    }
                }
                .buttonStyle(DSButtonStyle(kind: .quiet))
            }
        }
        .padding(CGFloat.ds("s-4"))
        .frame(width: 320, alignment: .leading)
        .background(Color.ds("surface"))
    }
}
