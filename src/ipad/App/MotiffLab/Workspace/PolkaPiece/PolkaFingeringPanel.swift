import SwiftUI

/// «Пальцы» of «Помощь в чтении» (canvas IN-29, IN-30; brief 4.10.22), opened by the panel's segments for the chosen place:
/// «Показывать в нотах» draws music-core's fingering for its notes, printed, only at the points of the way chosen and around the
/// digits the musician wrote, which it never changes; under it the ways to choose from, one where both draw the same. A touch
/// of a note in the notes opens the 1–5 row here (PolkaFingerDigits): the digit is the musician's own, in pencil, and the
/// suggested ones fit it. The digits follow the place and stay in the notes as the panel closes (`ScoreFingering`).
struct PolkaFingeringPanel: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var fingering: FingeringModel
    @ObservedObject var reading: ReadingHelpModel
    /// The musician's own digits, which the marks have.
    @ObservedObject var marks: MarksModel
    let layout: PolkaPiecePanelLayout
    let helps: PolkaHelpSegments
    let close: () -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, helps: PolkaHelpSegments, close: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        fingering = session.score.fingering.model
        reading = session.score.reading.model
        marks = session.score.marksModel
        self.layout = layout
        self.helps = helps
        self.close = close
    }

    private var text: UIText { session.text }
    private var score: ScoreController { session.score }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.reading"], icon: .read, row: helps, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if selection.selection == nil {
                    PolkaNoPlaceLine(session: session)
                } else if selection.selection?.noteIds.isEmpty == true {
                    PolkaMissingLine(words: text["polkaPiece.fingers.noNotes"])
                } else {
                    PolkaCard {
                        PolkaToggle(title: text["polkaPiece.fingers.show"], detail: text["polkaPiece.fingers.show.detail"],
                                    isOn: Binding(get: { reading.fingersOn }, set: { score.reading.showFingers($0) }))
                            .accessibilityIdentifier("ml-fingers-show")
                    }
                    ways
                    ownDigit
                }
            }
            .accessibilityIdentifier("ml-fingers-panel")
        } footer: {
            EmptyView()
        }
        .onAppear { score.reading.turn(to: .fingers) }
    }

    /// The ways in one card, one under another, the one chosen on its own ground; one alone is no choice.
    @ViewBuilder private var ways: some View {
        let own = score.fingering.ownShown, ways = fingering.ways(own: own), shown = fingering.way(own: own)?.strategy
        if !ways.isEmpty {
            PolkaMoreHeading(words: text[ways.count == 1 ? "polkaPiece.fingers.ways.1" : "polkaPiece.fingers.ways.2"])
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
            VStack(spacing: 0) {
                ForEach(ways, id: \.strategy) { way in
                    if way.strategy != ways.first?.strategy { PolkaRule() }
                    if ways.count == 1 {
                        Text(name(way)).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, PolkaSpace.lg).padding(.vertical, PolkaSpace.sm)
                            .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
                    } else {
                        PolkaChoiceRow(title: name(way), chosen: way.strategy == shown, action: { score.fingering.choose(way: way.strategy) }, framed: false)
                            .background(way.strategy == shown ? PolkaColor.surfaceSelected : PolkaColor.paper)
                            .accessibilityIdentifier("ml-fingers-way-\(way.strategy)")
                    }
                }
            }
            .background(PolkaColor.paper)
            .clipShape(shape)
            .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
        }
        if fingering.suggestion?.unfingered.isEmpty == false {
            PolkaMissingLine(words: text["polkaPiece.fingers.unfingered"])
        }
    }

    /// That a touch of a note sets the musician's own digit, or why none is set here; once a note is touched, the row of digits.
    @ViewBuilder private var ownDigit: some View {
        let why = score.fingering.keeping.why
        Text(text[why ?? "polkaPiece.fingers.touch"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, PolkaSpace.sm)
            .background(alignment: .topLeading) { if why == nil { PolkaFingerNote(score: score, text: text) } }
        if fingering.taking == .panel, fingering.picked != nil {
            PolkaCard { PolkaFingerDigits(score: score, text: text) }
        }
    }

    private func name(_ way: FingeringAnswer.Way) -> String { text["polkaPiece.fingers.way.\(way.strategy)"] }
}
