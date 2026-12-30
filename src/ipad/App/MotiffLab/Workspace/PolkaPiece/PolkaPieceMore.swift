import SwiftUI

/// «Ещё» at the top bar's end (canvas B-102; kit rules, «Семь правок», 23.12), in its groups. «Эта пьеса»: «Запись
/// пьесы», first and only with a recording beside the notes, opens it; «Материалы», then too, shows the piece's sources
/// here in place of the groups (PolkaMaterialsList, the part of B-75 that is built); «Фразы» and «Вся пьеса»; «Записи себя» (the takes' panel,
/// O-03) and «Сведения о пьесе». «Как читать»: the pages turned one at a time or the piece as one scroll, under that
/// choice «Размер» (Andrei, 2026-12-17: a page whole or across the width, in landscape two side by side too, kept for
/// each shape of the screen; the canvas does not draw the row) and «Полстраницы вперёд» (brief 4.2.4: off until turned
/// on here; shown only where a half page comes, answer 7 of 1.20), «Тактов в строке» and how even the bars are (PolkaLinesChoice), «Спрятать
/// панели» (brief 4.2.16, without its touch of the paper), «Игра с листа», once the musician has worked somewhere in the
/// piece «Где вы работали» (brief 4.3.16: the trace of the work shows in the notes only on request; PolkaWorkTrace), «Убрать след работы» while it shows, the switch of the one observation at
/// a first opening (PolkaObservationSwitch; brief 4.7.11), and «Что делает касание»
/// (brief 4.2.15); the canvas draws neither, so they stand last. A row whose screen is a later stage's is not shown: the
/// contents, the drafts, what shows in the notes, another key. The account and «Настройки» stand
/// under both groups (PolkaMoreFoot, AC-01), and open over the piece. Every choice is its owner's: PageViewModel, the piece's lines; this only shows and asks them. As B-102 draws it: the two
/// groups side by side, in a narrow window one under the other; a hair rule over every row, the names in one column and
/// the choices in the other, and at a row that opens something its sign in a round tile and an arrow (answer 5 of 18.12):
/// «Игра с листа» B-102's own sign (the kit has none).
struct PolkaPieceMore: View {
    let session: PolkaPieceSession
    /// The screen's shape, which «Размер» is chosen for.
    let landscape: Bool
    /// The piece's notes and recordings: with a recording beside the notes, they are chosen here (the notes' top bar
    /// names no source, Andrei's answer 7 of 21.12).
    @ObservedObject var materials: PolkaPieceMaterials
    /// Opens «Сведения о пьесе»; nil for a piece the library has no line for.
    let details: (() -> Void)?
    /// Opens «Настройки» over the piece; nil where they cannot be shown.
    let openSettings: (() -> Void)?
    /// Opens «Фразы» and «Вся пьеса».
    let phrases: () -> Void
    let whole: () -> Void
    /// Opens «Записи себя», the takes' panel.
    let takes: () -> Void
    /// Opens «Что делает касание».
    let touches: () -> Void
    let close: () -> Void
    @ObservedObject private var pageViews = PageViewModel.shared
    @ObservedObject private var observations = PolkaObservationSwitch.shared
    @ObservedObject private var trace: PolkaWorkTrace
    /// «Материалы» was touched: the piece's sources show in place of the groups.
    @State private var sources = false

    init(session: PolkaPieceSession, landscape: Bool, materials: PolkaPieceMaterials, details: (() -> Void)? = nil,
         openSettings: (() -> Void)?, phrases: @escaping () -> Void, whole: @escaping () -> Void, takes: @escaping () -> Void, touches: @escaping () -> Void, close: @escaping () -> Void) {
        self.session = session
        self.landscape = landscape
        self.materials = materials
        self.details = details
        self.openSettings = openSettings
        self.phrases = phrases
        self.whole = whole
        self.takes = takes
        self.touches = touches
        self.close = close
        trace = session.tools.trace
    }

    private var text: UIText { session.text }

    var body: some View {
        Group {
            if sources {
                PolkaMaterialsList(materials: materials, close: close).frame(width: PolkaSize.panelWidth)
            } else {
                PolkaMoreGroups(foot: openSettings.map { PolkaMoreFoot(text: text, openSettings: $0, close: close) }) {
                    PolkaPieceMorePiece(text: text, materials: materials, phrases: phrases, whole: whole, takes: takes, details: details, sources: $sources, close: close)
                } reading: {
                    reading
                }
            }
        }
        // What was worked at since the piece opened (a take, a try), and the lines of its notes, are read as «Ещё» opens.
        .task { if let piece = session.score.piece { await session.score.lines.read(piece) } }
        .task { await trace.read() }
    }

    /// «Как читать» (B-102): how the notes lie on the screen, and the two ways of seeing them.
    @ViewBuilder private var reading: some View {
        PolkaMoreHeading(words: text["polkaPiece.more.reading"])
        Grid(alignment: .leading, horizontalSpacing: PolkaSpace.md, verticalSpacing: PolkaSpace.sm) {
            PolkaRule()
            PolkaMoreChoice(name: text["polkaPiece.more.turning"]) {
                PolkaSegments(name: text["polkaPiece.more.turning"], options: [
                    PolkaOption(value: PageViewSettings.Turning.pages, title: text["polkaPiece.more.pages"]),
                    PolkaOption(value: PageViewSettings.Turning.scroll, title: text["polkaPiece.more.scroll"]),
                ], selection: Binding(get: { pageViews.settings.turning }, set: { pageViews.choose($0) }))
            }
            if sizeApplies {
                PolkaMoreChoice(name: text["polkaPiece.more.pageSize"]) {
                    PolkaSegments(name: text["polkaPiece.more.pageSize.name"], options: PageViewSettings.sizes(landscape: landscape).map {
                        PolkaOption(value: $0, title: text["polkaPiece.more.pageSize." + $0.rawValue])
                    }, selection: Binding(get: { pageViews.settings.size(landscape: landscape) },
                                          set: { pageViews.choose($0, landscape: landscape) }))
                }
            }
            if aheadApplies {
                PolkaToggle(title: text["polkaPiece.more.ahead"],
                            isOn: Binding(get: { pageViews.settings.ahead }, set: { pageViews.choose(ahead: $0) }))
                    .padding(.horizontal, PolkaSpace.sm)
            }
        }
        PolkaLinesChoice(session: session, lines: session.score.lines)
        item(text["polkaPiece.panels.hide"], sign: .canvas(.hidePanels)) { session.tools.panels.hide() }
        item(text["polkaPiece.sightReading"], sign: .canvas(.sightReading)) {
            session.startSightReading()
        }
        if !trace.places.isEmpty {
            item(text[trace.shown ? "polkaPiece.trace.hide.row" : "polkaPiece.trace.show"], sign: .icon(.place)) { trace.show(!trace.shown) }
        }
        PolkaRule()
        PolkaToggle(title: text["polkaPiece.more.observation"], isOn: $observations.on).padding(.horizontal, PolkaSpace.sm)
        item(text["polkaPiece.more.touches"], sign: .icon(.finger), action: touches)
    }

    /// Whether the size chosen changes what shows: only while the pages turn (the scroll lays every page at one size,
    /// score.css). Else the row is not shown (kit rules, «Недоступное»).
    private var sizeApplies: Bool { pageViews.settings.turning == .pages }

    /// Whether «Полстраницы вперёд» changes what shows (answer 7 of 1.20): only where a half page can come in the view the
    /// page is told (`Shown.aheadComes`); else the switch is not shown, as «Размер» is not.
    private var aheadApplies: Bool {
        pageViews.settings.shown(landscape: landscape).aheadComes
    }

    private func item(_ title: String, sign: PolkaMoreItem.Sign, action: @escaping () -> Void) -> some View {
        PolkaMoreRow(title: title, sign: sign, close: close, action: action)
    }
}

/// «Эта пьеса» of «Ещё» (B-102, PD-06): what the piece has besides its notes.
struct PolkaPieceMorePiece: View {
    let text: UIText
    /// The piece's notes, recordings and PDF, and its takes; nil for a piece that is only a PDF.
    let materials: PolkaPieceMaterials?
    /// «Получить ноты» from the piece's PDF; nil where there is nothing to get.
    var getNotes: (() -> Void)?
    /// «Фразы» and «Вся пьеса» of the notes; nil over a PDF.
    var phrases: (() -> Void)?
    var whole: (() -> Void)?
    let takes: (() -> Void)?
    let details: (() -> Void)?
    /// «Материалы» was touched.
    @Binding var sources: Bool
    let close: () -> Void

    var body: some View {
        PolkaMoreHeading(words: text["polkaPiece.more.piece"])
        if let getNotes {
            PolkaMoreRow(title: text["polkaPdf.notes.get"], sign: .icon(.note), close: close, action: getNotes).accessibilityIdentifier("ml-more-get-notes")
        }
        if let materials, let recording = materials.recordings.first {
            PolkaMoreRow(title: text["polkaPiece.more.recording"], sign: .icon(.wave), close: close) { materials.show(recording: recording.id) }
                .accessibilityIdentifier("ml-materials-recording")
            PolkaMoreRow(title: text["polkaPiece.more.materials"], sign: .icon(.layers), close: {}) { sources = true }
                .accessibilityIdentifier("ml-more-materials")
        }
        if let phrases {
            PolkaMoreRow(title: text["polkaPiece.phrases"], sign: .icon(.phrases), close: close, action: phrases).accessibilityIdentifier("ml-more-phrases")
        }
        if let whole {
            PolkaMoreRow(title: text["polkaPiece.whole"], sign: .icon(.whole), close: close, action: whole).accessibilityIdentifier("ml-more-whole")
        }
        if let takes { PolkaMoreRow(title: text["polkaPiece.more.takes"], sign: .icon(.mic), close: close, action: takes) }
        if let details { PolkaMoreRow(title: text["polkaLibrary.details"], sign: .icon(.info), close: close, action: details) }
    }
}
