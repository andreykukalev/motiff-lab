import SwiftUI

/// A PDF's map over the shelf (kit rules, «Карта пьесы»; canvas PS-09, PS-10; many pages PD-07): the shared PolkaMap with the pages as
/// brackets, the frame over what of them shows; over the finger the page. No place and no cursor: a PDF is never played.
struct PolkaPdfMap: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController
    @ObservedObject var sheet: SheetInView

    init(session: PolkaPdfSession) {
        self.session = session
        pdf = session.pdf
        sheet = session.sheet.inView
    }

    var body: some View {
        let text = session.text
        PolkaMap(length: Double(max(pdf.pageCount, 1)), shown: pdf.page > 0 ? sheet.shown?.stretch : nil,
                 leading: PolkaMapMeasure.pdfInset, trailing: PolkaMapMeasure.pdfInset,
                 words: PolkaMapWords(name: text["polkaPdf.line"], value: PolkaPdfShelf.spoken(pdf, text),
                                      plate: text.format("polkaPdf.page", PolkaPdfSession.numbers(first: pdf.page, last: pdf.lastPage))),
                 identifier: "ml-pages-line", lead: session.sheet.lead,
                 step: { later in session.turn(forward: later) }) { track, grown in
            PolkaMapPicture(track: track, grown: grown, what: Self.what(count: pdf.pageCount, pale: pdf.page == 0))
        } cursor: { _, _ in
            EmptyView()
        }
    }

    /// The pages as brackets; `pale`: none of them can be shown.
    static func what(count: Int, pale: Bool) -> PolkaMapPicture.What {
        var what = PolkaMapPicture.What()
        what.sections = (0..<max(count, 0)).map { .init(number: $0 + 1, span: Double($0)..<Double($0 + 1)) }
        what.inset = PolkaMapMeasure.pdfPageInset
        what.pale = pale
        return what
    }
}
