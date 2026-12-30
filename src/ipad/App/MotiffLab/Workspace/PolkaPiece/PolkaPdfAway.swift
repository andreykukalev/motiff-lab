import SwiftUI

/// The piece screen of a piece that is only a PDF while the PDF is not on this iPad (canvas PD-03): where the file is, that
/// nothing of the piece is lost, and «Найти файл», which takes the same file alone (`AwayPrompt.find`). The line and the
/// shelf say how many pages it has, with none to turn; the metronome works. With no page there is nothing to touch, so
/// the panels stay.
struct PolkaPdfAwayScreen: View {
    let away: AwayPrompt
    let details: PolkaPieceDetails?
    /// Opens «Настройки» over the piece.
    let settings: () -> Void
    /// The file picked taken for the piece's PDF, whose screen opens then; or why it is not.
    let find: (URL) async -> AwayReason?
    let back: () -> Void
    @StateObject private var materials: PolkaPieceMaterials
    @StateObject private var told = PolkaTold()
    @State private var picking = false
    @State private var finding = false
    /// The metronome's panel is open.
    @State private var metronome = false

    init(away: AwayPrompt, details: PolkaPieceDetails?, settings: @escaping () -> Void, find: @escaping (URL) async -> AwayReason?,
         back: @escaping () -> Void) {
        _materials = StateObject(wrappedValue: PolkaPieceMaterials(absent: away.summary, title: away.title))
        self.away = away
        self.details = details
        self.settings = settings
        self.find = find
        self.back = back
    }

    private var text: UIText { .current }
    private var pages: Int { away.pdf?.pages ?? 0 }

    var body: some View {
        PolkaPieceFrame(panelOpen: metronome, leave: { metronome = false }, hasStrip: true) { _ in
            header
        } content: { _, _ in
            ViewThatFits(in: .vertical) {
                words
                ScrollView { words }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay {
                PolkaPieceOverFoot {
                    if let notice = told.notice {
                        PolkaPieceTold(notice: notice, text: text, bringBack: {}, read: { told.setRead($0, of: $1) })
                    }
                }
            }
        } panel: { layout in
            PolkaPdfMetronomePanel(layout: layout, text: text, close: { metronome = false })
        } strip: {
            line
        } shelf: {
            shelf
        } over: {
            EmptyView()
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.pdf]) { picked in
            if case .success(let file) = picked { take(file) }
        }
        .onAppear {
            PolkaSpeed.endOpening()
            Metronome.shared.load(piece: away.summary.id)
        }
        .onDisappear { Metronome.shared.stop() }
        .onChange(of: details?.told) { _, told in if let told { self.told.show(told) } }
    }

    private var header: some View {
        PolkaPieceTopBar(title: details?.title ?? away.title, composer: details?.composer, pair: PolkaSourcePair(materials: materials),
                         way: .library(PolkaAction(title: text["polkaPiece.library"], perform: back))) {
            // The places of «Закладки», the eye and the pencil stay empty (canvas PD-03).
            PolkaBookmarksPlace(text: text)
            PolkaBarPlace()
            PolkaBarPlace()
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                let foot = PolkaMoreFoot(text: text, openSettings: settings, close: close)
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    PolkaPieceMorePiece(text: text, materials: materials, takes: nil, details: details?.open, sources: .constant(false), close: close)
                    foot.account
                    foot.settings
                }
                .frame(width: PolkaMeasure.morePieceWidth)
            }
        }
    }

    private var words: some View {
        VStack(spacing: PolkaSpace.lg) {
            PolkaIcon(.pdf, size: PolkaPdfMeasure.awayIcon).foregroundStyle(PolkaColor.textMuted)
            Text(text["polkaPdf.away.title"]).polkaText(PolkaType.groupLetter).accessibilityAddTraits(.isHeader)
            Text(away.reason.whereItIs(away.pdf, text)).polkaText(PolkaType.body)
            Text(text["polkaPdf.away.kept"]).polkaText(PolkaType.body)
            Button { picking = true } label: {
                Label { Text(text["polkaPdf.away.find"]) } icon: { PolkaIcon(.folder, size: PolkaMeasure.iconMedium) }
            }
            .buttonStyle(.polka(.main))
            .disabled(finding)
        }
        .foregroundStyle(PolkaColor.ink)
        .multilineTextAlignment(.center)
        .frame(maxWidth: PolkaPdfMeasure.awayWidth)
        .padding(PolkaSpace.xl)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-pdf-away")
    }

    /// The map of the pages there would be, none of them in view.
    private var line: some View {
        GeometryReader { proxy in
            if pages > 0 {
                PolkaMapPicture(track: PolkaMapTrack(length: Double(pages), across: proxy.size.width, leading: PolkaMapMeasure.pdfInset, trailing: PolkaMapMeasure.pdfInset),
                                grown: false, what: PolkaPdfMap.what(count: pages, pale: true))
            }
        }
        .frame(height: PolkaSize.stripRest)
        .background(PolkaColor.paper)
        .accessibilityHidden(true)
    }

    private var shelf: some View {
        PolkaShelfRows(alone: true) {
        } metronome: {
            PolkaShelfMetronome(text: text, settingsOpen: metronome, settings: pressMetronome)
        } middle: {
            PolkaShelfMiddle(pages: true) {
                PolkaShelfArrow(way: .back, title: text["polkaPdf.back"], why: text["polkaPdf.nowhere"], printed: true) {}
            } place: {
                VStack(spacing: PolkaSpace.xs) {
                    if pages > 0 { Text(text.format("polkaPdf.away.pages", String(pages))).polkaText(PolkaType.speedValue).foregroundStyle(PolkaColor.ink) }
                    Text(text["polkaPdf.away.none"]).polkaText(PolkaType.small).foregroundStyle(PolkaColor.textMuted)
                }
                .modifier(PolkaPdfPagesRoom())
                .accessibilityElement(children: .combine)
            } forward: {
                PolkaShelfArrow(way: .forward, title: text["polkaPdf.forward"], why: text["polkaPdf.nowhere"], printed: true) {}
            }
        } back: {
        } speed: {
            PolkaPdfTempo(text: text, open: pressMetronome)
        } edge: {
        }
    }

    private func pressMetronome() {
        if !metronome { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
        metronome.toggle()
    }

    /// The file picked is the piece's PDF, or the notice says why it is not taken.
    private func take(_ file: URL) {
        guard !finding else { return }
        finding = true
        Task {
            let refused = await find(file)
            finding = false
            guard let refused else { return }
            switch refused {
            case .changed:
                told.show(PolkaSessionNotice(text: text["polkaPdf.away.other"], detail: text.format("polkaPdf.away.other.more", away.pdf?.fileName ?? away.title)))
            case .offline:
                told.show(PolkaSessionNotice(text: text["folderImport.offlineTitle"]))
            default:
                told.show(PolkaSessionNotice(text: text["polkaPdf.away.unread"], detail: text["polkaLibrary.told.again"]))
            }
        }
    }
}

private extension AwayReason {
    /// Where the piece's PDF is, or what became of it.
    func whereItIs(_ pdf: OriginalEntry?, _ text: UIText) -> String {
        switch self {
        case .missing: return text["polkaPdf.away.missing"]
        case .folderLost(let place): return text.format("polkaPdf.away.folder", place)
        case .changed: return text["polkaPdf.away.changed"]
        case .elsewhere, .offline, .unreadable:
            let held = pdf?.held ?? []
            let device = held.contains("ipad") ? "ipad" : held.contains("web") ? "web" : "other"
            return text["polkaPdf.away.added." + device] + " " + text["polkaPdf.away.files"]
        }
    }
}
