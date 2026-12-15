import SwiftUI

/// The two views of a recognised PDF in the bar (the web app's `ViewSwitch`): the printed pages as they are, and the notes
/// read from them, as PDF | Notes («PDF | Ноты»). The words are the same in both views and on any width, so the switch
/// keeps its size and place when the view changes (#479 item 11; it said Original PDF where the bar had room, which made
/// it jump). Picking the other one calls `other`.
struct PdfNotesSwitch: View {
    let onPdf: Bool
    let text: UIText
    let other: () -> Void

    var body: some View {
        SegmentedChoice(options: [(true, text["pdf.viewPdfShort"]), (false, text["pdf.viewNotes"])], chosen: onPdf, label: text["pdf.views"]) { pdf in
            if pdf != onPdf { other() }
        }
    }
}
