import SwiftUI

/// What stands on the clean paper beside the notes or a PDF's pages for the stylus, with the panels and without them (kit rules, «Стилус без
/// панелей»; canvas ST-02, ST-03, ST-16, ST-19, ST-20): «назад», «вперёд» over it and the sign of the eraser under it, for as long
/// as the eraser is in hand. Small circles on the margin opposite the writing hand, in the light theme as the page is; when they come
/// and where they stand is StylusMargin's, what they do SheetStylus's. Where the pencil's capsule is seen its buttons do the same, and
/// «назад» and «вперёд» stay away.
struct PolkaStylusMargin<Pen: PenHolder, Stylus: SheetStylus>: View {
    let text: UIText
    let stylus: Stylus
    @ObservedObject var margin: StylusMargin
    /// Observed for the steps there are, the tool in hand and whether the sheet is open for writing.
    @ObservedObject var pen: Pen
    /// Observed for whether the capsule is seen in the top bar.
    @ObservedObject var panels: PolkaPanelsAway

    var body: some View {
        GeometryReader { proxy in
            let sheet = StylusMargin.Sheet(size: proxy.size, middle: middle(in: proxy))
            ZStack {
                if pen.penOn {
                    if shows, pen.canRedo {
                        button(.redo, "polkaPiece.stylus.forward", on: sheet, below: -1) { stylus.forward() }
                    }
                    if shows, pen.canUndo {
                        button(.undo, "polkaPiece.stylus.back", on: sheet, below: 0) { stylus.back() }
                    }
                    if pen.drawing == .eraser, Stylus.used {
                        button(.eraser, "polkaPiece.stylus.eraser", on: sheet, below: 1) { stylus.leaveEraser() }
                    }
                }
            }
            .onChange(of: sheet, initial: true) { _, sheet in margin.lies(on: sheet) }
        }
        .polkaCatches(overNotes: true)
        .polkaOnPage()
    }

    private var shows: Bool { margin.shows && (!pen.fingerOn || panels.away) }

    /// The kit's part of the screen's height, in the sheet's view.
    private func middle(in proxy: GeometryProxy) -> CGFloat {
        let screen = stylus.ink?.host?.window?.bounds.height ?? proxy.size.height
        return screen * PolkaStylusMeasure.backHeight - proxy.frame(in: .global).minY
    }

    /// One of the three, `below` places under «назад».
    private func button(_ icon: PolkaIconName, _ label: String, on sheet: StylusMargin.Sheet, below: CGFloat,
                        act: @escaping () -> Void) -> some View {
        let eraser = icon == .eraser
        return Button(action: act) {
            PolkaIcon(icon, size: PolkaStylusMeasure.backIcon)
                .foregroundStyle(eraser ? PolkaColor.ink : PolkaColor.pencil)
                .frame(width: PolkaStylusMeasure.back, height: PolkaStylusMeasure.back)
                .background(PolkaColor.raised, in: Circle())
                .overlay {
                    Circle().strokeBorder(eraser ? PolkaColor.edge : PolkaColor.controlBorder,
                                          lineWidth: eraser ? PolkaStylusMeasure.eraserBorder : PolkaSize.lineWidth)
                }
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
        .accessibilityLabel(text[label])
        .position(margin.place(below, on: sheet))
    }
}
