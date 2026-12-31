import SwiftUI

/// The top bar over the whole piece: the plate, the piece's title, «Как устроена», which opens its panel and closes it, and the ×. While the app's version
/// of the sections is open only the × is there (canvas VP-10); while the musician marks their sections the capsule «Разделы» stands
/// in the title's place, with the marking's own Undo and × (VP-05).
struct PolkaWholeHeader: View {
    let title: String
    let text: UIText
    @ObservedObject var own: PolkaOwnReading
    @ObservedObject var marking: PolkaSectionMarking
    @Binding var panel: PolkaPieceScreen.Panel?
    let close: () -> Void

    var body: some View {
        PolkaPieceTopBar(title: title, plate: marking.on ? nil : text["polkaPiece.whole"], middle: marking.on ? AnyView(capsule) : nil,
                         way: marking.on ? .within : .close(PolkaAction(title: text["polkaLibrary.close"], perform: close))) {
            if !marking.on, panel != .sectionGuess {
                let open = panel == .structure || panel == .playNow
                Button(text["polkaPiece.structure"]) {
                    PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                    panel = open ? nil : .structure
                }
                .buttonStyle(.polka(.normal, place: .panel))
                .polkaSelected(open)
                .accessibilityIdentifier("ml-structure")
            }
        }
    }

    private var capsule: some View {
        HStack(spacing: PolkaSpace.xs) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.section, size: PolkaMeasure.iconMedium)
                Text(text["polkaPiece.sections"]).polkaText(PolkaType.label).lineLimit(1).fixedSize()
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.sm)
            .accessibilityHidden(true)
            PolkaCapsuleSteps(undo: .init(can: own.canUndo) { marking.step(redo: false) }, redo: .init(can: own.canRedo) { marking.step(redo: true) }, text: text)
            PolkaCapsuleButton(icon: .x, title: text["polkaPiece.sections.done.spoken"], action: marking.end).accessibilityIdentifier("ml-sections-done")
        }
        .padding(.horizontal, PolkaSpace.xs)
        .frame(height: PolkaSize.controlCompact)
        .background(PolkaColor.surface3, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.sections"])
        .accessibilityIdentifier("ml-sections-capsule")
    }
}

/// What of the whole piece follows it and the screen's open panel: «Сыграть сразу» and «Как устроена» (PolkaPlayNow, PolkaStructure), whose panels are closed with it.
struct PolkaWholeFollows: ViewModifier {
    let session: PolkaPieceSession
    /// The whole piece shows.
    let whole: Bool
    @Binding var open: PolkaOpenPanel

    func body(content: Content) -> some View {
        content
            .onChange(of: whole) { _, whole in
                session.offers.structure.whole(shows: whole)
                if !whole, open.kept?.isOfWhole == true { open.shown = nil }
            }
            .onChange(of: open.kept) { _, kept in
                session.offers.structure.panel(kept)
                session.offers.playNow.show(kept?.playNow)
            }
    }
}
