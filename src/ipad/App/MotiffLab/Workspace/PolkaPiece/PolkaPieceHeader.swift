import SwiftUI

/// The notes' top bar (kit rules, «Верхняя строка»; canvas NT-01, B-75, P-01): the way back to the library, the source the main notes
/// are made from with those notes open (PolkaSourcePair), the piece's title and composer, «Закладки» (PolkaBookmarksButton), the pencil and «Ещё» (B-102). The title is
/// the one of the piece's line in the library (`details`), so what «Сведения о пьесе» writes while the piece is open shows at once.
/// The pencil is always there, but on a piece opened only to read («Только чтение», PolkaReadOnlySign, NE-34); a touch
/// turns its lens on (canvas B-17): the shelf stays, and in the title's place stands the pencil's one capsule
/// (PolkaPencilCapsule) with the phrases' boundary tool, the drawing tools, the fingers' tool (B-93), «Отменить», «Вернуть» and ×; nothing
/// lies over the notes. Which tool is on is read from the three models (`PolkaPencil.tool`). While the
/// place's notes are hidden a light plate before the title says so (canvas B-09, O-04; PolkaHiddenNotes.plate), and «Показать ноты», after the check «Спрятать ноты»,
/// stands before «Закладки» (PolkaHidingButton). Between «Закладки» and the pencil is the eye (PolkaEyeButton).
struct PolkaPieceHeader: View {
    let session: PolkaPieceSession
    /// Observed for the plate: «Ноты спрятаны», «Фраза 3 спрятана», and for a moment «Ноты показаны».
    @ObservedObject var hiding: PolkaHiddenNotes
    /// Observed for the pencil's lens (`PhraseSignsModel.tool`).
    @ObservedObject var signs: PhraseSignsModel
    /// Observed for the pencil's fingers' tool (`FingeringModel.taking`).
    @ObservedObject var fingering: FingeringModel
    @ObservedObject var selection: SelectionModel
    /// Observed for the pencil's drawing tools and their steps.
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
    /// Opens «Записи себя», the takes' panel.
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
        selection = session.score.selectionModel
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
                         pair: materials.paired ? PolkaSourcePair(materials: materials) : nil, plate: hiding.plate,
                         middle: tool.map { AnyView(capsule($0)) }, counting: session.tools.counting,
                         way: .library(PolkaAction(title: text["polkaPiece.library"], perform: back))) {
            if hiding.hidden || hiding.opened, !lens { PolkaHidingButton(text: text, hiding: hiding) }
            PolkaReadOnlySign(piece: session.piece, text: text)
            PolkaBookmarksButton(text: text, open: bookmarksOpen, worded: !lens, press: bookmarks)
            PolkaEyeButton(text: text, eye: session.sheet.eye)
            if session.piece.readOnly {
                PolkaReadOnlySign(piece: session.piece, text: text, inPencilPlace: true)
            } else {
                PolkaPencilButton(text: text, on: lens) { pencil(lens ? nil : taken.first) }
            }
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaPieceMore(session: session, landscape: landscape, materials: materials, details: details?.open,
                               openSettings: settings, contents: contents, phrases: phrases, whole: whole, takes: takes, touches: touches, close: close)
            }
        }
    }

    /// The pencil's capsule with its `tool` on.
    private func capsule(_ tool: PolkaPencilTool) -> some View {
        let taken = PolkaPencil(session)
        let canUndo = PolkaPencil.canUndo(tool, digits: fingering.digits.count, phraseSteps: selection.phraseSteps.canUndo, strokes: pen.canUndo)
        let canRedo = PolkaPencil.canRedo(tool, phraseSteps: selection.phraseSteps.canRedo, strokes: pen.canRedo)
        return PolkaPencilCapsule(text: session.text, tools: PolkaPencilCapsule.onNotes(writing: pen.pen.writing.hand), chosen: tool,
                                  refused: session.score.penRefusal.map { session.text[$0] }, choose: { pencil($0) },
                                  undo: .init(can: canUndo) { taken.undo(tool) }, redo: .init(can: canRedo) { taken.redo(tool) }) { pencil(nil) }
    }
}

/// The pencil of the top bar, on the notes and on a PDF, whose `name` says what it does there.
struct PolkaPencilButton: View {
    let text: UIText
    var name = "polkaPiece.pencil.open"
    /// Its lens is on the notes.
    let on: Bool
    let press: () -> Void

    var body: some View {
        Button(action: press) {
            PolkaIcon(.pencil, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(text[name])
        .accessibilityIdentifier("ml-pencil")
        .help(text[name])
        .polkaSelected(on)
    }
}

/// «Показать ноты» while the place's notes are hidden and «Спрятать ноты» after the check, by one action each (brief 4.9.4): in the
/// top bar, for hiding changes nothing on the shelf (E-shelf136-4). A third of the screen has no room for it; there it is the row
/// of «Инструменты».
private struct PolkaHidingButton: View {
    let text: UIText
    @ObservedObject var hiding: PolkaHiddenNotes
    @Environment(\.polkaTopBarWidth) private var width

    var body: some View {
        if width >= PolkaBarMeasure.composerLeast {
            let hidden = hiding.hidden
            let name = text[hidden ? "polkaPiece.hidden.show" : "polkaPiece.hidden.hide"]
            Button(action: hidden ? hiding.show : hiding.hideAgain) {
                PolkaIcon(hidden ? .eye : .eyeoff, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(name)
            .accessibilityHint(hidden ? "" : text["polkaPiece.hidden.again.hint"])
            .accessibilityIdentifier(hidden ? "ml-hidden-show" : "ml-hidden-again")
            .help(name)
        }
    }
}
