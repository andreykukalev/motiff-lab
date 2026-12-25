import SwiftUI
import UIKit

/// The next page's top over the page in view, down to the white gap where they part (canvas PD-11): its picture, and
/// across the whole view the dashed line with the names of the two parts at its end. It lies in PDFKit's document view, so
/// it zooms and scrolls with the page, and undoes that view's `scale` for itself: inside it a point is one of the screen.
final class PdfAheadView: UIView {
    /// `sheet`, where the page in view (`page`, from 1) lies in a view `width` wide, in the screen's points; `line`, how far
    /// down it the parts meet, a share of its height.
    init(_ picture: UIImage, over sheet: CGRect, width: CGFloat, line: CGFloat, page: Int, scale: CGFloat) {
        super.init(frame: CGRect(x: 0, y: 0, width: width, height: sheet.height * line))
        let top = UIImageView(image: picture)
        top.frame = CGRect(x: sheet.minX, y: 0, width: sheet.width, height: bounds.height)
        addSubview(top)
        let seam = UIHostingConfiguration { PdfAheadSeam(page: page, text: .current) }.margins(.all, 0).makeContentView()
        seam.backgroundColor = .clear
        // The page under it is white in the dark theme too.
        seam.overrideUserInterfaceStyle = .light
        seam.frame = CGRect(x: 0, y: bounds.height - PolkaSize.reach, width: width, height: 2 * PolkaSize.reach)
        addSubview(seam)
        transform = CGAffineTransform(scaleX: 1 / scale, y: 1 / scale)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }
}

/// The dashed line where the parts of two pages meet, in the middle of its room, and their names at its end: over it the
/// next page's start, under it this one's end.
private struct PdfAheadSeam: View {
    let page: Int
    let text: UIText

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            name(text.format("polkaPiece.half.next", String(page + 1)))
                .padding(.bottom, PolkaSpace.sm)
                .frame(maxHeight: .infinity, alignment: .bottom)
            PdfAheadLine()
                .stroke(PolkaColor.controlBorder, style: StrokeStyle(lineWidth: PolkaPdfMeasure.aheadLine,
                                                                     dash: [PolkaMeasure.placeOfferDash, PolkaMeasure.placeOfferDashGap]))
                .frame(height: PolkaPdfMeasure.aheadLine)
            name(text.format("polkaPiece.half.this", String(page)))
                .padding(.top, PolkaSpace.lg)
                .frame(maxHeight: .infinity, alignment: .top)
        }
    }

    private func name(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.textMuted)
            .lineLimit(1)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaPdfMeasure.aheadName)
            .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
            .fixedSize()
            .padding(.trailing, PolkaSpace.lg)
    }
}

/// A line across its room, in the middle of its height.
private struct PdfAheadLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}
