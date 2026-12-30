import SwiftUI

/// What stands on the clean paper beside the notes for the stylus, with the panels and without them (kit rules, «Стилус без
/// панелей»; canvas ST-02, ST-03, ST-16, ST-19, ST-20): «назад», «вперёд» over it and the sign of the eraser under it, for as long
/// as the eraser is in hand. Small circles on the margin opposite the writing hand, in the light theme as the page is; when they come
/// and where they stand is StylusMargin's, what they do ScoreStylus's.
struct PolkaStylusMargin: View {
    let session: PolkaPieceSession
    @ObservedObject var margin: StylusMargin
    /// Observed for the steps there are, the tool in hand and whether the notes are open for writing.
    @ObservedObject var pen: PenModel
    private var stylus: ScoreStylus { session.score.stylus }

    init(session: PolkaPieceSession) {
        self.session = session
        margin = session.score.stylus.margin
        pen = session.score.penModel
    }

    var body: some View {
        GeometryReader { proxy in
            let sheet = StylusMargin.Sheet(size: proxy.size, middle: middle(in: proxy))
            ZStack {
                if pen.penOn {
                    if margin.shows, pen.canRedo {
                        button(.redo, "polkaPiece.stylus.forward", on: sheet, below: -1) { stylus.forward() }
                    }
                    if margin.shows, pen.canUndo {
                        button(.undo, "polkaPiece.stylus.back", on: sheet, below: 0) { stylus.back() }
                    }
                    if pen.tool == .eraser {
                        button(.eraser, "polkaPiece.stylus.eraser", on: sheet, below: 1) { stylus.leaveEraser() }
                    }
                }
            }
            .onChange(of: sheet, initial: true) { _, sheet in margin.lies(on: sheet) }
        }
        .onReceive(session.$playing.dropFirst()) { if $0 { stylus.soundStarts() } }
        .polkaCatches(overNotes: true)
        .polkaOnPage()
    }

    /// The kit's part of the screen's height, in the notes' view.
    private func middle(in proxy: GeometryProxy) -> CGFloat {
        let screen = session.score.webView.window?.bounds.height ?? proxy.size.height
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
                .background(PolkaColor.paper, in: Circle())
                .overlay {
                    Circle().strokeBorder(eraser ? PolkaColor.edge : PolkaColor.controlBorder,
                                          lineWidth: eraser ? PolkaStylusMeasure.eraserBorder : PolkaSize.lineWidth)
                }
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
        .accessibilityLabel(session.text[label])
        .position(margin.place(below, on: sheet))
    }
}
