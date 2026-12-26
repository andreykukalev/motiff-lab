import SwiftUI

/// A PDF's line of pages over the shelf (canvas PS-09, PS-16; many pages PD-07): PolkaPagesLine, where a finger, led or not, opens the
/// page under it (PolkaLeafedLine). For VoiceOver one element that turns the pages.
struct PolkaPdfStrip: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController

    var body: some View {
        PolkaLeafedLine(map: { pdf.page > 0 ? PolkaPagesLineMap(count: pdf.pageCount, shown: pdf.inView, width: $0) : nil },
                        landing: { session.landing(on: $0) }, go: { session.go(to: $0) }) { map, _ in
            Canvas { context, size in
                if let map { PolkaPagesLine.draw(map, y: size.height - PolkaSpace.sm, in: &context) }
            }
        }
        .frame(height: PolkaSize.stripRest)
        .background(PolkaColor.paper)
        .allowsHitTesting(pdf.page > 0)
        .accessibilityElement()
        .accessibilityLabel(session.text["polkaPdf.line"])
        .accessibilityValue(PolkaPdfShelf.spoken(pdf, session.text))
        .accessibilityHint(session.text["polkaPdf.line.hint"])
        .accessibilityAdjustableAction { direction in session.turn(forward: direction == .increment) }
        .accessibilityHidden(pdf.page == 0)
        .accessibilityIdentifier("ml-pages-line")
    }
}
