import SwiftUI

/// «Тональность», the first row of «Инструмент» for the piano and the guitar alike (v1.10, spec «Другая тональность» 1,
/// 5, 6): the key shown, how the piece is written, «−½» and «+½» (an octave either way at most), the twelve keys of the
/// original's mode in the order of the circle of fifths (the original outlined in ink, the one shown chosen in cobalt; a
/// tap moves the piece there the nearer way, by the semitones music-core gives each), «Как написано» and «Сохранить в этой
/// тональности». A piece that states no key: the steps and «Как написано», with the line that says so. On the PDF the
/// notes are not open, so nothing is read: the steps and «Как написано», and a change opens the Notes (`save` nil).
struct KeyMenuRow: View {
    @ObservedObject var model: KeyViewModel
    let text: UIText
    /// The player's key, in semitones from the written notes (`ScoreController.chooseKey`).
    let choose: (Int) -> Void
    /// «Сохранить в этой тональности» (`ScoreWorkspace.saveInKey`); nil where it is not offered (the PDF).
    let save: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text["key.title"]).dsType(.overline).foregroundStyle(Color.ds("ink-2"))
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
                if !answer.circle.isEmpty { keys(answer) }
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

    /// The twelve keys of the original's mode as the circle of fifths runs, three to a row: the original outlined, the one
    /// shown chosen (once the answer is the key shown's).
    private func keys(_ answer: NotationKeyAnswer.Answer) -> some View {
        let shown = answer.semitones == model.shown ? answer.shown.map { NotationKeyAnswer.CircleKey.position(fifths: $0.fifths) } : nil
        let original = answer.original.map { NotationKeyAnswer.CircleKey.position(fifths: $0.fifths) }
        let columns = Array(repeating: GridItem(.flexible(), spacing: CGFloat.ds("s-1")), count: 3)
        return VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            Text(text["key.circle"]).dsType(.overline).foregroundStyle(Color.ds("ink-2"))
            LazyVGrid(columns: columns, alignment: .leading, spacing: CGFloat.ds("s-1")) {
                ForEach(answer.circle, id: \.fifths) { key in
                    let on = key.position == shown
                    Button {
                        choose(key.semitones)
                    } label: {
                        Text(key.name).dsType(.caption).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(DSItemStyle(on: on, outline: .rounded))
                    .overlay {
                        RoundedRectangle(cornerRadius: CGFloat.ds("r-s"))
                            .strokeBorder(Color.ds("ink"), lineWidth: CGFloat.ds("stroke-icon"))
                            .opacity(key.position == original ? 1 : 0)
                            .allowsHitTesting(false)
                    }
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .accessibilityHint(key.position == original ? text["key.originalHint"] : "")
                }
            }
        }
    }
}
