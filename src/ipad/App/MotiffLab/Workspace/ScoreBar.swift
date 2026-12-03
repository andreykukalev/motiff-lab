import SwiftUI

/// The bar over the score (ds.css `.bar`), the row of the top strip of «Пюпитр» (spec score-reading §3.2, v1.7 e-1): back to
/// the library, the Contents, the title, which opens the Contents the way a reader opens a book at its contents, the
/// switch of views and Sources, the pages in view; at the right the modes, ⓘ with its list, the Circle, «Инструмент»,
/// Insights, «Вид страницы» and More.
/// It shows what it is handed and calls the actions it is handed, and holds no controller (v1.6 i-10): the layers list
/// comes made, the modes get the mode and the Pen; where it stands is the screen's (`ScoreScreenContent.topStrip`).
struct ScoreBar: View {
    let title: String
    let pages: ScoreController.PagesInView
    let text: UIText
    /// The bar's mode (`ScoreController.mode`), chosen in the modes.
    @Binding var mode: InteractionMode
    /// The bar's Pen, in the modes.
    let penModel: PenModel
    /// Extra information's button shows whether it is on.
    @ObservedObject var marksModel: MarksModel
    /// Handed on to More, for its way to Check and «Мои правки».
    let checkModel: CheckModel
    /// The list of extra information and the player's layers, under the ⓘ button's chevron and in More.
    let layers: LayersList
    /// Which panels are open (PanelState), and the screen's way to change them.
    let panels: PanelState
    let change: (PanelState.Intent) -> Void
    /// PDF | Notes (0023): goes to the PDF the notes were read from; nil for notes with none.
    let pdf: (() -> Void)?
    /// Piece DNA from More.
    let openDna: () -> Void
    /// ⓘ: shows or hides what the app adds over the notes (`MarksModel.toggleExtra`).
    let toggleExtra: () -> Void
    /// The Reference's circle of fifths; nil where there is none.
    var openReference: (() -> Void)?
    /// What went wrong, if anything did, which More says (the player's, else the score's).
    let problem: String?
    /// More's question about the whole piece: the assistant's panel opens on it (#582 item 17.1).
    let askAboutPiece: () -> Void
    /// The piece's views for the switch of all views (version 0.6, 0030), in PDF | Notes' place with
    /// Sources after it.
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
    /// The recording notes' part of the list (v1.8 з-6), over the rest, for the piece's own notes; nil for a view shown over it.
    var recordingFrame: RecordingFrameInfo?
    /// «Вид страницы»'s menu, made by the screen (PageViewMenu).
    let pageView: PageViewMenu
    /// «Инструмент»'s menu (v1.9 и-1), made by the screen; nil where the guitar is not offered (a view shown over the piece).
    var instrument: InstrumentMenu?
    let back: () -> Void
    /// The list of extra information under the ⓘ button's chevron.
    @State private var extraOpen = false
    /// «Вид страницы»'s menu under its button.
    @State private var pageViewOpen = false

    /// The bar is laid out as the PDF's (TopBar, #479 item 13, #582 item 2): Back, the Contents, the title and the switch
    /// in the same places in both views, then the pages in view, and each view's own actions at the right.
    var body: some View {
        TopBar(width: width, pages: pageText, note: viewNote) {
            BarLeading(title: title, contentsOpen: panels.binding(.contents, change: change), text: text, back: back)
            if let sourceLayers, let pickView {
                SourcesViewSwitch(layers: sourceLayers, current: currentView, text: text, pick: pickView) { change(.open(.versions)) }
                if viewing == nil { SourcesButton(open: panels[.versions], text: text) { change(.toggle(.versions)) } }
            } else if let pdf {
                PdfNotesSwitch(onPdf: false, text: text) { pdf() }
            }
            if let viewing { Tag(text: viewing, kind: .assumed) }
        } actions: {
            actions(compact: false)
        } compact: {
            actions(compact: true)
        }
    }

    /// In groups without captions, in the order of «Пюпитр» (spec score-reading §3.2): how the score is used (the modes),
    /// then what it shows (the extra information and its list), the Circle and Insights, then «Вид страницы» and More.
    /// Compact where the bar is short (#582 item 2): the chosen mode by its icon alone.
    @ViewBuilder private func actions(compact: Bool) -> some View {
        // The modes (version 0.5): one group for the score and the roll, the Pen in it.
        ModeGroup(mode: $mode, penModel: penModel, text: text, compact: compact)
        PaletteDivider()
        viewButtons
        if let openReference {
            // The Reference: the Circle, the circle with a sharp, opens the circle of fifths.
            Button(action: openReference) {
                Icon(name: "keysig", size: CGFloat.ds("icon-l")).frame(width: 40, height: 40)
            }
            .buttonStyle(BarActionStyle())
            .accessibilityLabel(text["reference.open"])
            .accessibilityHint(text["reference.openHint"])
        }
        // The instrument the notes show for (v1.9 и-1), beside the Circle, as the UX doc places it.
        if let instrument { InstrumentButton(menu: instrument, text: text, compact: compact) }
        Button {
            change(.toggle(.insights))
        } label: {
            Icon(name: "insight", size: CGFloat.ds("icon-l")).frame(width: 40, height: 40)
        }
        .buttonStyle(BarActionStyle(on: panels[.insights]))
        .accessibilityLabel(text["bar.insights"])
        .accessibilityAddTraits(panels[.insights] ? .isSelected : [])
        PaletteDivider()
        // How the pages turn and their size (spec score-reading §4, v1.7 e-3), before More.
        PageViewButton(menu: pageView, text: text, open: $pageViewOpen)
        playAndMore
    }

    /// What the score shows: the extra information and its list, with the phrases' marks first; the piano roll is the
    /// pill's alone (Andrei's 0.8 test, finding 7, answer 1).
    @ViewBuilder private var viewButtons: some View {
        // Extra information (testing item 33): one press shows or hides what the app adds over the notes; the chevron
        // lists each kind and the player's own marks.
        HStack(spacing: 0) {
            let on = !marksModel.hiddenLayers.contains("extra")
            Button(action: toggleExtra) {
                Icon(name: "info", size: CGFloat.ds("icon-l")).frame(width: 40, height: 40)
            }
            .buttonStyle(BarActionStyle(on: on))
            .accessibilityLabel(text["extra.toggle"])
            .accessibilityHint(text["extra.hint"])
            .accessibilityAddTraits(on ? .isSelected : [])
            Button {
                extraOpen.toggle()
            } label: {
                Icon(name: "chevd", size: CGFloat.ds("icon-s")).frame(width: 20, height: 40)
            }
            .buttonStyle(BarActionStyle(on: extraOpen))
            .accessibilityLabel(text["extra.list"])
            .popover(isPresented: $extraOpen) {
                VStack(alignment: .leading, spacing: 0) {
                    if let recordingFrame { recordingFrame }
                    layers
                }
                    .padding(CGFloat.ds("s-4"))
                    .frame(width: 300, alignment: .leading)
                    .presentationCompactAdaptation(.popover)
            }
        }
    }

    /// More: the pill, always shown, plays (the playback model, v0.5.2, #479 item 22).
    @ViewBuilder private var playAndMore: some View {
        Button {
            change(.toggle(.more))
        } label: {
            Icon(name: "more", size: CGFloat.ds("icon-l")).frame(width: 40, height: 40)
        }
        .buttonStyle(BarActionStyle(on: panels[.more]))
        .accessibilityLabel(text["bar.more"])
        .popover(isPresented: panels.binding(.more, change: change)) {
            MorePanel(checkModel: checkModel, layers: layers, text: text, problem: problem, openCheck: {
                change(.openFromMore(.check))
            }, openVersions: viewing == nil ? openSources : nil, openSettings: {
                change(.openFromMore(.settings))
            }, openDna: {
                change(.close(.more))
                openDna()
            }, askAboutPiece: {
                change(.close(.more))
                askAboutPiece()
            })
        }
    }

    /// Sources from More.
    private func openSources() {
        change(.openFromMore(.versions))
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
