import SwiftUI

/// «Пальцы» of «Помощь в чтении», «Подсказка пальцев» (canvas B-92, O-01; brief 4.10.22, 7.1 rule 19; kit rules, «Работа музыканта как опора»), opened
/// by the panel's segments for the chosen place: music-core's fingering for its notes, built around the digits the
/// musician wrote, which it never changes. With digits of their own in the place the first card shows them in their
/// hand and says «Ваши цифры не тронуты»; with none, no word is said about them. Then the ways that came out
/// differently, one chosen, each with its trade-off line; without phrases of the musician's own the way «По фразам»
/// is not offered and a grey line says so, with the way to mark one where the screen has it (`markPhrase`); «Что
/// выбрано и чем платите», the facts of the way chosen; «Закрепить свой палец», which lets a touch of a note and a
/// digit of the row under it (PolkaFingerDigits) pin a finger the rest is worked out again around; «Как подобрано», who chose the fingers for
/// which hand; and at the foot «Убрать», then «Показать в нотах» in its place, and «Оставить как свои»: neither closes the panel. The suggested digits are drawn in the notes printed,
/// in the app's frame, only at the way's points, broken where the ways differ. Asked off the main thread as the panel
/// opens and as the place changes; the suggestion stays through the other tools and goes as they are closed (PolkaToolsGoOn). No row counts or rates anything.
struct PolkaFingeringPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var fingering: FingeringModel
    let layout: PolkaPiecePanelLayout
    let helps: PolkaHelpSegments
    let close: () -> Void
    /// Opens the way to mark a phrase (the pencil's boundary tool); nil where the screen has none yet.
    let markPhrase: (() -> Void)?
    @PolkaLeftOpen("basis") private var basisShown
    /// «Убрать» took the suggested digits out of the notes: they stay out until «Показать в нотах» in its place (E-polka-panel-23).
    @PolkaLeftOpen("removed") private var removed

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, helps: PolkaHelpSegments, close: @escaping () -> Void, markPhrase: (() -> Void)?) {
        self.session = session
        selection = session.score.selectionModel
        fingering = session.score.fingering.model
        self.layout = layout
        self.helps = helps
        self.close = close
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
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.reading"], icon: .read, row: helps, text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if place == nil {
                    PolkaNoPlaceLine(session: session)
                } else if place?.noteIds.isEmpty == true {
                    PolkaMissingLine(words: text["polkaPiece.fingers.noNotes"])
                } else if let suggestion = fingering.suggestion {
                    content(suggestion)
                }
            }
            .accessibilityIdentifier("ml-fingers-panel")
        } footer: {
            if place?.noteIds.isEmpty == false { footer }
        }
        // The place's fingers change with the musician's own marks too: asked again by the controller (`ScoreFingering.choose(finger:)`).
        .onAppear { score.reading.turn(to: .fingers) }
        .task(id: place.map { [$0.onset, $0.end] }) { if !removed { score.fingering.suggest() } }
    }

    @ViewBuilder private func content(_ suggestion: FingeringModel.Suggestion) -> some View {
        let own = fingering.ownInPassage
        if !own.isEmpty { ownCard(own) }
        VStack(spacing: PolkaSpace.xs) {
            ForEach(suggestion.answer.strategies, id: \.strategy) { way in
                PolkaChoiceRow(title: wayName(way), detail: way.summary, chosen: suggestion.way?.strategy == way.strategy) {
                    score.fingering.choose(way: way.strategy)
                }
                .accessibilityLabel(wayName(way) + ", " + way.summarySpoken)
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
                            .accessibilityLabel(fact.spoken ?? fact.text)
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
                    .polkaText(PolkaType.handDigit).foregroundStyle(PolkaColor.pencil).lineLimit(1)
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
        PolkaMissingLine(words: text["polkaPiece.noOwnPhrases"],
                         action: markPhrase.map { PolkaAction(title: text["polkaPiece.fingers.markPhrase"], perform: $0) },
                         hint: text["polkaPiece.fingers.markPhrase.hint"])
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

    @ViewBuilder private var footer: some View {
        if removed {
            Button(text["polkaPiece.fingers.show"]) {
                removed = false
                score.fingering.suggest()
            }
            .buttonStyle(.polka(.normal, place: .panel))
            .accessibilityIdentifier("ml-fingers-show")
        } else if fingering.suggestion != nil {
            HStack(spacing: PolkaSpace.sm) {
                Button(text["polkaPiece.fingers.remove"]) {
                    removed = true
                    score.fingering.close()
                }
                .buttonStyle(.polka(.normal, place: .panel))
                .accessibilityHint(text["polkaPiece.fingers.remove.hint"])
                .help(text["polkaPiece.fingers.remove.hint"])
                .accessibilityIdentifier("ml-fingers-remove")
                Button(text["polkaPiece.fingers.keep"], action: score.fingering.keep)
                    .buttonStyle(.polka(.main, place: .panel))
                    .polkaUnavailable(keepWaits, hint: text["polkaPiece.fingers.keep.hint"])
                    .help(keepWaits ?? text["polkaPiece.fingers.keep.hint"])
                    .accessibilityIdentifier("ml-fingers-keep")
            }
        }
    }

    /// A way's name with those that came out the same: «Меньше перемещений», «По позициям · По фразам».
    private func wayName(_ way: FingeringAnswer.Way) -> String {
        ([way.strategy] + way.same).map { text["polkaPiece.fingers.way.\($0)"] }.joined(separator: " · ")
    }
}
