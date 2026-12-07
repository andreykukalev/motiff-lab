import SwiftUI

/// «Тональность», the popover of the bottom shelf's key (`KeyButton`, v1.13; the first row of «Инструмент» in v1.10, spec
/// «Другая тональность» 1, 5, 6), for the piano and the guitar alike: the key shown by name, how the piece is written,
/// «−½» and «+½» (an octave either way at most), the circle of fifths (the original outlined in ink, the one shown in
/// cobalt; a tap moves the piece there the nearer way, by the semitones music-core gives each key of the original's mode),
/// «Как написано» and «Сохранить в этой тональности». A piece that states no key: the steps and «Как написано», with the
/// line that says so. On the PDF the notes are not open, so nothing is read: the steps and «Как написано», and a change
/// opens the Notes (`save` nil).
struct KeyMenuRow: View {
    @ObservedObject var model: KeyViewModel
    let text: UIText
    /// The player's key, in semitones from the written notes (`ScoreController.chooseKey`).
    let choose: (Int) -> Void
    /// «Сохранить в этой тональности» (`ScoreWorkspace.saveInKey`); nil where it is not offered (the PDF).
    let save: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            // A popover of its own, headed as «Инструмент»'s is.
            Text(text["key.title"]).dsType(.title).foregroundStyle(Color.ds("ink"))
            HStack(spacing: CGFloat.ds("s-2")) {
                Text(shownWords).dsType(.label).foregroundStyle(Color.ds("ink"))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                step(-1, "key.down", "key.downLabel")
                step(1, "key.up", "key.upLabel")
            }
            if let answer = model.answer {
                Text(answer.written).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
                if !answer.circle.isEmpty, let bare = model.circle { circle(answer, on: bare) }
            }
            Button(text["key.asWritten"]) { choose(0) }
                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                .disabled(!model.moved)
            if let save, model.moved {
                Button(text["key.save"], action: save)
                    .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                    .accessibilityHint(text["key.saveHint"])
                Text(text["key.viewOnly"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// The key shown, by its name once read, and the move: «до минор · +3»; «+3» alone where the piece states no key;
    /// «Как написано» unmoved.
    private var shownWords: String {
        guard let badge = KeyChoice.badge(model.shown) else { return model.shownName ?? text["key.asWritten"] }
        return [model.shownName, badge].compactMap { $0 }.joined(separator: " · ")
    }

    /// «−½» or «+½»: a semitone `by`, off at an octave.
    private func step(_ by: Int, _ words: String, _ label: String) -> some View {
        Button(text[words]) { choose(model.shown + by) }
            .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
            .disabled(abs(model.shown + by) > KeyChoice.farthest)
            .accessibilityLabel(text[label])
    }

    /// The circle of fifths on the Reference's drawing (`CircleDrawing`, its short labels): the original outlined in ink,
    /// dotted when the app worked it out, the key shown in cobalt (once the answer is the key shown's). A tap on a place, on
    /// either ring, moves the piece to that place's key of the original's mode, by the semitones music-core gives it; the
    /// mode never changes. VoiceOver steps round it.
    private func circle(_ answer: NotationKeyAnswer.Answer, on bare: KeyCircle) -> some View {
        let minor = answer.original?.mode == "minor"
        var drawn = bare
        drawn.position = answer.semitones == model.shown ? answer.shown.map { NotationKeyAnswer.CircleKey.position(fifths: $0.fifths) } ?? -1 : -1
        drawn.minor = minor
        drawn.certainty = "detected"
        drawn.runnerUpPosition = nil
        drawn.neighbourPositions = []
        drawn.chords = []
        let original = answer.original.map {
            CircleDrawing.PieceMark(position: NotationKeyAnswer.CircleKey.position(fifths: $0.fifths), minor: minor, inferred: $0.inferred ?? false)
        }
        let shownAt = drawn.position
        return CircleDrawing(circle: drawn, chosen: nil, piece: original) { position, _ in
            if let key = answer.circle.first(where: { $0.position == position }) { choose(key.semitones) }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel(text["key.circle"])
        .accessibilityValue(model.shownName ?? "")
        .accessibilityAdjustableAction { direction in
            let next = ((shownAt < 0 ? 0 : shownAt) + (direction == .increment ? 1 : 11)) % 12
            if let key = answer.circle.first(where: { $0.position == next }) { choose(key.semitones) }
        }
    }
}
