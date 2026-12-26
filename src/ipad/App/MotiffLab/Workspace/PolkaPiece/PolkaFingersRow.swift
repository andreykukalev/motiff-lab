import SwiftUI

/// The fingers' row over the screen's foot, in the strip's place (canvas B-93; brief 4.10.23), while the pencil's tool
/// «пальцы» is on, for the musician's own digits: a touch of a note rings it; then 1 to 5 writes its finger and «Убрать
/// цифру» takes it away (PolkaFingerDigits); and «Показывать свои», the layer of the musician's digits among their
/// marks. The tool is the pencil's: its capsule in the top bar has «Отменить», which takes the last digit back, and
/// «Готово», which puts it away (PolkaPencilCapsule), so the row has neither. The digits are a layer
/// over the notes, drawn in the musician's hand, apart from anything written with the pen, which stays a drawing (the
/// hint's words, folded into the row's (i)). Each change is one step of the pencil's history. Nothing counts the digits.
struct PolkaFingersRow: View {
    @ObservedObject var marks: MarksModel
    let score: ScoreController
    let text: UIText
    @State private var hintShown = false

    init(score: ScoreController, text: UIText) {
        marks = score.marksModel
        self.score = score
        self.text = text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.md) {
                    PolkaFingerDigits(score: score, text: text)
                    rest
                }
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    PolkaFingerDigits(score: score, text: text)
                    HStack(spacing: PolkaSpace.md) { rest }
                }
            }
            .background(alignment: .topLeading) { PolkaFingerNote(score: score, text: text) }
            if hintShown { PolkaInfoText(detail: text["polkaPiece.fingers.row.hint"]) }
        }
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PolkaColor.paper)
        .overlay(alignment: .top) { Rectangle().fill(PolkaColor.hair).frame(height: PolkaSize.lineWidth) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.fingers.tool"])
        .accessibilityIdentifier("ml-fingers-row")
    }

    @ViewBuilder private var rest: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaSwitch(isOn: Binding(get: { marks.fingeringShown }, set: { marks.showFingering($0) }),
                        name: text["polkaPiece.fingers.row.showOwn"], hint: nil)
                .fixedSize()
                .polkaSwitchFrame()
            Text(text["polkaPiece.fingers.row.showOwn"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
        Spacer(minLength: 0)
        PolkaInfoButton(detail: text["polkaPiece.fingers.row.hint"], shown: $hintShown)
    }
}

/// 1 to 5 and «Убрать цифру» for the note picked (B-93), in the fingers' row and, once a digit in the
/// notes is touched, in «Пальцы» of «Помощь в чтении» (PolkaReadingFingers): the finger the note has now is the chosen one; until a note is picked, and where
/// the musician's fingers cannot be set, they cannot act and say why. On two lines where one is too narrow.
struct PolkaFingerDigits: View {
    @ObservedObject var fingering: FingeringModel
    let score: ScoreController
    let text: UIText

    init(score: ScoreController, text: UIText) {
        fingering = score.fingering.model
        self.score = score
        self.text = text
    }

    /// Why a digit cannot be chosen: here the musician's fingers cannot be set, or no note is picked.
    private var waits: String? {
        if let why = score.fingering.keeping.why { return text[why] }
        return fingering.picked == nil ? text["polkaPiece.fingers.row.pickFirst"] : nil
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) {
                digits
                remove
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                digits
                remove
            }
        }
    }

    private var digits: some View {
        HStack(spacing: PolkaSpace.sm) {
            ForEach(Array(FingeringModel.fingers), id: \.self) { finger in
                let chosen = fingering.picked?.finger == finger
                Button(String(finger)) { score.fingering.choose(finger: finger) }
                    .buttonStyle(.polka(chosen ? .main : .normal, place: .panel))
                    .polkaSelected(chosen)
                    .polkaUnavailable(waits)
                    .accessibilityLabel(text.format("polkaPiece.fingers.row.digit", String(finger)))
                    .help(waits ?? text.format("polkaPiece.fingers.row.digit", String(finger)))
                    .accessibilityIdentifier("ml-finger-\(finger)")
            }
        }
    }

    private var remove: some View {
        Button { score.fingering.choose(finger: nil) } label: {
            HStack(spacing: PolkaSpace.xs) {
                PolkaIcon(.x, size: PolkaMeasure.iconSmall).accessibilityHidden(true)
                Text(text["polkaPiece.fingers.row.remove"]).lineLimit(1)
            }
        }
        .buttonStyle(.polka(.normal, place: .panel))
        .polkaUnavailable(fingering.picked?.removable == true ? nil : text["polkaPiece.fingers.row.nothingToRemove"])
        .accessibilityIdentifier("ml-finger-remove")
    }
}

/// VoiceOver's one element for choosing the note without a touch of the sheet (kit: no action is a gesture alone;
/// review of #1081): «Нота», a swipe up or down goes to the next or the previous note that takes a digit, from the chosen
/// place's start; its value is the note picked, where it stands and its finger. The digit is then one of the buttons
/// after it (PolkaFingerDigits). Nothing of it is seen, and it takes no touch.
struct PolkaFingerNote: View {
    @ObservedObject var fingering: FingeringModel
    let score: ScoreController
    let text: UIText

    init(score: ScoreController, text: UIText) {
        fingering = score.fingering.model
        self.score = score
        self.text = text
    }

    var body: some View {
        Color.clear
            .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text["polkaPiece.fingers.note"])
            .accessibilityValue(PolkaFingerNoteWords.value(score.fingering.notes.note(fingering.picked?.noteId), finger: fingering.picked?.finger,
                                                           beats: score.phraseSigns.barBeats, text: text))
            .accessibilityHint(text["polkaPiece.fingers.note.hint"])
            .accessibilityAdjustableAction { direction in score.fingering.stepNote(forward: direction == .increment) }
            .accessibilitySortPriority(1)
            .accessibilityIdentifier("ml-finger-note")
    }
}

/// What VoiceOver's element «Нота» says of the note picked: its name as music-core spells it, where it stands («такт
/// 3, доля 2») and its finger where it has one; with none picked, that none is.
enum PolkaFingerNoteWords {
    static func value(_ note: FingerNotes.Note?, finger: Int?, beats: BarBeats, text: UIText) -> String {
        guard let note else { return text["polkaPiece.fingers.note.none"] }
        let parts = [note.name, beats.at(note.onset)?.words(text), finger.map { text.format("polkaPiece.fingers.row.digit", String($0)) }]
        return parts.compactMap { $0 }.joined(separator: ", ")
    }
}

/// The screen's foot over the shelf: the whole-piece strip, or the fingers' row while the pencil's tool «пальцы» is on
/// (B-93: the row stands where the strip does); and what is told on the strip's line, or over the
/// fingers' row (PolkaPieceLine).
struct PolkaPieceFoot: View {
    let session: PolkaPieceSession
    @ObservedObject var fingering: FingeringModel
    /// The library's labels, «Фразы» and «Вся пьеса», the open strip's (PolkaPieceStrip).
    let links: PolkaLabelLinks?
    let phrases: () -> Void
    let whole: () -> Void
    /// The place's popover is open over the middle of the shelf.
    let popover: Bool
    /// «Метка приёма» is open (PolkaPieceLine).
    let labelling: Bool

    init(session: PolkaPieceSession, links: PolkaLabelLinks?, popover: Bool, labelling: Bool, phrases: @escaping () -> Void, whole: @escaping () -> Void) {
        self.session = session
        fingering = session.score.fingering.model
        self.links = links
        self.phrases = phrases
        self.whole = whole
        self.popover = popover
        self.labelling = labelling
    }

    var body: some View {
        if fingering.taking == .tool {
            VStack(spacing: PolkaSpace.sm) {
                PolkaPieceLine(session: session, under: .fingers, besidePopover: popover, labelling: labelling)
                PolkaFingersRow(score: session.score, text: session.text)
            }
        } else {
            PolkaPieceStrip(session: session, links: links, phrases: phrases, whole: whole)
                .overlay(alignment: .bottom) {
                    PolkaPieceLine(session: session, under: .notes, besidePopover: popover, labelling: labelling)
                }
        }
    }
}
