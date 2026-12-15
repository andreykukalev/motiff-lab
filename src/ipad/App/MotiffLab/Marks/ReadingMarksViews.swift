import SwiftUI

/// «Что не так?» (v1.6 c-14b3) on the bars `bars`: an ordinary native menu of what can be marked, a kind's values in its own
/// list, and the marks already on those bars to take away. A mark is kept at once (`CheckModel.mark`); from the selection
/// menu (`told`) a word over the pill says so, as nothing else on the menu shows it (E-scan-15).
struct WhatsWrongMenu: View {
    let checkModel: CheckModel
    let bars: ClosedRange<Int>
    let text: UIText
    var told = false

    var body: some View {
        let marked = checkModel.check.marks.filter { $0.lies(on: bars) }
        Menu {
            Section(bars.count == 1 ? text.format("check.bar", String(bars.lowerBound)) : text.format("whatsWrong.headingBars", String(bars.lowerBound), String(bars.upperBound))) {
                ForEach(ReadingMarkChoice.kinds, id: \.self) { kind in
                    let choices = ReadingMarkChoice.choices(kind)
                    if choices.count == 1 {
                        Button(text["whatsWrong.kind.\(kind)"]) { mark(choices[0]) }
                    } else {
                        Menu(text["whatsWrong.kind.\(kind)"]) {
                            ForEach(choices, id: \.self) { choice in
                                Button(choice.label(text)) { mark(choice) }
                            }
                        }
                    }
                }
            }
            if !marked.isEmpty {
                Section(text["whatsWrong.removeHeading"]) {
                    ForEach(marked) { entry in
                        Button(role: .destructive) { checkModel.unmark(entry) } label: { Text(entry.text) }
                    }
                }
            }
        } label: {
            Text(text["whatsWrong.menu"])
        }
        .menuStyle(.button)
        .accessibilityHint(text["whatsWrong.hint"])
    }

    private func mark(_ choice: ReadingMarkChoice) {
        checkModel.mark(choice, first: bars.lowerBound, last: bars.upperBound, told: told)
    }
}

/// The amber «?» of a bar Check asks about, as the page draws its flag (ds.css `.check-flag`): beside the bar in the
/// drawer, and beside each mark «что не так», which the page flags the same way.
struct CheckFlagSign: View {
    var body: some View {
        Text("?")
            .font(DesignTokens.font(weight: 700, size: 11))
            .foregroundStyle(Color.ds("notation"))
            .frame(width: 18, height: 18)
            .background(Color.ds("warning-fill"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-xs")))
            .accessibilityHidden(true)
    }
}

/// The marks «что не так» in Check (v1.6 c-14b3): each in music-core's words with «Показать» and «Убрать», then what reads
/// the marked pages again (`reading`, «Распознать заново с отметками», built by Workspace). On notes only shown
/// (`marking` false) the marks are listed without what changes them.
struct ReadingMarksSection<Reading: View>: View {
    @ObservedObject var checkModel: CheckModel
    let marking: Bool
    let text: UIText
    let reading: Reading

    var body: some View {
        let marks = checkModel.check.marks
        if !marks.isEmpty {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                Text(text["whatsWrong.title"]).overline().padding(.top, CGFloat.ds("s-2"))
                Text(text["whatsWrong.listHint"])
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(marks) { mark in row(mark) }
                if marking { reading }
            }
            .accessibilityElement(children: .contain)
        }
    }

    private func row(_ mark: ReadingMarkEntry) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
            CheckFlagSign()
            Text(mark.text)
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink"))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(text["scanCheck.show"]) { checkModel.showMark(mark) }
                .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
            if marking {
                Button(text["notes.remove"]) { checkModel.unmark(mark) }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    .accessibilityHint(text["whatsWrong.removeHint"])
            }
        }
    }
}
