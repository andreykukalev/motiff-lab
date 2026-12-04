import SwiftUI

/// The fingering suggestion's card at the selection, where its menu was (v1.10, the fingering spec item 3; as the
/// assistant's card at the selection): the ways music-core answered, each with its trade-off line, the one shown chosen;
/// the honesty lines (who chose the fingers for which hand, the hands worked out by the app); «Оставить», or the line why
/// not here; «Убрать». Everything it says is music-core's (`FingeringAnswer`) but the names of the ways and its own lines.
struct FingeringCard: View {
    @ObservedObject var fingering: FingeringModel
    let text: UIText
    /// The player's own fingers on the page: «Оставить» is off while it would change nothing.
    let own: [String: Int]
    let choose: (String) -> Void
    let keep: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text["fingering.title"]).overline()
            if let suggestion = fingering.suggestion {
                ways(suggestion)
                honesty(suggestion.answer)
            } else if fingering.asking {
                HStack(spacing: CGFloat.ds("s-2")) {
                    ProgressView()
                    Text(text["fingering.asking"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                }
            }
            if let problem = fingering.problem {
                Text(problem).dsType(.caption).foregroundStyle(Color.ds("danger")).fixedSize(horizontal: false, vertical: true)
            }
            footer
        }
        .frame(width: 320, alignment: .leading)
        .padding(CGFloat.ds("s-3"))
        .background(Color.ds("surface-2"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-l")))
        .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-l")).strokeBorder(Color.ds("hairline")))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["fingering.title"])
    }

    /// Each way answered, its name and its trade-off line; the one shown chosen. A way that came out as another is
    /// answered once by music-core, so it is not here.
    @ViewBuilder private func ways(_ suggestion: FingeringModel.Suggestion) -> some View {
        if suggestion.answer.strategies.isEmpty {
            Text(text["fingering.none"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
        }
        ForEach(suggestion.answer.strategies, id: \.strategy) { way in
            let on = way.strategy == suggestion.way?.strategy
            Button {
                choose(way.strategy)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(text["fingering.strategy.\(way.strategy)"]).dsType(.label)
                    Text(way.summary).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(DSItemStyle(on: on, outline: .rounded))
            .disabled(fingering.asking)
            .accessibilityAddTraits(on ? .isSelected : [])
        }
        if !suggestion.answer.differ.isEmpty, suggestion.answer.strategies.count > 1 {
            Text(text["fingering.differ"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
        }
    }

    /// The suggestion is the app's: for which hand size it was chosen, the hands it worked out, the notes left unfingered.
    @ViewBuilder private func honesty(_ answer: FingeringAnswer) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(answer.basis)
            if let hands = answer.handsNote { Text(hands) }
            if !answer.unfingered.isEmpty { Text(text.format("fingering.unfingered", String(answer.unfingered.count))) }
        }
        .dsType(.caption)
        .foregroundStyle(Color.ds("plum"))
        .fixedSize(horizontal: false, vertical: true)
    }

    /// «Оставить» where it keeps, else the line why not; «Убрать» always.
    private var footer: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            if let why = fingering.passage?.keeping.why {
                Text(text[why]).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: CGFloat.ds("s-2")) {
                if fingering.passage?.keeping == .keeps {
                    Button(text["fingering.keep"], action: keep)
                        .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                        .disabled(fingering.asking || fingering.keep(own: own) == nil)
                }
                Button(text["fingering.remove"], action: close)
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
            }
        }
    }
}

/// The 1–5 pad at a digit or a notehead tapped (the fingering spec item 2; 01-ux-concept «Fingering»): a finger's square
/// for each digit, the one on the note now marked, and «Убрать» where something can be taken away.
struct FingerPad: View {
    let pad: FingeringModel.Pad
    let text: UIText
    let choose: (Int?) -> Void

    var body: some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            ForEach(1...5, id: \.self) { finger in
                Button {
                    choose(finger)
                } label: {
                    Text(String(finger)).dsType(.label)
                }
                .buttonStyle(DSIconItemStyle(on: pad.finger == finger))
                .accessibilityLabel(text.format("fingering.padFinger", String(finger)))
            }
            if pad.removable {
                ItemDivider()
                Button(text["fingering.remove"]) { choose(nil) }
                    .buttonStyle(DSItemStyle())
            }
        }
        .padding(.horizontal, CGFloat.ds("s-2"))
        .padding(.vertical, CGFloat.ds("s-1"))
        .background(Color.ds("surface-2"), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.ds("hairline")))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["fingering.pad"])
    }
}

/// The toast after «Оставить» (`FingeringModel.kept`), the score's UndoToast: «Аппликатура оставлена» with «Отменить»,
/// which takes the step back with the Pen off as well (E-fingering-12); ✕ puts it away.
struct FingeringKeptToast: View {
    @ObservedObject var fingering: FingeringModel
    let score: ScoreController
    let text: UIText

    var body: some View {
        if fingering.kept != nil {
            UndoToast(words: text["fingering.kept"], text: text, undo: { score.undoKeptFingering() }, close: { _ = fingering.closeKept() })
                .transition(.opacity)
        }
    }
}
