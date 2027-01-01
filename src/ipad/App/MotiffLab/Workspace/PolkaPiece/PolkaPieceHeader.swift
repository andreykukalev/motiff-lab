import SwiftUI

/// The notes' top bar (kit rules, «Верхняя строка»; canvas NT-01, B-75, P-01): the way back to the library, the source the main notes
/// are made from with those notes open (PolkaSourcePair), the piece's title and composer, «Закладки» (PolkaBookmarksButton), the pencil and «Ещё» (B-102). The title is
/// the one of the piece's line in the library (`details`), so what «Сведения о пьесе» writes while the piece is open shows at once.
/// The pencil is always there, but on a piece opened only to read («Только чтение», PolkaReadOnlySign, NE-34); a touch
/// turns its lens on (canvas B-17): the bar and the shelf stay as they are, and its tools stand in the panel over the map (PolkaPieceFoot).
/// Which tool is on is read from the three models (`PolkaPencil.tool`). Hidden notes that show again by
/// themselves are told on a light plate before the title for a moment (PolkaHiddenNotes.endedNow); while they are hidden the shelf says it. Between
/// «Закладки» and the pencil is the eye (PolkaEyeButton).
struct PolkaPieceHeader: View {
    let session: PolkaPieceSession
    /// Observed for the plate «Ноты показаны».
    @ObservedObject var hiding: PolkaHiddenNotes
    /// Observed for the pencil's lens (`PhraseSignsModel.tool`).
    @ObservedObject var signs: PhraseSignsModel
    /// Observed for the pencil's fingers' tool (`FingeringModel.taking`).
    @ObservedObject var fingering: FingeringModel
    /// Observed for the pencil's drawing tools.
    @ObservedObject var pen: PenModel
    let landscape: Bool
    let details: PolkaPieceDetails?
    @ObservedObject var materials: PolkaPieceMaterials
    /// Opens «Настройки» over the piece; nil where they cannot be shown.
    let settings: (() -> Void)?
    /// Opens «Фразы» and «Вся пьеса».
    let phrases: () -> Void
    let whole: () -> Void
    /// The bookmarks' list open, what «Закладки» does with it, and what opens «Оглавление».
    let bookmarksOpen: Bool
    let bookmarks: () -> Void
    let contents: () -> Void
    /// Opens «Записи себя», the card of «Записать себя».
    let takes: () -> Void
    /// Opens «Что делает касание» over the screen.
    let touches: () -> Void
    /// The pencil taken with a tool, or put away (nil): the screen closes its panel first.
    let pencil: (PolkaPencilTool?) -> Void
    let back: () -> Void

    init(session: PolkaPieceSession, hiding: PolkaHiddenNotes, landscape: Bool, details: PolkaPieceDetails?, materials: PolkaPieceMaterials,
         settings: (() -> Void)?, phrases: @escaping () -> Void, whole: @escaping () -> Void,
         bookmarksOpen: Bool, bookmarks: @escaping () -> Void, contents: @escaping () -> Void, takes: @escaping () -> Void,
         touches: @escaping () -> Void, pencil: @escaping (PolkaPencilTool?) -> Void, back: @escaping () -> Void) {
        self.session = session
        self.hiding = hiding
        signs = session.score.phraseSigns
        fingering = session.score.fingering.model
        pen = session.score.penModel
        self.landscape = landscape
        self.details = details
        self.materials = materials
        self.settings = settings
        self.phrases = phrases
        self.whole = whole
        self.bookmarksOpen = bookmarksOpen
        self.bookmarks = bookmarks
        self.contents = contents
        self.takes = takes
        self.touches = touches
        self.pencil = pencil
        self.back = back
    }

    var body: some View {
        let text = session.text
        let taken = PolkaPencil(session)
        let tool = PolkaPencil.tool(boundary: signs.tool, taking: fingering.taking, drawing: pen.drawing)
        let lens = tool != nil
        PolkaPieceTopBar(title: details?.title ?? session.score.piece?.title ?? session.piece.title, composer: details?.composer,
                         pair: materials.paired ? PolkaSourcePair(materials: materials) : nil, plate: hiding.endedNow ? text["polkaPiece.hidden.ended"] : nil,
                         way: .library(PolkaAction(title: text["polkaPiece.library"], perform: back))) {
            PolkaReadOnlySign(piece: session.piece, text: text)
            PolkaBookmarksButton(text: text, open: bookmarksOpen, press: bookmarks)
            PolkaEyeButton(text: text, eye: session.sheet.eye)
            if session.piece.readOnly {
                PolkaReadOnlySign(piece: session.piece, text: text, inPencilPlace: true)
            } else {
                PolkaPencilButton(text: text, on: lens) { pencil(lens ? nil : taken.first) }
            }
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaPieceMore(session: session, landscape: landscape, details: details?.open,
                               openSettings: settings, contents: contents, phrases: phrases, whole: whole, takes: takes, touches: touches, close: close)
            }
        }
    }
}

/// The pencil of the top bar, on the notes and on a PDF, whose `name` says what it does there.
struct PolkaPencilButton: View {
    let text: UIText
    var name = "polkaPiece.pencil.open"
    /// It is taken, and lit: the bar stays as it is (canvas PS-05).
    let on: Bool
    let press: () -> Void

    var body: some View {
        Button(action: press) {
            PolkaIcon(.pencil, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
                .polkaBarLit(on)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(text[name])
        .accessibilityIdentifier("ml-pencil")
        .help(text[name])
        .polkaSelected(on)
    }
}
