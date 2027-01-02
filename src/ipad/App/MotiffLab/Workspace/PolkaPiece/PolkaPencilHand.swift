import SwiftUI

/// What the pencil lays over the sheet's foot, on the notes and on a PDF's pages alike, in the frame's place for it (`PolkaPieceFrame.hand`): its
/// panel (PolkaFootPanel; canvas PS-05, ST-13) and its round sign with «назад» and «вперёд» over it, which are in the panel while that is open, and
/// beside the sign alone the one hint (ST-02, ST-17, ST-19). Whether the panel is open is PencilPanel's; the sign is there while a tool is in hand, and with
/// «Стилус сразу пишет» wherever the stylus writes.
struct PolkaPencilHand<Pen: PenHolder, Settings: View>: View {
    let text: UIText
    let tool: PolkaPencilTool?
    /// Observed for the colour in hand and whether the sheet is open for writing.
    @ObservedObject var pen: Pen
    @ObservedObject var panel: PencilPanel
    @ObservedObject var side: StylusSide
    @ObservedObject var hint: StylusHint
    @ObservedObject private var atOnce = StylusAtOnce.shared
    let steps: PolkaPencilSteps
    /// The panel's tools, for the one in hand.
    @ViewBuilder let tools: (PolkaPencilTool) -> Settings
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let open = panel.open && tool != nil
        ZStack(alignment: .bottom) {
            if let tool, open {
                PolkaFootPanel(sign: true, mirrored: side.onRight) { tools(tool) }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panel.height = $0 }
                    .transition(.opacity)
            }
            if tool != nil || atOnce.on && pen.penOn {
                PolkaFootSigns(mirrored: side.onRight) {
                    if !open {
                        if steps.redo.can { PolkaFootStep(icon: .redo, title: text["polkaPiece.stylus.forward"], action: steps.redo.act) }
                        if steps.undo.can { PolkaFootStep(icon: .undo, title: text["polkaPiece.stylus.back"], action: steps.undo.act) }
                    }
                    PolkaFootSign(icon: eraser ? .eraser : .pencil, colour: colour, title: text["polkaPiece.pencil.sign"], open: open, action: panel.signPressed)
                        .accessibilityIdentifier("ml-pencil-sign")
                        .overlay(alignment: side.onRight ? .trailing : .leading) { if !open { told.padding(side.onRight ? .trailing : .leading, PolkaStylusMeasure.hintEdge) } }
                }
            }
        }
        .animation(still ? nil : PolkaMotion.panelMove, value: open)
        .onChange(of: hint.shows) { _, way in say(way) }
    }

    private var eraser: Bool { tool.map { $0 == .draw(.eraser) } ?? (pen.pen.inHand == .eraser) }

    /// The colour the sign's dot shows: of what the stylus leaves; the phrases and the digits are the pencil's graphite (B-17, B-93).
    private var colour: Color? { tool == .boundary || tool == .fingers ? PolkaColor.pencil : penColour }

    private var penColour: Color? {
        switch pen.pen.inHand {
        case .pencil: Color(polka: InkPaint.pen(pen.pen.pencil.ink.rawValue))
        case .marker: Color(polka: InkPaint.marker(pen.pen.marker.ink.rawValue))
        case .fill: pen.pen.filling == .clear ? nil : Color(polka: pen.pen.fillInk.paint)
        case .eraser: nil
        }
    }

    private func words(_ way: StylusHint.Way) -> String { text["polkaPiece.stylus.hint.\(way.rawValue)"] }

    private func say(_ way: StylusHint.Way?) {
        if let way { AccessibilityNotification.Announcement(words(way)).post() }
    }

    @ViewBuilder private var told: some View {
        if let way = hint.shows {
            Text(words(way)).polkaText(PolkaType.tempoShare).foregroundStyle(PolkaColor.ink)
                .fixedSize()
                .padding(.horizontal, PolkaStylusMeasure.hintSide)
                .padding(.vertical, PolkaStylusMeasure.hintRise)
                .polkaStylusPlate(PolkaColor.raised, RoundedRectangle(cornerRadius: PolkaRadius.md), blur: PolkaStylusMeasure.paletteShadowBlur, drop: PolkaStylusMeasure.hintShadowDrop)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The same over the notes, with the phrases' tool and the fingers'.
struct PolkaPieceHand: View {
    let session: PolkaPieceSession
    @ObservedObject private var fingering: FingeringModel
    /// Observed for the pencil's drawing tools and their steps.
    @ObservedObject private var pen: PenModel
    /// Observed for the boundary tool (`PhraseSignsModel.tool`) and its steps.
    @ObservedObject private var signs: PhraseSignsModel
    @ObservedObject private var selection: SelectionModel
    /// The pencil taken with a tool, or put away (nil).
    private let choose: (PolkaPencilTool?) -> Void
    @Environment(\.polkaPanelsAway) private var away

    init(session: PolkaPieceSession, choose: @escaping (PolkaPencilTool?) -> Void) {
        self.session = session
        fingering = session.score.fingering.model
        pen = session.score.penModel
        signs = session.score.phraseSigns
        selection = session.score.selectionModel
        self.choose = choose
    }

    var body: some View {
        let stylus = session.score.stylus, taken = PolkaPencil(session), steps = self.steps(taken)
        PolkaPencilHand(text: session.text, tool: tool, pen: pen, panel: stylus.panel, side: stylus.side, hint: stylus.hint, steps: steps) { tool in
            tools(tool, taken, steps)
        }
    }

    private func tools(_ tool: PolkaPencilTool, _ taken: PolkaPencil, _ steps: PolkaPencilSteps) -> some View {
        let refused = session.score.penRefusal.map { session.text[$0] }
        let menu: (() -> Void)? = away ? { session.tools.panels.bringBack() } : nil
        return PolkaPencilTools(text: session.text, tools: PolkaPencilTool.onNotes, chosen: tool, refused: refused, choose: choose,
                                section: { taken.section() }, note: { taken.note() }, steps: steps, menu: menu) {
            settings(of: tool)
        }
    }

    @ViewBuilder private func settings(of tool: PolkaPencilTool) -> some View {
        if tool == .fingers {
            PolkaFingerDigits(score: session.score, text: session.text, inPanel: true)
                .background(alignment: .topLeading) { PolkaFingerNote(score: session.score, text: session.text) }
                .accessibilityElement(children: .contain)
                .accessibilityLabel(session.text["polkaPiece.fingers.tool"])
                .accessibilityIdentifier("ml-fingers-row")
        } else {
            PolkaPenSettings(text: session.text, pen: pen, of: tool == .boundary ? PenState.Hand.pencil : nil)
        }
    }

    private var tool: PolkaPencilTool? { PolkaPencil.tool(boundary: signs.tool, taking: fingering.taking, drawing: pen.drawing) }

    private func steps(_ taken: PolkaPencil) -> PolkaPencilSteps {
        let tool = tool ?? .draw(pen.pen.inHand)
        return PolkaPencilSteps(undo: .init(can: PolkaPencil.canUndo(tool, digits: fingering.digits.count, phraseSteps: selection.phraseSteps.canUndo, strokes: pen.canUndo)) { taken.undo(tool) },
                                redo: .init(can: PolkaPencil.canRedo(tool, phraseSteps: selection.phraseSteps.canRedo, strokes: pen.canRedo)) { taken.redo(tool) })
    }
}

/// The same over a PDF's pages; none over all of them at once.
struct PolkaPdfHand: View {
    let session: PolkaPdfSession
    @ObservedObject private var pen: PdfPen
    @ObservedObject private var contents: PolkaPdfContents
    @Environment(\.polkaPanelsAway) private var away

    init(session: PolkaPdfSession) {
        self.session = session
        pen = session.stylus.writes
        contents = session.contents
    }

    var body: some View {
        if !contents.open { hand(steps) }
    }

    private var steps: PolkaPencilSteps {
        let stylus = session.stylus
        return PolkaPencilSteps(undo: .init(can: pen.canUndo) { stylus.back() }, redo: .init(can: pen.canRedo) { stylus.forward() })
    }

    private func hand(_ steps: PolkaPencilSteps) -> some View {
        let stylus = session.stylus
        return PolkaPencilHand(text: session.text, tool: session.pencil, pen: pen, panel: stylus.panel, side: stylus.side, hint: stylus.hint, steps: steps) { tool in
            tools(tool, steps)
        }
    }

    private func tools(_ tool: PolkaPencilTool, _ steps: PolkaPencilSteps) -> some View {
        let menu: (() -> Void)? = away ? { session.panels.bringBack() } : nil
        return PolkaPencilTools(text: session.text, tools: PolkaPencilTool.onPages, chosen: tool, choose: { session.take($0) }, steps: steps, menu: menu) {
            PolkaPenSettings(text: session.text, pen: pen)
        }
    }
}
