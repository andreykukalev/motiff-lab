import SwiftUI

/// «Подсказка пальцев» (canvas B-92, O-01; brief 4.10.22, 7.1 rule 19; kit rules, «Работа музыканта как опора»), opened
/// from «Помощь в чтении» for the chosen place: music-core's fingering for its notes, built around the digits the
/// musician wrote, which it never changes. With digits of their own in the place the first card shows them in their
/// hand and says «Ваши цифры не тронуты»; with none, no word is said about them. Then the ways that came out
/// differently, one chosen, each with its trade-off line; without phrases of the musician's own the way «По фразам»
/// is not offered and a grey line says so, with the way to mark one where the screen has it (`markPhrase`); «Что
/// выбрано и чем платите», the facts of the way chosen; «Закрепить свой палец», which lets a touch of a note and a
/// digit of the row under it (PolkaFingerDigits) pin a finger the rest is worked out again around; «Как подобрано», who chose the fingers for
/// which hand; and at the foot «Убрать» and «Оставить как свои». The suggested digits are drawn in the notes printed,
/// in the app's frame, only at the way's points, broken where the ways differ. Asked off the main thread as the panel
/// opens and as the place changes; closed, the suggestion goes. No row counts or rates anything.
struct PolkaFingeringPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var fingering: FingeringModel
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    /// Opens the way to mark a phrase (the pencil's boundary tool); nil where the screen has none yet.
    let markPhrase: (() -> Void)?
    @State private var basisShown = false

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void, markPhrase: (() -> Void)?) {
        self.session = session
        selection = session.score.selectionModel
        fingering = session.score.fingering.model
        self.layout = layout
        self.close = close
        self.resize = resize
        self.markPhrase = markPhrase
    }

    private var text: UIText { session.text }
    private var score: ScoreController { session.score }

    /// Why «Оставить как свои» cannot act: here the suggestion is only shown, or every digit shown is the musician's.
    private var keepWaits: String? {
        if let why = fingering.passage?.keeping.why { return text[why] }
        return fingering.keep(own: score.fingering.ownShown) == nil ? text["polkaPiece.fingers.keep.nothing"] : nil
    }

    var body: some View {
        let place = selection.selection
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.fingers"], icon: .hand,
                            place: place.map { session.panelPlace($0) }, text: text, close: close, resize: resize) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if place == nil {
                    PolkaMissingLine(words: text["polkaPiece.choosePlaceFirst"])
                } else if place?.noteIds.isEmpty == true {
                    PolkaMissingLine(words: text["polkaPiece.fingers.noNotes"])
                } else if let suggestion = fingering.suggestion {
                    content(suggestion)
                }
            }
            .accessibilityIdentifier("ml-fingers-panel")
        } footer: {
            if fingering.suggestion != nil { footer }
        }
        // The place's fingers change with the musician's own marks too: asked again by the controller (`ScoreFingering.choose(finger:)`).
        .task(id: place.map { [$0.onset, $0.end] }) { score.fingering.suggest() }
        .onDisappear { score.fingering.close() }
    }

    @ViewBuilder private func content(_ suggestion: FingeringModel.Suggestion) -> some View {
        let own = fingering.ownInPassage
        if !own.isEmpty { ownCard(own) }
        VStack(spacing: PolkaSpace.xs) {
            ForEach(suggestion.answer.strategies, id: \.strategy) { way in
                PolkaChoiceRow(title: wayName(way), detail: way.summary, chosen: suggestion.way?.strategy == way.strategy) {
                    score.fingering.choose(way: way.strategy)
                }
            }
        }
        if !suggestion.answer.ownPhrases { noPhrases }
        if let way = suggestion.way, !way.facts.isEmpty {
            PolkaMoreHeading(words: text["polkaPiece.fingers.cost"])
            PolkaCard {
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    ForEach(way.facts, id: \.id) { fact in
                        Text(fact.text).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        if !suggestion.answer.unfingered.isEmpty {
            PolkaMissingLine(words: text["polkaPiece.fingers.unfingered"])
        }
        PolkaCard {
            VStack(alignment: .leading, spacing: 0) {
                PolkaToggle(title: text["polkaPiece.fingers.pin"], detail: text["polkaPiece.fingers.pin.detail"],
                            isOn: Binding(get: { fingering.taking == .pinning }, set: { score.fingering.take($0 ? .pinning : nil) }))
                    .accessibilityIdentifier("ml-fingers-pin")
                if fingering.taking == .pinning {
                    PolkaFingerDigits(score: score, text: text).padding(.bottom, PolkaSpace.md)
                }
                PolkaRule(colour: PolkaColor.hair)
                basisRow(suggestion.answer)
            }
        }
    }

    /// O-01: the musician's digits of the place in their hand, and that they are not touched.
    private func ownCard(_ digits: [Int]) -> some View {
        PolkaCard {
            HStack(spacing: PolkaSpace.md) {
                Text(digits.prefix(Self.ownShown).map(String.init).joined(separator: " "))
                    .polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil).lineLimit(1)
                    .accessibilityHidden(true)
                Text(text["polkaPiece.fingers.ownKept"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityIdentifier("ml-fingers-own")
    }

    /// How many of the musician's digits the card shows as its sample (O-01 draws two).
    private static let ownShown = 2

    /// Without phrases of the musician's own: the grey line, and the way to mark one right under it.
    private var noPhrases: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            PolkaMissingLine(words: text["polkaPiece.noOwnPhrases"])
            if let markPhrase {
                Button(text["polkaPiece.fingers.markPhrase"], action: markPhrase)
                    .buttonStyle(.polka(.normal, place: .panel))
                    .accessibilityHint(text["polkaPiece.fingers.markPhrase.hint"])
                    .help(text["polkaPiece.fingers.markPhrase.hint"])
            }
        }
        .accessibilityIdentifier("ml-fingers-no-phrases")
    }

    /// «Как подобрано»: music-core's line of who chose the fingers for which hand, and that the hands are the app's
    /// guess where the score does not write them; folded, shown by a touch and read by VoiceOver with the row.
    private func basisRow(_ answer: FingeringAnswer) -> some View {
        let words = [answer.basis, answer.handsNote].compactMap { $0 }.joined(separator: " ")
        return VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Button { basisShown.toggle() } label: {
                HStack(spacing: PolkaSpace.md) {
                    Text(text["polkaPiece.fingers.basis"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    Spacer(minLength: 0)
                    PolkaIcon(basisShown ? .up : .down, size: PolkaMeasure.iconSmall).accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(text["polkaPiece.fingers.basis"] + ". " + words)
            .help(words)
            if basisShown { PolkaInfoText(detail: words) }
        }
    }

    private var footer: some View {
        HStack(spacing: PolkaSpace.sm) {
            Button(text["polkaPiece.fingers.remove"]) {
                score.fingering.close()
                close()
            }
            .buttonStyle(.polka(.normal, place: .panel))
            .accessibilityHint(text["polkaPiece.fingers.remove.hint"])
            .help(text["polkaPiece.fingers.remove.hint"])
            .accessibilityIdentifier("ml-fingers-remove")
            Button(text["polkaPiece.fingers.keep"]) {
                score.fingering.keep()
                close()
            }
            .buttonStyle(.polka(.main, place: .panel))
            .polkaUnavailable(keepWaits, hint: text["polkaPiece.fingers.keep.hint"])
            .help(keepWaits ?? text["polkaPiece.fingers.keep.hint"])
            .accessibilityIdentifier("ml-fingers-keep")
        }
    }

    /// A way's name with those that came out the same: «Меньше перемещений», «По позициям · По фразам».
    private func wayName(_ way: FingeringAnswer.Way) -> String {
        ([way.strategy] + way.same).map { text["polkaPiece.fingers.way.\($0)"] }.joined(separator: " · ")
    }
}

/// The line after «Оставить как свои», among the notes' notices: that the digits are the musician's now, with the way
/// back, for the notice's time (`FingeringModel.showKept`).
struct PolkaFingersKeptNotice: View {
    @ObservedObject var fingering: FingeringModel
    let score: ScoreController
    let text: UIText

    init(score: ScoreController, text: UIText) {
        fingering = score.fingering.model
        self.score = score
        self.text = text
    }

    var body: some View {
        if fingering.kept != nil {
            PolkaNotice(text: text["polkaPiece.fingers.kept"],
                        action: PolkaAction(title: text["polkaPiece.bringBack"], perform: score.fingering.undoKept))
        }
    }
}
