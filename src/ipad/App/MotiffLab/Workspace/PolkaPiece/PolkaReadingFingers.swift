import SwiftUI

/// «Пальцы» of «Помощь в чтении» (canvas IN-29, IN-30; brief 4.10.22, 7.1 rule 19): music-core's fingering for the chosen
/// place, built around the digits the musician wrote, which it never changes. «Показывать подсказку» draws its digits in the
/// notes, printed in the app's colour, only at the points of the way chosen; under it the ways that came out differently, each
/// with its line. «Сделать моими» says before the touch what it changes, and after it stands «N цифр стали вашими» with
/// «Вернуть» in its place: the panel stays. One digit alone: a touch of it in the notes opens the 1–5 row here
/// (PolkaFingerDigits). «Как подобрано» unfolds who chose the fingers for which hand and, without phrases of the musician's
/// own, why the way «По фразам» is not there, with the way to mark one. The suggestion is asked off the main thread as the
/// section opens and as the place changes (`ScoreFingering`), and stays in the notes as the panel closes.
struct PolkaReadingFingers: View {
    let session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var fingering: FingeringModel
    /// The musician's own digits, which the marks have.
    @ObservedObject var marks: MarksModel
    /// Opens the pencil with its boundary tool: the way to mark a phrase.
    let markPhrase: () -> Void
    /// Brings the panel back over the notes from behind them.
    let show: () -> Void

    init(session: PolkaPieceSession, markPhrase: @escaping () -> Void, show: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        fingering = session.score.fingering.model
        marks = session.score.marksModel
        self.markPhrase = markPhrase
        self.show = show
    }

    private var text: UIText { session.text }
    private var score: ScoreController { session.score }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if selection.selection == nil {
                PolkaNoPlaceLine(session: session)
            } else if selection.selection?.noteIds.isEmpty == true {
                PolkaMissingLine(words: text["polkaPiece.fingers.noNotes"])
            } else {
                PolkaCard(row: true) {
                    PolkaToggle(title: text["polkaPiece.fingers.show"], detail: text["polkaPiece.fingers.show.detail"],
                                isOn: Binding(get: { fingering.hintOn }, set: { score.fingering.show(hint: $0) }), framed: true)
                }
                .accessibilityIdentifier("ml-fingers-show")
                if let suggestion = fingering.suggestion { content(suggestion) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-fingers-panel")
        .onAppear { score.fingering.show(panel: true) }
        .onDisappear { score.fingering.show(panel: false) }
        // Its digits are here: a digit touched in the notes the window was left for brings it back (E-polka-panel-8).
        .onChange(of: fingering.picked?.noteId) { _, note in if note != nil, fingering.taking == .hint { show() } }
    }

    @ViewBuilder private func content(_ suggestion: FingeringModel.Suggestion) -> some View {
        PolkaPanelHeading(title: text["polkaPiece.fingers.ways.\(suggestion.answer.strategies.count)"])
        ways(suggestion)
        if !suggestion.answer.unfingered.isEmpty {
            PolkaMissingLine(words: text["polkaPiece.fingers.unfingered"])
        }
        PolkaFingersMine(score: score, fingering: fingering, text: text)
        oneDigit
        PolkaFingersBasis(answer: suggestion.answer, markPhrase: markPhrase, text: text)
    }

    /// The ways in one card, one under another, the one chosen on its own ground.
    private func ways(_ suggestion: FingeringModel.Suggestion) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        return VStack(spacing: 0) {
            ForEach(suggestion.answer.strategies, id: \.strategy) { way in
                let chosen = suggestion.way?.strategy == way.strategy
                if way.strategy != suggestion.answer.strategies.first?.strategy { PolkaRule() }
                PolkaChoiceRow(title: wayName(way), detail: way.summary, chosen: chosen, action: { score.fingering.choose(way: way.strategy) },
                               framed: false)
                    .background(chosen ? PolkaColor.surfaceSelected : PolkaColor.paper)
                    .accessibilityLabel(wayName(way) + ", " + way.summarySpoken)
            }
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
    }

    /// «Нужна одна цифра? Коснитесь её в нотах.», or with only the musician's own there that theirs can be replaced; once one
    /// is touched, the row of digits. Neither where no digit takes a touch (another key, a draft, the pencil's own tool on).
    @ViewBuilder private var oneDigit: some View {
        let own = score.fingering.ownShown
        if !fingering.tappable(own: own, ownEditable: score.fingering.keeping == .keeps).isEmpty {
            Text(text[fingering.shown(own: own).isEmpty ? "polkaPiece.fingers.one.own" : "polkaPiece.fingers.one"])
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, PolkaSpace.xs)
                .background(alignment: .topLeading) { PolkaFingerNote(score: score, text: text) }
        }
        if fingering.taking == .hint, fingering.picked != nil {
            PolkaCard(row: true) { PolkaFingerDigits(score: score, text: text) }
        }
    }

    /// A way's name with those that came out the same: «Меньше перемещений», «По позициям · По фразам».
    private func wayName(_ way: FingeringAnswer.Way) -> String {
        ([way.strategy] + way.same).map { text["polkaPiece.fingers.way.\($0)"] }.joined(separator: " · ")
    }
}

/// «Сделать моими» with what it changes on its second line («14 синих станут карандашом, ваши 3 останутся»), or why it
/// cannot; once made, and while no digit shown is left to make the musician's, «14 цифр стали вашими» with «Вернуть» in its
/// place (IN-30).
private struct PolkaFingersMine: View {
    let score: ScoreController
    @ObservedObject var fingering: FingeringModel
    let text: UIText

    var body: some View {
        let change = fingering.keep(own: score.fingering.ownShown)
        if let kept = fingering.kept, change == nil {
            made(kept)
        } else {
            let waits = change == nil ? why : nil
            Button { score.fingering.keep() } label: {
                VStack(spacing: PolkaSpace.xs) {
                    Text(text["polkaPiece.fingers.make"])
                    Text(waits ?? cost(change)).polkaText(PolkaType.caption)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, PolkaSpace.sm)
            }
            .buttonStyle(.polka(.main))
            .polkaUnavailable(waits)
            .accessibilityIdentifier("ml-fingers-make")
        }
    }

    /// Why nothing can be made the musician's: here the suggestion is only shown, it is off, or every digit of it is theirs.
    private var why: String {
        if let why = fingering.passage?.keeping.why { return text[why] }
        return text[fingering.hintOn ? "polkaPiece.fingers.make.nothing" : "polkaPiece.fingers.make.off"]
    }

    private func cost(_ change: FingerChange?) -> String {
        let blue = text.count("polkaPiece.fingers.make.blue", change?.notes.count ?? 0)
        let own = fingering.ownCount(score.fingering.ownShown)
        return own == 0 ? blue : blue + ", " + text.count("polkaPiece.fingers.make.own", own)
    }

    private func made(_ kept: FingerChange) -> some View {
        let words = text.count("polkaPiece.fingers.made", kept.notes.count)
        return PolkaCard(row: true) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.check).accessibilityHidden(true)
                Text(words).polkaText(PolkaType.label).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button { score.fingering.undoKept() } label: {
                    HStack(spacing: PolkaSpace.xs) {
                        PolkaIcon(.undo, size: PolkaMeasure.iconSmall).accessibilityHidden(true)
                        Text(text["polkaPiece.bringBack"]).lineLimit(1)
                    }
                }
                .buttonStyle(.polka(.normal, place: .panel))
                .accessibilityHint(text["polkaPiece.fingers.made.back"])
                .help(text["polkaPiece.fingers.made.back"])
                .accessibilityIdentifier("ml-fingers-back")
            }
            .foregroundStyle(PolkaColor.ink)
        }
        .onAppear { UIAccessibility.post(notification: .announcement, argument: words) }
    }
}

/// «Как подобрано»: music-core's line of who chose the fingers for which hand, and that the hands are the app's guess where
/// the score does not write them; without phrases of the musician's own also why the way «По фразам» is not there, with the way
/// to mark one. Folded, unfolded by a touch; VoiceOver hears the words with the row.
private struct PolkaFingersBasis: View {
    let answer: FingeringAnswer
    let markPhrase: () -> Void
    let text: UIText
    @State private var shown = false

    var body: some View {
        let words = [answer.basis, answer.handsNote].compactMap { $0 }.joined(separator: " ")
        PolkaCard(row: true) {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                Button { shown.toggle() } label: {
                    HStack(spacing: PolkaSpace.md) {
                        PolkaIcon(.info).accessibilityHidden(true)
                        Text(text["polkaPiece.fingers.basis"]).polkaText(PolkaType.label)
                        Spacer(minLength: 0)
                        PolkaIcon(shown ? .up : .down, size: PolkaMeasure.iconSmall).accessibilityHidden(true)
                    }
                    .foregroundStyle(PolkaColor.ink)
                    .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
                .accessibilityLabel(text["polkaPiece.fingers.basis"] + ". " + words)
                .help(words)
                .accessibilityIdentifier("ml-fingers-basis")
                if shown {
                    PolkaInfoText(detail: words)
                    if !answer.ownPhrases {
                        PolkaMissingLine(words: text["polkaPiece.noOwnPhrases"],
                                         action: PolkaAction(title: text["polkaPiece.fingers.markPhrase"], perform: markPhrase),
                                         hint: text["polkaPiece.fingers.markPhrase.hint"])
                            .accessibilityIdentifier("ml-fingers-no-phrases")
                    }
                }
            }
        }
    }
}
