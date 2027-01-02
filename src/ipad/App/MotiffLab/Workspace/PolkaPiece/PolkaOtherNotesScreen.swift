import SwiftUI

/// Notes that are not the piece's main ones, over its notes' screen (canvas B-23; brief 4.2.1, 4.13.4, 4.13.5; PolkaOtherNotes): the same
/// frame, map and shelf, and under the top bar one line that says what these notes are and that marks go in the main ones, with
/// «Сделать основными». They sound, turn, repeat and fall as the main ones do; what is kept with the main notes cannot be pressed here:
/// «Закладки», the pencil, the place's panel, «Спросить» and those of the tools (`OpenPiece.shownOnly`).
struct PolkaOtherNotesScreen: View {
    let others: PolkaOtherNotes
    let shown: PolkaOtherNotes.Shown
    let materials: PolkaPieceMaterials
    let details: PolkaPieceDetails?
    /// «Настройки» of «Ещё».
    let settings: (() -> Void)?
    let back: () -> Void
    @ObservedObject private var pageViews = PageViewModel.shared
    @State private var open = PolkaOpenPanel()
    /// Which cards of «Инструменты» are open here.
    @State private var cards = PolkaToolCards()
    @State private var landscape = true
    /// A panel stands beside the notes.
    @State private var beside = false
    /// «Падающие ноты» were open before the last change (PolkaFootOrPanel).
    @State private var footStood = false
    /// How high the line over these notes is.
    @State private var lineHeight: CGFloat = 0
    @Environment(\.colorScheme) private var colorScheme

    private var session: PolkaPieceSession { shown.session }

    var body: some View {
        PolkaPanelsReader(panels: session.tools.panels) { away in
            PolkaFallingReader(window: session.tools.window) { screen(away: away, falling: $0) }
        }
        .task {
            cards.follow(session.tools, reading: session.score.reading.model)
            await session.appearedShown()
        }
        .onDisappear { session.disappeared { _ in } }
        .onChange(of: details?.told) { _, told in if let told { session.show(told) } }
        .onChange(of: colorScheme, initial: true) { _, scheme in session.tools.window.falling.dark = scheme == .dark }
        .onChange(of: pageViews.settings) { _, _ in fitPages() }
    }

    private func screen(away: Bool, falling: PolkaFallingWindow.View?) -> some View {
        let foot = PolkaFootOrPanel.seesFoot(falling != nil, panel: open.kept != nil, stood: footStood)
        return PolkaPieceFrame(panelOpen: open.kept != nil && !foot, panelBehind: open.behind, leave: { open.leave() }, hasStrip: true, away: away,
                        notes: PolkaCarriedScore(score: session.score),
                        bringBack: session.tools.panels.bringBack,
                        foot: foot ? PolkaFrameFoot.falling(falling, session) : nil,
                        turned: { now in
                            landscape = now
                            fitPages()
                        }) { _ in
            topBar
        } content: { layout, panelBeside in
            VStack(spacing: 0) {
                PolkaOtherNotesLine(notes: shown.notes, check: session.score.checkModel, text: session.text,
                                    make: others.mayBecomeMain ? { await others.becomeMain(by: $0) } : nil)
                    .polkaAway(away)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { lineHeight = $0 }
                PolkaPieceNotes(session: session, spoken: true)
                    .overlay { PolkaPieceOverNotes(session: session).polkaOnPage() }
                    .overlay { PolkaScrollStrip(watch: session.sheet.scrolling) }
            }
            .onChange(of: layout.side == nil, initial: true) { _, window in open.isWindow = window }
            .modifier(PolkaFallRoom(height: session.tools.window.height, room: layout.room, above: lineHeight))
            .onChange(of: panelBeside, initial: true) { _, now in
                beside = now
                fitPages()
            }
        } panel: { layout in
            if let panel = open.kept {
                PolkaPiecePanels(session: session, selection: session.score.selectionModel, open: panel, layout: layout, panel: $open.shown,
                                 marked: .constant(nil), ask: { _ in }, pencil: { _ in }, compare: { _ in }, assistant: nil, materials: materials, details: details,
                                 cards: cards, overPdf: false, fall: session.openFalling)
                    .polkaStepsBack(from: panel, session.text) { open.shown = $0 }
            }
        } strip: {
            PolkaPieceFoot(session: session, links: nil, popover: false, labelling: false)
        } shelf: {
            PolkaPieceShelf(session: session, placePanel: .constant(false), labelling: .constant(false), panel: $open, name: { _ in })
        } over: {
            if away { PolkaAwayFoot(text: session.text, pencil: session.score.stylus.panel, counting: session.tools.counting) { PolkaPieceTells(session: session, openNotes: {}) } }
        }
        .environment(\.polkaOpensMaterials) { open.shown = .materials }
        .modifier(PolkaPanelsFollow(session: session, away: away, place: .constant(false), answer: false, open: [open.shown != nil]))
        .onChange(of: falling) { _, _ in fitPages() }
        .modifier(PolkaFootOrPanel(foot: falling != nil, panel: open.kept != nil, stood: $footStood, closeFoot: session.tools.window.leave) { open.shown = nil })
        .modifier(PolkaToolsCardsFollow(line: session.offers.line, cards: cards, open: open))
    }

    private var topBar: some View {
        let text = session.text
        return PolkaPieceTopBar(title: details?.title ?? session.piece.title, composer: details?.composer, pair: PolkaSourcePair(materials: materials),
                                way: .library(PolkaAction(title: text["polkaPiece.library"], perform: back))) {
            PolkaBookmarksButton(text: text, open: false, press: {}).polkaUnavailable(telling: session.onlyInMain)
            PolkaEyeButton(text: text, eye: session.sheet.eye)
            PolkaPencilButton(text: text, on: false, press: {}).polkaUnavailable(telling: session.onlyInMain)
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaPieceMore(session: session, landscape: landscape, details: details?.open, openSettings: settings, close: close)
            }
        }
    }

    private func fitPages() {
        session.showPageView(landscape: landscape, beside: beside)
    }
}

/// The line under the top bar (canvas B-23): what notes these are, how many places of them wait to be checked, what they are for, and
/// «Сделать основными», which a piece that is only to be read has not.
struct PolkaOtherNotesLine: View {
    let notes: SourceLayers.Notes
    @ObservedObject var check: CheckModel
    let text: UIText
    let make: ((PolkaMainNotes) async -> Void)?
    @Environment(\.polkaMainNotes) private var mainNotes
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width = CGFloat.infinity

    var body: some View {
        // Beside its button in a narrow window the words would stand in a column of a word or two.
        let stacked = width < PolkaBarMeasure.composerLeast || typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: PolkaSpace.sm)) : AnyLayout(HStackLayout(spacing: PolkaBarMeasure.statusGap))
        layout {
            HStack(spacing: PolkaBarMeasure.statusGap) {
                PolkaIcon(.info, size: PolkaMeasure.iconMedium)
                Text(Self.words(notes.op, doubtful: check.check.doubtful.count, text)).polkaText(PolkaType.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ml-others-line")
            if let mainNotes, let make { PolkaMakeMainButton(mainNotes: mainNotes, title: text["polkaPiece.others.make"], make: make) }
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(.leading, stacked ? PolkaSpace.lg : PolkaBarMeasure.statusLead)
        .padding(.trailing, stacked ? PolkaSpace.lg : PolkaBarMeasure.statusTrail)
        .padding(.vertical, PolkaSpace.sm)
        .frame(minHeight: PolkaBarMeasure.status)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule(colour: PolkaColor.line) }
        .polkaCatches()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    /// «Вы смотрите ноты по записи: они приблизительны, 6 ждут проверки. …», by how the notes came.
    nonisolated static func words(_ op: String, doubtful: Int, _ text: UIText) -> String {
        let kind = ["audioRecognition": "recording", "pdfRecognition": "pdf", "import": "file"][op]
        let what = switch kind {
        case "file"?: text["polkaPiece.others.file"]
        case let kind? where doubtful > 0: text.count("polkaPiece.others.\(kind).doubtful", doubtful)
        case let kind?: text["polkaPiece.others.\(kind)"]
        case nil: text["polkaPiece.others.other"]
        }
        return what + " " + text["polkaPiece.others.can"]
    }
}

/// «Сделать основными», which waits while the piece opens again.
private struct PolkaMakeMainButton: View {
    @ObservedObject var mainNotes: PolkaMainNotes
    let title: String
    let make: (PolkaMainNotes) async -> Void

    var body: some View {
        Button(title) { Task { await make(mainNotes) } }
            .buttonStyle(PolkaButtonStyle(kind: .normal, place: .panel, sides: PolkaBarMeasure.statusGap))
            .fixedSize()
            .disabled(mainNotes.making)
            .accessibilityIdentifier("ml-others-make")
    }
}
