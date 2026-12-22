import SwiftUI

/// «Ещё» at the top bar's end (canvas B-102): «Как читать», the pages turned one at a time or the piece as one scroll,
/// under that choice «Размер» (Andrei, 2026-12-17: a page whole or across the width, in landscape two side by side too,
/// kept for each shape of the screen; the canvas does not draw the row) and «Полстраницы вперёд» (brief 4.2.4, the
/// owner's answer 1 of 7.22: off until turned on here; shown only where a half page comes, answer 7 of 1.20), the
/// bars even or dense and the notes' size, «Игра с листа», and «Сведения о пьесе» (Andrei, 2026-12-16: the details open
/// from here too; the canvas does not draw the row, so it stands after «Игра с листа») and «Что делает касание» (brief
/// 4.2.15, the owner's answer 10 of 7.22; not drawn either, so it stands last); before it, once the musician has
/// worked somewhere in the piece, «Где вы работали» (brief 4.3.16, 7.34: the trace of the work shows in the notes only
/// on request; the canvas draws no way in, so it stands here; PolkaWorkTrace), «Убрать след работы» while it shows,
/// and, in a piece with a recording beside its notes, the piece's sources (PolkaMaterialsList; PS-01's «Ещё: о пьесе,
/// источники нот, настройки»). Its other rows (what shows in the
/// notes, another key, the settings) are the later stages'. Every choice is its owner's: PageViewModel, the device's
/// settings, the piece's step of «Ноты крупнее»; this only shows and asks them. As B-102 draws it: a hair rule over
/// every row, the names in one column and the choices in the other (the two groups of segments as wide as each other),
/// every row's words starting at one inset, and at a row that opens something its sign in a round tile at its start and
/// an arrow at its end (answer 5 of 18.12): «Игра с листа» B-102's own sign (the kit has none), the others the kit's
/// `info` and `finger`, which the canvas does not draw.
struct PolkaPieceMore: View {
    let session: PolkaPieceSession
    /// The screen's shape, which «Размер» is chosen for.
    let landscape: Bool
    /// The piece's notes and recordings: with a recording beside the notes, they are chosen here (the notes' top bar
    /// names no source, Andrei's answer 7 of 21.12).
    @ObservedObject var materials: PolkaPieceMaterials
    /// Opens «Сведения о пьесе»; nil for a piece the library has no line for.
    let details: (() -> Void)?
    /// Opens «Что делает касание».
    let touches: () -> Void
    let close: () -> Void
    @ObservedObject private var pageViews = PageViewModel.shared
    @ObservedObject private var settings = DeviceSettings.shared
    @ObservedObject private var largerNotes: LargerNotesModel
    @ObservedObject private var trace: PolkaWorkTrace

    init(session: PolkaPieceSession, landscape: Bool, materials: PolkaPieceMaterials, details: (() -> Void)? = nil,
         touches: @escaping () -> Void, close: @escaping () -> Void) {
        self.session = session
        self.landscape = landscape
        self.materials = materials
        self.details = details
        self.touches = touches
        self.close = close
        largerNotes = session.score.largerNotes
        trace = session.tools.trace
    }

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaMoreHeading(words: text["polkaPiece.more.reading"])
            Grid(alignment: .leading, horizontalSpacing: PolkaSpace.md, verticalSpacing: PolkaSpace.sm) {
                PolkaRule()
                row(text["polkaPiece.more.turning"]) {
                    PolkaSegments(name: text["polkaPiece.more.turning"], options: [
                        PolkaOption(value: PageViewSettings.Turning.pages, title: text["polkaPiece.more.pages"]),
                        PolkaOption(value: PageViewSettings.Turning.scroll, title: text["polkaPiece.more.scroll"]),
                    ], selection: Binding(get: { pageViews.settings.turning }, set: { pageViews.choose($0) }))
                }
                if sizeApplies {
                    row(text["polkaPiece.more.pageSize"]) {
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
                row(text["polkaPiece.more.bars"]) {
                    PolkaSegments(name: text["polkaPiece.more.bars"], options: [
                        PolkaOption(value: true, title: text["polkaPiece.more.even"]),
                        PolkaOption(value: false, title: text["polkaPiece.more.dense"]),
                    ], selection: Binding(get: { settings.isOn("score.evenBars") }, set: { session.chooseEvenBars($0) }))
                }
                if let size = largerNotes.answer {
                    PolkaRule()
                    row(text["polkaPiece.more.size"]) {
                        PolkaTempo(value: text.percent(size.percent), caption: nil,
                                   name: text["polkaPiece.more.size"],
                                   slower: PolkaAction(title: text["polkaPiece.more.smaller"]) { session.score.chooseLargerNotes(by: -1) },
                                   faster: PolkaAction(title: text["polkaPiece.more.larger"]) { session.score.chooseLargerNotes(by: 1) },
                                   canSlow: size.step > 0, canSpeed: size.step < size.maxStep)
                    }
                }
            }
            item(text["polkaPiece.sightReading"], sign: .canvas(.sightReading)) {
                session.startSightReading()
            }
            if let details { item(text["polkaLibrary.details"], sign: .icon(.info), action: details) }
            if !trace.places.isEmpty {
                item(text[trace.shown ? "polkaPiece.trace.hide.row" : "polkaPiece.trace.show"], sign: .icon(.place)) { trace.show(!trace.shown) }
            }
            if materials.offered {
                PolkaRule()
                PolkaMaterialsList(materials: materials, close: close)
            }
            item(text["polkaPiece.more.touches"], sign: .icon(.finger), action: touches)
        }
        .frame(width: PolkaSize.panelWidth)
        // What was worked at since the piece opened (a take, a try) is read as «Ещё» opens.
        .task { await trace.read() }
    }

    /// Whether the size chosen changes what shows: only while the pages turn (the scroll lays every page at one size,
    /// score.css) and are the A4 ones (pages laid out for the screen show one whole, `PageViewSettings.Shown.onScreenPages`).
    /// Else the row is not shown (kit rules, «Недоступное»: no action that would give nothing).
    private var sizeApplies: Bool {
        pageViews.settings.turning == .pages && largerNotes.shown == nil
    }

    /// Whether «Полстраницы вперёд» changes what shows (answer 7 of 1.20): only where a half page can come in the view the
    /// page is told (`Shown.aheadComes`, over pages laid out for the screen one page whole); else the switch is not
    /// shown, as «Размер» is not.
    private var aheadApplies: Bool {
        pageViews.settings.shown(landscape: landscape).onScreenPages(largerNotes.shown != nil).aheadComes
    }

    /// A row that closes «Ещё» and opens what it names, under its rule: its name alone, no second line (B-102 of 21.12).
    @ViewBuilder
    private func item(_ title: String, sign: PolkaMoreItem.Sign, action: @escaping () -> Void) -> some View {
        PolkaRule()
        PolkaMoreItem(title: title, sign: sign, close: close, action: action)
    }

    /// A row of «Как читать»: its name in the first column, its choice in the second, at the row's end.
    private func row<Choice: View>(_ name: String, @ViewBuilder choice: () -> Choice) -> some View {
        GridRow {
            Text(name).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                .padding(.leading, PolkaSpace.sm)
                .accessibilityHidden(true)
            choice()
                .gridColumnAlignment(.trailing)
                .padding(.trailing, PolkaSpace.sm)
        }
    }
}
