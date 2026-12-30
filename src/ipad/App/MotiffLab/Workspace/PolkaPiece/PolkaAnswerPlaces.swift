import SwiftUI

// Places in one of the app's own answers (canvas NT-13, B-07b): what is taken from the notes is blue and can be touched, to be
// heard or to be seen in the notes.

/// Bars with what is in them, a row each («2–4  Am → E → Am»): a touch lets hear them, once, the chosen place left as it is;
/// another while they sound stops them.
struct PolkaAnswerRows: View {
    /// Observed for the sound that may not be ready yet.
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var sound: PolkaHeardAlone<String>
    /// What sounds is named by it and the row.
    let id: String
    let rows: [AssistantAnswer.Row]
    /// The texts are chords, which are written larger.
    let chords: Bool

    var body: some View {
        ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
            let name = "\(id).\(index)", sounding = sound.sounding == name
            let bars = row.bars.address?.words(session.text) ?? ""
            Button { PolkaPieceAssistant(session).hear(name, row.bars, against: nil) } label: { face(row, sounding) }
                .buttonStyle(PolkaAnswerPlaceStyle(filled: true, radius: PolkaRadius.md))
                .polkaUnavailable(session.soundWaits)
                .accessibilityLabel(session.text.format("polkaPiece.assistant.listen", "\(bars): \(row.text.replacingOccurrences(of: " → ", with: ", "))"))
                .accessibilityValue(sounding ? session.text["polkaPiece.assistant.sounds"] : "")
        }
    }

    private func face(_ row: AssistantAnswer.Row, _ sounding: Bool) -> some View {
        HStack(spacing: PolkaSpace.md) {
            Text(row.bars.address?.text ?? "").polkaText(PolkaType.answerLead).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                .frame(minWidth: PolkaAssistantMeasure.moveBars, alignment: .leading)
            Text(row.text).polkaText(chords ? PolkaType.label.bolder.sized(PolkaAssistantMeasure.moveText) : PolkaType.label)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            PolkaIcon(sounding ? .pause : .play, size: PolkaMeasure.iconMedium)
        }
        .padding(.horizontal, PolkaAssistantMeasure.inset)
        .padding(.vertical, PolkaSpace.sm)
        .frame(minHeight: PolkaAssistantMeasure.move)
    }
}

/// Places side by side, a touch of which goes to it in the notes; all of them are ringed there.
struct PolkaAnswerPlaces: View {
    let session: PolkaPieceSession
    let places: [BarSpan]
    /// From a window back to the notes.
    @Environment(\.polkaPanelLeave) private var leave
    @Environment(\.dynamicTypeSize) private var size

    /// Three in a row; one under another in a large text.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: PolkaSpace.sm), count: size.isAccessibilitySize ? 1 : PolkaAssistantMeasure.placeColumns)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: PolkaSpace.sm) {
            ForEach(Array(places.enumerated()), id: \.offset) { _, place in
                Button {
                    PolkaPieceAssistant(session).show(place, among: places)
                    leave?()
                } label: {
                    Text(place.text).polkaText(PolkaType.label).lineLimit(1).minimumScaleFactor(PolkaBar.leastScale)
                        .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin)
                }
                .buttonStyle(PolkaAnswerPlaceStyle(filled: false, radius: PolkaRadius.sm))
                .accessibilityLabel(session.text.format("polkaPiece.assistant.goTo", place.words(session.text)))
            }
        }
    }
}

/// «Убрать ответ из нот», while the notes show the places of this answer.
struct PolkaAnswerUnmark: View {
    let session: PolkaPieceSession
    @ObservedObject var score: ScoreController
    let places: [BarSpan]

    init(session: PolkaPieceSession, places: [BarSpan]) {
        self.session = session
        score = session.score
        self.places = places
    }

    var body: some View {
        let assistant = PolkaPieceAssistant(session)
        if assistant.marks(places, in: score.ringed) {
            VStack(spacing: 0) {
                PolkaRule()
                PolkaAssistantActionButton(title: session.text["polkaPiece.assistant.unmark"], icon: .x) { assistant.clearShown() }
                    .accessibilityIdentifier("ml-assistant-unmark")
            }
        }
    }
}

/// What a finger touches in the app's own answer: in its colour (`app`), on its tint or in a frame.
private struct PolkaAnswerPlaceStyle: PolkaPressable {
    let filled: Bool
    let radius: CGFloat

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        return label
            .foregroundStyle(state.enabled ? PolkaColor.app : PolkaColor.nodata)
            .background(state.pressed ? PolkaColor.surfaceSelected : filled ? PolkaColor.appBg : PolkaColor.paper, in: shape)
            .overlay { if !filled { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) } }
            .polkaFocusRing(state.focused, cornerRadius: radius)
    }
}
