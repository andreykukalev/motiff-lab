import SwiftUI

/// The notes' top bar (kit rules, «Лист на пюпитре»; canvas PS-01, P-01; Andrei's answer 7 of 21.12): the way back to
/// the library, the piece's title, the pencil and «Ещё» (B-102), nothing else. The title is the one of the piece's line
/// in the library (`details`), so what «Сведения о пьесе» writes while the piece is open shows at once. The notes are
/// the piece's main source, so no source is named here: a piece's recordings are chosen in «Ещё» (PolkaPieceMore), and
/// the source's button stands only on a recording's screen (PolkaRecordingHeader). The pencil is always there; a touch
/// turns its lens on (canvas B-17): the shelf stays, and in the title's place stands the pencil's one capsule
/// (PolkaPencilCapsule) with the phrases' boundary tool, «Отменить» and «Готово»; nothing lies over the notes. While the
/// place's notes are hidden a light plate before the title says so (canvas B-09, O-04; PolkaHiddenNotes.plate).
struct PolkaPieceHeader: View {
    let session: PolkaPieceSession
    /// Observed for the plate: «Ноты спрятаны», «Фраза 3 спрятана», and for a moment «Ноты показаны».
    @ObservedObject var hiding: PolkaHiddenNotes
    /// Observed for the pencil's lens (`PhraseSignsModel.tool`).
    @ObservedObject var signs: PhraseSignsModel
    @ObservedObject var selection: SelectionModel
    let landscape: Bool
    let details: PolkaPieceDetails?
    let materials: PolkaPieceMaterials
    /// Opens «Что делает касание» over the screen.
    let touches: () -> Void
    /// The pencil pressed, to turn its lens on (true) or off: the screen closes its panel first.
    let pencil: (Bool) -> Void
    let back: () -> Void

    init(session: PolkaPieceSession, hiding: PolkaHiddenNotes, landscape: Bool, details: PolkaPieceDetails?, materials: PolkaPieceMaterials,
         touches: @escaping () -> Void, pencil: @escaping (Bool) -> Void, back: @escaping () -> Void) {
        self.session = session
        self.hiding = hiding
        signs = session.score.phraseSigns
        selection = session.score.selectionModel
        self.landscape = landscape
        self.details = details
        self.materials = materials
        self.touches = touches
        self.pencil = pencil
        self.back = back
    }

    var body: some View {
        let text = session.text
        let lens = signs.tool
        let capsule = PolkaPencilCapsule(text: text, canUndo: selection.phraseSteps.canUndo, undo: session.phrases.undoEdit) { pencil(false) }
        PolkaPieceTopBar(title: details?.title ?? session.score.piece?.title ?? session.piece.title, plate: hiding.plate,
                         middle: lens ? AnyView(capsule) : nil, back: PolkaAction(title: text["polkaPiece.library"], perform: back)) {
            Button { pencil(!lens) } label: {
                PolkaIcon(.pencil, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(text["polkaPiece.pencil.open"])
            .accessibilityIdentifier("ml-pencil")
            .help(text["polkaPiece.pencil.open"])
            .polkaSelected(lens)
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaPieceMore(session: session, landscape: landscape, materials: materials, details: details?.open,
                               touches: touches, close: close)
            }
        }
    }
}
