import SwiftUI

/// 1 to 5 and «Убрать цифру» for the note picked (B-93), in the pencil's panel (`inPanel`) and in «Пальцы» of «Помощь
/// в чтении» (PolkaFingersHelp): the finger the note has now is the chosen one; until a note is picked, and where
/// the musician's fingers cannot be set, they cannot act and say why. On two lines where one is too narrow.
struct PolkaFingerDigits: View {
    @ObservedObject var fingering: FingeringModel
    let score: ScoreController
    let text: UIText
    /// In the row of the pencil's panel: the digits bare, as its colours are, the one chosen on white (B-93).
    let inPanel: Bool

    init(score: ScoreController, text: UIText, inPanel: Bool = false) {
        fingering = score.fingering.model
        self.score = score
        self.text = text
        self.inPanel = inPanel
    }

    /// Why a digit cannot be chosen: here the musician's fingers cannot be set, or no note is picked.
    private var waits: String? {
        if let why = score.fingering.keeping.why { return text[why] }
        return fingering.picked == nil ? text["polkaPiece.fingers.row.pickFirst"] : nil
    }

    var body: some View {
        if inPanel {
            HStack(spacing: 0) {
                digits
                remove
            }
        } else {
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
    }

    private var digits: some View {
        HStack(spacing: inPanel ? 0 : PolkaSpace.sm) {
            ForEach(Array(FingeringModel.fingers), id: \.self) { finger in
                let chosen = fingering.picked?.finger == finger
                digit(finger, chosen)
                    .polkaSelected(chosen)
                    .polkaUnavailable(waits)
                    .accessibilityLabel(text.format("polkaPiece.fingers.row.digit", String(finger)))
                    .help(waits ?? text.format("polkaPiece.fingers.row.digit", String(finger)))
                    .accessibilityIdentifier("ml-finger-\(finger)")
            }
        }
    }

    @ViewBuilder private func digit(_ finger: Int, _ chosen: Bool) -> some View {
        let choose = { score.fingering.choose(finger: finger) }
        if inPanel {
            Button(action: choose) {
                Text(verbatim: String(finger)).polkaText(PolkaType.tempo.sized(PolkaStylusMeasure.digit)).frame(width: PolkaSize.touchMin, height: PolkaMeasure.footToolHeight)
            }
            .buttonStyle(PolkaFootToolStyle(chosen: chosen))
        } else {
            Button(String(finger), action: choose).buttonStyle(.polka(chosen ? .main : .normal, place: .panel))
        }
    }

    private var remove: some View {
        Button { score.fingering.choose(finger: nil) } label: {
            HStack(spacing: PolkaSpace.xs) {
                if !inPanel { PolkaIcon(.x, size: PolkaMeasure.iconSmall).accessibilityHidden(true) }
                Text(text["polkaPiece.fingers.row.remove"]).lineLimit(1)
            }
        }
        .buttonStyle(.polka(.normal, place: inPanel ? .screen : .panel))
        .polkaUnavailable(fingering.picked?.removable == true ? nil : text["polkaPiece.fingers.row.nothingToRemove"])
        .accessibilityIdentifier("ml-finger-remove")
    }
}

/// VoiceOver's one element for choosing the note without a touch of the sheet (kit: no action is a gesture alone;
/// review of #1081), beside the digits or the line that asks for a touch: «Нота», a swipe up or down goes to the next or the
/// previous note, from the chosen place's start; its value is the note picked, where it stands and its finger. The digit is
/// then one of the buttons after it. Nothing of it is seen, and it takes no touch.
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
        let parts = [NoteNaming.said(note.name, text), beats.at(note.onset)?.words(text), finger.map { text.format("polkaPiece.fingers.row.digit", String($0)) }]
        return parts.compactMap { $0 }.joined(separator: ", ")
    }
}
