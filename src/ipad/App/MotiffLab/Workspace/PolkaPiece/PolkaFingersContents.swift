import SwiftUI

/// «Пальцы» of «Помощь в чтении» (canvas IN-29, IN-30; brief 4.10.22), for the chosen place:
/// «Показывать в нотах» draws music-core's fingering for its notes, printed, only at the points of the way chosen and around the
/// digits the musician wrote, which it never changes; under it the ways to choose from, one where both draw the same. A touch
/// of a note in the notes opens the 1–5 row here (PolkaFingerDigits): the digit is the musician's own, in pencil, and the
/// suggested ones fit it. Where a try stands in the place there are neither (PolkaTryStandsLine). The digits follow the place and stay in the notes as the panel closes (`ScoreFingering`).
struct PolkaFingersHelp: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var fingering: FingeringModel
    @ObservedObject var reading: ReadingHelpModel
    /// The musician's own digits, which the marks have.
    @ObservedObject var marks: MarksModel
    @ObservedObject var standing: PolkaStandingTries
    /// Of the panel the card scrolls in: a note touched brings the row of digits into view.
    let scroll: ScrollViewProxy
    private static let digits = "the digits"

    init(session: PolkaPieceSession, scroll: ScrollViewProxy) {
        self.session = session
        selection = session.score.selectionModel
        fingering = session.score.fingering.model
        reading = session.score.reading.model
        marks = session.score.marksModel
        standing = session.tools.drafts.standing
        self.scroll = scroll
    }

    private var text: UIText { session.text }
    private var score: ScoreController { session.score }

    var body: some View {
        if selection.selection == nil {
            PolkaNoPlaceLine(session: session).polkaToolRow()
        } else if let place = selection.selection, let tried = standing.over(place.onset..<place.end) {
            PolkaTryStandsLine(standing: standing, one: tried, text: text).polkaToolRow()
        } else {
            PolkaToggle(title: text["polkaPiece.fingers.show"], detail: text["polkaPiece.fingers.show.detail"],
                        isOn: Binding(get: { reading.fingersOn }, set: { score.reading.showFingers($0) }))
                .accessibilityIdentifier("ml-fingers-show")
                .polkaToolRow()
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                ways
                ownDigit
            }
            .padding(.vertical, PolkaSpace.xs)
            .polkaToolRow()
            // Once the row stands.
            .onChange(of: fingering.picked?.noteId) { _, note in
                if note != nil, fingering.taking == .panel { Task { scroll.scrollTo(Self.digits) } }
            }
        }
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
            PolkaFingerDigits(score: score, text: text).id(Self.digits)
        }
    }

    private func name(_ way: FingeringAnswer.Way) -> String { text["polkaPiece.fingers.way.\(way.strategy)"] }
}
