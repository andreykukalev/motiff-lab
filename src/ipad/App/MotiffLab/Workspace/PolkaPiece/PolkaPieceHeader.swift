import SwiftUI

/// The notes' top bar (kit rules, «Лист на пюпитре»; canvas PS-01, P-01; Andrei's answer 7 of 21.12): the way back to
/// the library, the piece's title, the pencil and «Ещё» (B-102), nothing else. The title is the one of the piece's line
/// in the library (`details`), so what «Сведения о пьесе» writes while the piece is open shows at once. The notes are
/// the piece's main source, so none is named here but in a piece with a PDF too, whose «PDF | Ноты» stands before the pencil
/// (PolkaSourceSwitch, PS-12): a piece's recordings are chosen in «Ещё» (PolkaPieceMore), and
/// the source's button stands only on a recording's screen (PolkaRecordingHeader). The pencil is always there; a touch
/// turns its lens on (canvas B-17): the shelf stays, and in the title's place stands the pencil's one capsule
/// (PolkaPencilCapsule) with the phrases' boundary tool, the fingers' tool (B-93), «Отменить» and «Готово»; nothing
/// lies over the notes. Which tool is on is read from the two models (`PolkaPencil.tool`). While the
/// place's notes are hidden a light plate before the title says so (canvas B-09, O-04; PolkaHiddenNotes.plate); while they are open after a try «Спрятать снова» stands before the pencil.
struct PolkaPieceHeader: View {
    let session: PolkaPieceSession
    /// Observed for the plate: «Ноты спрятаны», «Фраза 3 спрятана», and for a moment «Ноты показаны».
    @ObservedObject var hiding: PolkaHiddenNotes
    /// Observed for the pencil's lens (`PhraseSignsModel.tool`).
    @ObservedObject var signs: PhraseSignsModel
    /// Observed for the pencil's fingers' tool (`FingeringModel.taking`).
    @ObservedObject var fingering: FingeringModel
    @ObservedObject var selection: SelectionModel
    let landscape: Bool
    let details: PolkaPieceDetails?
    let materials: PolkaPieceMaterials
    /// Opens «Настройки» over the piece; nil where they cannot be shown.
    let settings: (() -> Void)?
    /// Opens «Фразы» and «Вся пьеса».
    let phrases: () -> Void
    let whole: () -> Void
    /// Opens «Записи себя», the takes' panel.
    let takes: () -> Void
    /// Opens «Что делает касание» over the screen.
    let touches: () -> Void
    /// The pencil taken with a tool, or put away (nil): the screen closes its panel first.
    let pencil: (PolkaPencilTool?) -> Void
    let back: () -> Void

    init(session: PolkaPieceSession, hiding: PolkaHiddenNotes, landscape: Bool, details: PolkaPieceDetails?, materials: PolkaPieceMaterials,
         settings: (() -> Void)?, phrases: @escaping () -> Void, whole: @escaping () -> Void, takes: @escaping () -> Void,
         touches: @escaping () -> Void, pencil: @escaping (PolkaPencilTool?) -> Void, back: @escaping () -> Void) {
        self.session = session
        self.hiding = hiding
        signs = session.score.phraseSigns
        fingering = session.score.fingering.model
        selection = session.score.selectionModel
        self.landscape = landscape
        self.details = details
        self.materials = materials
        self.settings = settings
        self.phrases = phrases
        self.whole = whole
        self.takes = takes
        self.touches = touches
        self.pencil = pencil
        self.back = back
    }

    var body: some View {
        let text = session.text
        let tool = PolkaPencil.tool(boundary: signs.tool, taking: fingering.taking)
        let lens = tool != nil
        let chosen = tool ?? .boundary
        let canUndo = PolkaPencil.canUndo(chosen, digits: fingering.digits.count, phraseSteps: selection.phraseSteps.canUndo)
        let capsule = PolkaPencilCapsule(text: text, chosen: chosen, choose: { pencil($0) }, canUndo: canUndo,
                                         undo: { PolkaPencil(session).undo(chosen) }) { pencil(nil) }
        PolkaPieceTopBar(title: details?.title ?? session.score.piece?.title ?? session.piece.title, plate: hiding.plate,
                         middle: lens ? AnyView(capsule) : nil, counting: session.tools.counting,
                         way: .library(PolkaAction(title: text["polkaPiece.library"], perform: back))) {
            // The way back after a try, by one action (brief 4.9.4): here, for on the shelf every place is taken; not
            // beside the pencil's capsule, which needs the room.
            if hiding.opened, !lens {
                Button(action: hiding.hideAgain) {
                    PolkaIcon(.eyeoff, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
                .accessibilityLabel(text["polkaPiece.hidden.again"])
                .accessibilityHint(text["polkaPiece.hidden.again.hint"])
                .accessibilityIdentifier("ml-hidden-again")
                .help(text["polkaPiece.hidden.again"])
            }
            // Not beside the pencil's capsule, which needs the room.
            if !lens { PolkaSourceSwitch(materials: materials) }
            Button { pencil(lens ? nil : .boundary) } label: {
                PolkaIcon(.pencil, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(text["polkaPiece.pencil.open"])
            .accessibilityIdentifier("ml-pencil")
            .help(text["polkaPiece.pencil.open"])
            .polkaSelected(lens)
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaPieceMore(session: session, landscape: landscape, materials: materials, details: details?.open,
                               openSettings: settings, phrases: phrases, whole: whole, takes: takes, touches: touches, close: close)
            }
        }
    }
}
