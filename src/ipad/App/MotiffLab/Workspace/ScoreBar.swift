import SwiftUI

/// The bar over the score (ds.css `.bar`), the row of the top strip of «Пюпитр» (spec score-reading §3.2, v1.7 e-1). Since
/// v1.11 («Спокойный экран», plan item 1, the lead's decisions 1–3) at most eight targets, each a fingertip (TopBar): back to
/// the library and the title, which opens the Contents the way a reader opens a book at its contents, the switch of views,
/// the pages in view; at the right the mode, «Вид» (the page view and the layers), «Инструмент», Insights and More (Sources,
/// Piece DNA, the question about the piece, the Circle and the rest).
/// It shows what it is handed and calls the actions it is handed, and holds no controller (v1.6 i-10): the layers list
/// comes made, the mode gets the mode and the Pen; where it stands is the screen's (`ScoreScreenContent.topStrip`).
struct ScoreBar: View {
    let title: String
    let pages: ScoreController.PagesInView
    let text: UIText
    /// The bar's mode (`ScoreController.mode`), chosen in the mode's menu.
    @Binding var mode: InteractionMode
    /// The bar's Pen, in the mode's menu.
    let penModel: PenModel
    /// Handed on to More, for its way to Check, and to «Вид», for «Мои правки».
    let checkModel: CheckModel
    /// The list of extra information and the player's layers, in «Вид».
    let layers: LayersList
    /// Which panels are open (PanelState), and the screen's way to change them.
    let panels: PanelState
    let change: (PanelState.Intent) -> Void
    /// PDF | Notes (0023): goes to the PDF the notes were read from; nil for notes with none.
    let pdf: (() -> Void)?
    /// Piece DNA from More.
    let openDna: () -> Void
    /// The Reference's circle of fifths, from More; nil where there is none.
    var openReference: (() -> Void)?
    /// What went wrong, if anything did, which More says (the player's, else the score's).
    let problem: String?
    /// More's question about the whole piece: the assistant's panel opens on it (#582 item 17.1).
    let askAboutPiece: () -> Void
    /// The piece's views for the switch of all views (version 0.6, 0030), in PDF | Notes' place.
    var sourceLayers: SourceLayers? = nil
    var currentView: String? = nil
    var pickView: ((SourceLayers.ViewEntry) -> Void)? = nil
    /// The read-only tag of a view shown over the piece; nil for the piece itself.
    var viewing: String? = nil
    /// The view's note: how many bars the app wrote where the source's record did not fit (`SourcesModel.Engraved.note`),
    /// the first thing in the bar to give way (TopBar).
    var viewNote: String? = nil
    /// The bar's width, the screen's less the strip's margins (TopBar).
    var width: CGFloat = 0
    /// The recording notes' part of the list (v1.8 з-6), over the rest in «Вид», for the piece's own notes; nil for a view
    /// shown over it.
    var recordingFrame: RecordingFrameInfo?
    /// «Вид страницы»'s menu, made by the screen (PageViewMenu).
    let pageView: PageViewMenu
    /// «Инструмент»'s menu (v1.9 и-1), made by the screen; nil where the guitar is not offered (a view shown over the piece).
    var instrument: InstrumentMenu?
    let back: () -> Void

    /// The bar is laid out as the PDF's (TopBar, #479 item 13, #582 item 2): Back, the title and the switch in the same
    /// places in both views, then the pages in view, and each view's own actions at the right, the mode, «Вид»,
    /// «Инструмент» and More where the PDF's has them too.
    var body: some View {
        TopBar(width: width, pages: pageText, note: viewNote) {
            BarLeading(title: title, contentsOpen: panels.binding(.contents, change: change), text: text, back: back)
            // The switch with two views or more, as before (E-bar-3).
            if let sourceLayers, let pickView {
                SourcesViewSwitch(layers: sourceLayers, current: currentView, text: text, pick: pickView) { change(.open(.versions)) }
            } else if let pdf {
                PdfNotesSwitch(onPdf: currentView == PdfScreen.documentView, text: text) { pdf() }
            }
            if let viewing { Tag(text: viewing, kind: .assumed) }
        } actions: {
            actions(compact: false)
        } compact: {
            actions(compact: true)
        }
    }

    /// In the order of the lead's decision 1 (v1.11): how the score is used (the mode), how it shows («Вид», «Инструмент»),
    /// Insights, then More. Compact where the bar is short (#582 item 2): each by its icon alone.
    @ViewBuilder private func actions(compact: Bool) -> some View {
        ModeGroup(mode: $mode, penModel: penModel, text: text, compact: compact)
        ViewButton(menu: pageView, text: text, compact: compact, layers: VStack(alignment: .leading, spacing: 0) {
            if let recordingFrame { recordingFrame }
            layers
            // «Мои правки» (version 0.5), a layer, so «Вид»'s since v1.12 (the lead's decision 4: More holds actions only);
            // here, not in `LayersList`, which the Pen palette shows too.
            EditsLayerSection(checkModel: checkModel, text: text)
        })
        // The instrument the notes show for (v1.9 и-1).
        if let instrument { InstrumentButton(menu: instrument, text: text, compact: compact) }
        Button {
            change(.toggle(.insights))
        } label: {
            BarIcon(name: "insight")
        }
        .buttonStyle(BarActionStyle(on: panels[.insights]))
        .accessibilityLabel(text["bar.insights"])
        .accessibilityAddTraits(panels[.insights] ? .isSelected : [])
        more
    }

    /// More: Sources, Piece DNA, the question about the piece, the Circle and the rest (MorePanel).
    @ViewBuilder private var more: some View {
        BarMoreButton(open: panels.binding(.more, change: change), text: text) {
            MorePanel(checkModel: checkModel, text: text, problem: problem, openCheck: {
                change(.openFromMore(.check))
            }, openVersions: viewing == nil ? openSources : nil, openSettings: {
                change(.openFromMore(.settings))
            }, openDna: {
                change(.close(.more))
                openDna()
            }, askAboutPiece: {
                change(.close(.more))
                askAboutPiece()
            }, openReference: referenceFromMore, openGestures: {
                change(.close(.more))
                change(.open(.gestures))
            })
        }
    }

    /// Sources from More.
    private func openSources() {
        change(.openFromMore(.versions))
    }

    /// The Circle from More: More goes, then the Reference opens, as Piece DNA does (no way back to More, E-bar-5).
    private var referenceFromMore: (() -> Void)? {
        guard let openReference else { return nil }
        return {
            change(.close(.more))
            openReference()
        }
    }

    /// "p. 2 of 4", or "pp. 1–2 of 4" with two pages to a row, and "p. 1 of 4 · larger" on pages laid out for the screen
    /// («Ноты крупнее», spec §4.3: their numbers are the layout's own); nothing before the score is laid out.
    private var pageText: String? {
        guard pages.count > 0 else { return nil }
        let numbers = pages.first == pages.last
            ? text.format("bar.page", String(pages.first), String(pages.count))
            : text.format("bar.pages", String(pages.first), String(pages.last), String(pages.count))
        return pages.layout == 0 ? numbers : text.format("pageView.largerPages", numbers)
    }
}
