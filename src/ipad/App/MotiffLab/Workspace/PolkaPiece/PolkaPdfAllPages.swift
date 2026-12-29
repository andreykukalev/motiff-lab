import SwiftUI

/// Whether all the pages of a PDF are shown at once, and their pictures: opened and closed by the shelf's middle.
@MainActor
final class PolkaPdfContents: ObservableObject {
    @Published private(set) var open = false
    /// Kept while the PDF is open, so the list opens again with its pages drawn.
    private(set) var pictures: PdfPictures?

    /// Opens the list of the `pdf`'s pages or closes it; nothing before they are read.
    func toggle(_ pdf: PdfController) {
        guard !open else { return close() }
        guard let document = pdf.document else { return }
        if pictures == nil { pictures = PdfPictures(document) }
        open = true
    }

    func close() {
        if open { open = false }
    }
}

/// How the pages stand in the list, `width` wide: to five in one row, as large as the canvas has them or as fits (PD-04);
/// more by eight, or by as many as fit, the smaller ones (PD-05).
struct PolkaPdfGrid: Equatable {
    let columns: Int
    let page: CGFloat
    let gap: CGFloat
    /// One row alone, which stands lower.
    let single: Bool

    init(count: Int, width: CGFloat) {
        let room = width - 2 * PolkaSpace.xxl, least = PolkaPdfMeasure.pagesSmall
        let one = (room - CGFloat(count - 1) * PolkaPdfMeasure.pagesRowGap) / CGFloat(max(count, 1))
        single = count <= PolkaPdfMeasure.pagesRow && one >= least
        if single {
            (columns, page, gap) = (max(count, 1), min(one, PolkaPdfMeasure.pagesLarge), PolkaPdfMeasure.pagesRowGap)
        } else {
            gap = PolkaPdfMeasure.pagesGap
            columns = min(max(Int((room + gap) / (least + gap)), 1), PolkaPdfMeasure.pagesAcross)
            page = least
        }
    }
}

/// All the pages of a PDF at once (kit rules, «PDF: все состояния»; canvas PD-04, PD-05) in place of the pages in view,
/// scrolled to them; they are outlined. A touch of a page opens it; the cross, the shelf's middle and the empty field close
/// the list. The shelf and the line of pages stay and turn the pages as ever.
struct PolkaPdfAllPages: View {
    let session: PolkaPdfSession
    @ObservedObject var pdf: PdfController
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        VStack(spacing: 0) {
            header
            GeometryReader { proxy in
                let grid = PolkaPdfGrid(count: pdf.pageCount, width: proxy.size.width)
                ScrollViewReader { reader in
                    ScrollView {
                        pages(grid)
                            .padding(.top, grid.single ? PolkaPdfMeasure.pagesRowTop : PolkaSpace.xxl)
                            .padding(.bottom, PolkaSpace.xxl)
                            .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
                            .contentShape(Rectangle())
                            .onTapGesture(perform: session.contents.close)
                            .polkaListTouch { _ in session.contents.close() }
                    }
                    .onAppear { reader.scrollTo(pdf.page, anchor: .center) }
                    .onChange(of: pdf.page) { _, page in
                        withAnimation(still ? nil : .easeInOut(duration: PolkaMotion.panels)) { reader.scrollTo(page, anchor: .center) }
                    }
                    // Other rows, as the iPad is turned or a panel opens: the open pages are elsewhere.
                    .onChange(of: grid.columns) { reader.scrollTo(pdf.page, anchor: .center) }
                }
            }
        }
        .background(PolkaColor.paper)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, session.contents.close)
        .accessibilityIdentifier("ml-all-pages")
    }

    private var header: some View {
        HStack(spacing: PolkaSpace.md) {
            Text(session.text["polkaPdf.all"]).polkaText(PolkaType.titlePage).foregroundStyle(PolkaColor.ink)
                .accessibilityAddTraits(.isHeader)
            Text(String(pdf.pageCount)).polkaText(PolkaType.label).monospacedDigit().foregroundStyle(PolkaColor.textMuted)
            Spacer(minLength: 0)
            PolkaCloseButton(title: session.text["polkaPiece.closePanel"], close: session.contents.close)
                .keyboardShortcut(.cancelAction)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.leading, PolkaPdfMeasure.pagesHeaderInset)
        .padding(.trailing, PolkaSpace.md)
        .frame(minHeight: PolkaPdfMeasure.pagesHeader)
        .polkaCatches()
    }

    private func pages(_ grid: PolkaPdfGrid) -> some View {
        let columns = Array(repeating: GridItem(.fixed(grid.page), spacing: grid.gap, alignment: .top), count: grid.columns)
        return LazyVGrid(columns: columns, spacing: PolkaSpace.xxl) {
            ForEach(1...max(pdf.pageCount, 1), id: \.self) { page in
                PolkaPdfPagePicture(page: page, open: pdf.inView.contains(page), size: size(page, across: grid.page),
                                    pictures: session.contents.pictures, spoken: session.text.format("polkaPdf.page", String(page))) {
                    session.go(to: page)
                    session.contents.close()
                }
            }
        }
    }

    /// A page's picture at its own proportions.
    private func size(_ page: Int, across: CGFloat) -> CGSize {
        guard let own = pdf.document?.page(at: page - 1) else { return CGSize(width: across, height: across) }
        let shown = PdfTurn.shown(own.bounds(for: .cropBox).size, rotation: own.rotation)
        return CGSize(width: across, height: shown.width > 0 ? (across * shown.height / shown.width).rounded() : across)
    }
}

/// One page of the list: its picture, outlined while it is `open`, and its number under it.
private struct PolkaPdfPagePicture: View {
    let page: Int
    let open: Bool
    let size: CGSize
    let pictures: PdfPictures?
    let spoken: String
    let choose: () -> Void
    @State private var picture: UIImage?
    @Environment(\.displayScale) private var scale

    var body: some View {
        Button(action: choose) {
            VStack(spacing: PolkaSpace.md) {
                sheet
                Text(String(page)).monospacedDigit().lineLimit(1)
                    .polkaText((open ? PolkaType.tempo : PolkaType.cardComposer).sized(PolkaPdfMeasure.pagesNumber))
                    .foregroundStyle(PolkaColor.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .polkaListTouch { _ in choose() }
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(open ? .isSelected : [])
        .task(id: size) { picture = await pictures?.picture(page, size: size, scale: scale) }
    }

    private var sheet: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaSpace.xs)
        let outline = PolkaSpace.xxs + PolkaPdfMeasure.pagesOpen
        return ZStack {
            PolkaColor.surface2
            if let picture { Image(uiImage: picture).resizable() }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(shape)
        .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaSize.lineWidth) }
        .overlay {
            if open {
                RoundedRectangle(cornerRadius: PolkaSpace.xs + outline)
                    .strokeBorder(PolkaColor.ink, lineWidth: PolkaPdfMeasure.pagesOpen)
                    .padding(-outline)
            }
        }
    }
}
