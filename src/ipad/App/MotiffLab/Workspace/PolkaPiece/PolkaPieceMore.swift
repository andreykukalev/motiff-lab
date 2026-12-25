import SwiftUI

/// «Ещё» at the top bar's end (canvas B-102; kit rules, «Семь правок», 23.12), in its groups. «Эта пьеса»: «Запись
/// пьесы», first and only with a recording beside the notes, opens it; «Материалы», then too, shows the piece's sources
/// here in place of the groups (PolkaMaterialsList, the part of B-75 that is built); «Записи себя» (the takes' panel,
/// O-03) and «Сведения о пьесе». «Как читать»: the pages turned one at a time or the piece as one scroll, under that
/// choice «Размер» (Andrei, 2026-12-17: a page whole or across the width, in landscape two side by side too, kept for
/// each shape of the screen; the canvas does not draw the row) and «Полстраницы вперёд» (brief 4.2.4: off until turned
/// on here; shown only where a half page comes, answer 7 of 1.20), the bars' density and the notes' size, «Спрятать
/// панели» (brief 4.2.16, without its touch of the paper), «Игра с листа», once the musician has worked somewhere in the
/// piece «Где вы работали» (brief 4.3.16: the trace of the work shows in the notes only on request; PolkaWorkTrace), «Убрать след работы» while it shows, the switch of the one observation at
/// a first opening (PolkaObservationSwitch; brief 4.7.11), and «Что делает касание»
/// (brief 4.2.15); the canvas draws neither, so they stand last. A row whose screen is a later stage's is not shown: the
/// contents, the drafts, what shows in the notes, another key. «Настройки» stand last, over the piece as from the library. Every choice is its owner's: PageViewModel,
/// the device's settings, the piece's step of «Ноты крупнее»; this only shows and asks them. As B-102 draws it: the two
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
    /// Opens «Записи себя», the takes' panel.
    let takes: () -> Void
    /// Opens «Что делает касание».
    let touches: () -> Void
    let close: () -> Void
    @ObservedObject private var pageViews = PageViewModel.shared
    @ObservedObject private var settings = DeviceSettings.shared
    @ObservedObject private var observations = PolkaObservationSwitch.shared
    @ObservedObject private var largerNotes: LargerNotesModel
    @ObservedObject private var trace: PolkaWorkTrace
    /// «Материалы» was touched: the piece's sources show in place of the groups.
    @State private var sources = false
    @Environment(\.dynamicTypeSize) private var typeSize

    init(session: PolkaPieceSession, landscape: Bool, materials: PolkaPieceMaterials, details: (() -> Void)? = nil,
         openSettings: (() -> Void)?, takes: @escaping () -> Void, touches: @escaping () -> Void, close: @escaping () -> Void) {
        self.session = session
        self.landscape = landscape
        self.materials = materials
        self.details = details
        self.openSettings = openSettings
        self.takes = takes
        self.touches = touches
        self.close = close
        largerNotes = session.score.largerNotes
        trace = session.tools.trace
    }

    private var text: UIText { session.text }

    var body: some View {
        Group {
            if sources {
                PolkaMaterialsList(materials: materials, close: close).frame(width: PolkaSize.panelWidth)
            } else {
                PolkaMoreGroups {
                    PolkaPieceMorePiece(text: text, materials: materials, takes: takes, details: details, sources: $sources, close: close)
                } reading: {
                    reading
                } foot: {
                }
            }
        }
        // What was worked at since the piece opened (a take, a try) is read as «Ещё» opens.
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
            PolkaRule()
            PolkaMoreChoice(name: text["polkaPiece.more.bars"]) {
                PolkaSegments(name: text["polkaPiece.more.bars"], options: [
                    PolkaOption(value: true, title: text["polkaPiece.more.even"]),
                    PolkaOption(value: false, title: text["polkaPiece.more.dense"]),
                ], selection: Binding(get: { settings.isOn("score.evenBars") }, set: { session.chooseEvenBars($0) }))
            }
            if let size = largerNotes.answer {
                PolkaRule()
                PolkaMoreChoice(name: text["polkaPiece.more.size"], under: typeSize.isAccessibilitySize) {
                    PolkaTempo(value: text.percent(size.percent), caption: nil,
                               name: text["polkaPiece.more.size"],
                               slower: PolkaAction(title: text["polkaPiece.more.smaller"]) { session.score.chooseLargerNotes(by: -1) },
                               faster: PolkaAction(title: text["polkaPiece.more.larger"]) { session.score.chooseLargerNotes(by: 1) },
                               canSlow: size.step > size.minStep, canSpeed: size.step < size.maxStep)
                }
            }
        }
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
        if let openSettings {
            item(text["polkaLibrary.settings"], sign: .icon(.gear), action: openSettings).accessibilityIdentifier("ml-more-settings")
        }
    }

    /// Whether the size chosen changes what shows: only while the pages turn (the scroll lays every page at one size,
    /// score.css) and are the A4 ones. Pages laid out for the screen show one at a time, counted from the size chosen
    /// before (`PageViewSettings.largerPage`, E-score-30). Else the row is not shown (kit rules, «Недоступное»).
    private var sizeApplies: Bool {
        pageViews.settings.turning == .pages && largerNotes.shown == nil
    }

    /// Whether «Полстраницы вперёд» changes what shows (answer 7 of 1.20): only where a half page can come in the view the
    /// page is told (`Shown.aheadComes`, over pages laid out for the screen one page to a view); else the switch is not
    /// shown, as «Размер» is not.
    private var aheadApplies: Bool {
        pageViews.settings.shown(landscape: landscape).onScreenPages(largerNotes.shown != nil).aheadComes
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
        if let takes { PolkaMoreRow(title: text["polkaPiece.more.takes"], sign: .icon(.mic), close: close, action: takes) }
        if let details { PolkaMoreRow(title: text["polkaLibrary.details"], sign: .icon(.info), close: close, action: details) }
    }
}
