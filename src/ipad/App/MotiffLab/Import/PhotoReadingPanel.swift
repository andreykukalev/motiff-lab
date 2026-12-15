import PDFKit
import PhotosUI
import SwiftUI

/// Check's part about a scan's pages (v0.4, with «Фото страниц» on): each page in doubt as the server's page reports kept
/// with the notes tell it (`check` "pages"), and its bars to look at, which `show` selects on the score. Pages are numbered
/// as they are in the notes.
struct PhotoPagesCheck: View {
    /// The scan's pages as Check counts them (`CheckModel.check`), from the drawer that observes it.
    let pages: [CheckPageEntry]
    let text: UIText
    let show: (ClosedRange<Int>) -> Void

    var body: some View {
        let unsure = pages.filter { PageSummaryLine.of($0, text).unsure }
        if !unsure.isEmpty {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                Text(text["check.pagesHeading"]).overline()
                Text(text["check.pagesHint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                ForEach(unsure) { page in
                    HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                        Tag(text: text.format("photos.page", String(page.page)), kind: .warn)
                        Text(PageSummaryLine.of(page, text).text).dsType(.caption).foregroundStyle(Color.ds("ink")).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if let bars = page.barRange {
                            Button(text["scanCheck.show"]) { show(bars) }
                                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                        }
                    }
                }
            }
        }
    }
}

/// Read the notes, page by page: the send panel (what leaves the iPad, and to where), each page's progress with Send again,
/// the warnings before sending, the summary after (bars in doubt, a page to photograph again), and Open the notes.
struct PhotoReadingPanel: View {
    @ObservedObject var reader: PhotoReader
    /// The PDF piece's pages, loaded again once a page is photographed again.
    @ObservedObject var pdf: PdfController
    let address: URL?
    let text: UIText
    /// The send panel, with what to do on Send.
    let send: (@escaping () async -> String?) -> ReadNotesPanel
    /// Puts the joined notes into the piece, with the page reports the join took, and opens them: answers why not, or nil.
    let open: (Data, String, Int, [String]?) async -> String?
    @EnvironmentObject private var account: Account
    @State private var retaking: Int?
    @State private var cameraOpen = false
    @State private var photosOpen = false
    @State private var picked: [PhotosPickerItem] = []
    @State private var opening = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
                send { await readAll() }
                if reader.measuring {
                    Text(text["photos.measuring"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                }
                if reader.readings.done == 0 {
                    ForEach(reader.warnings, id: \.page) { warning in
                        Text(warning.text(text)).dsType(.caption).foregroundStyle(Color.ds("warning"))
                    }
                }
                pages
                if let problem = reader.problem {
                    Text(problem).dsType(.caption).foregroundStyle(Color.ds("danger")).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, CGFloat.ds("s-6"))
        }
        .background(Color.ds("surface"))
        .task { if let document = pdf.document { await reader.prepare(document) } }
        .fullScreenCover(isPresented: $cameraOpen) {
            DocumentCamera { images in
                cameraOpen = false
                if let photo = images.first.flatMap(PhotoImages.jpeg) { Task { await retake(photo) } }
            }
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $photosOpen, selection: $picked, maxSelectionCount: 1, matching: .images)
        .onChange(of: picked) { _, items in
            guard let item = items.first else { return }
            picked = []
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data), let photo = PhotoImages.jpeg(image) {
                    await retake(photo)
                }
            }
        }
    }

    @ViewBuilder private var pages: some View {
        let readings = reader.readings
        if readings.pages.contains(where: { $0 != .waiting }) {
            Text(readings.progress(text)).overline().padding(.horizontal, CGFloat.ds("s-4")).accessibilityAddTraits(.updatesFrequently)
            ForEach(readings.summary(text)) { line in row(line, readings.pages[line.page - 1]) }
                .padding(.horizontal, CGFloat.ds("s-4"))
            if readings.joined != nil && !readings.isBusy {
                Button {
                    Task { await openNotes() }
                } label: {
                    Text(opening ? text["photos.opening"] : text["photos.openNotes"])
                }
                .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                .disabled(opening)
                .padding(.horizontal, CGFloat.ds("s-4"))
                Text(readings.joinedReports == nil ? text["photos.reportNone"] : text["photos.reportKept"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, CGFloat.ds("s-4"))
            }
        }
    }

    private func row(_ line: PageSummaryLine, _ reading: PageReading) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            HStack(spacing: CGFloat.ds("s-2")) {
                if reading == .sending { ProgressView().controlSize(.small) }
                Text(reading == .sending ? text.format("photos.pageSending", String(line.page)) : line.text)
                    .dsType(.caption)
                    .foregroundStyle(line.unsure ? Color.ds("warning") : Color.ds("ink"))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if reading != .sending && reading != .waiting {
                HStack(spacing: CGFloat.ds("s-2")) {
                    if line.retake {
                        Menu {
                            if DocumentCamera.isAvailable { Button(text["photos.camera"]) { retakeWith(line.page, camera: true) } }
                            Button(text["photos.fromPhotos"]) { retakeWith(line.page, camera: false) }
                        } label: {
                            Text(text["photos.retakePage"])
                        }
                        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    }
                    Button(text["photos.sendAgain"]) { Task { await readAgain(line.page) } }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                        .disabled(reader.readings.isBusy || address == nil)
                }
            }
        }
        .padding(CGFloat.ds("s-3"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
    }

    private func readAll() async -> String? {
        guard let address, let document = pdf.document else { return text["pdf.readNone"] }
        return await reader.readAll(document, address: address, account: account, text: text)
    }

    private func readAgain(_ page: Int) async {
        guard let address, let document = pdf.document else { return }
        await reader.read(page, document, address: address, account: account, text: text)
    }

    private func retakeWith(_ page: Int, camera: Bool) {
        retaking = page
        if camera { cameraOpen = true } else { photosOpen = true }
    }

    /// The page photographed again: into the PDF, which loads again, and read again at once.
    private func retake(_ photo: Data) async {
        guard let page = retaking else { return }
        retaking = nil
        guard let document = pdf.document, await reader.retake(page, document, photo: photo, piece: pdf.piece) else { return }
        await pdf.load(piece: pdf.piece, text: text, page: page)
        await readAgain(page)
    }

    private func openNotes() async {
        let readings = reader.readings
        guard let score = readings.joined else { return }
        opening = true
        defer { opening = false }
        if let problem = await open(Data(score.utf8), reader.engine, max(1, readings.joinedFrom.count), readings.joinedReports) {
            reader.problem = problem
        }
    }
}
