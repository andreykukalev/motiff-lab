import SwiftUI

/// The top bar while a try's notes are changed by hand (canvas B-31): the way back to the sheet, what is changed and of what; at the end the last
/// change taken back or put back, the lines the notes go by, and the note chosen taken out or one put in. Where there is no room the words go first,
/// then the buttons' names.
struct PolkaTryNotesBar: View {
    @ObservedObject var notes: PolkaTryNotes
    @ObservedObject var draft: PolkaDraft
    /// The piece's title.
    let piece: String
    let text: UIText
    let back: () -> Void
    @State private var stepsOpen = false

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(from: true, title: true, named: true)
            row(from: false, title: true, named: true)
            row(from: false, title: true, named: false)
            row(from: false, title: false, named: false)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, PolkaSpace.sm)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.topbar)
        .foregroundStyle(PolkaColor.ink)
        .background(PolkaColor.paper)
        .overlay(alignment: .bottom) { PolkaRule(colour: PolkaColor.hair) }
        .polkaCatches()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-try-notes-bar")
    }

    private func row(from: Bool, title: Bool, named: Bool) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            Button(action: back) {
                HStack(spacing: PolkaSpace.xs) {
                    PolkaIcon(.left, size: PolkaMeasure.iconSmall)
                    if named { Text(text["polkaDraft.notes.back"]).polkaText(PolkaType.label).lineLimit(1).fixedSize() }
                }
                .padding(.horizontal, PolkaSpace.sm)
                .frame(minWidth: PolkaSize.control, minHeight: PolkaSize.touchMin)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(text["polkaDraft.notes.back"])
            .accessibilityIdentifier("ml-try-notes-back")
            if title { words(from: from) }
            Spacer(minLength: 0)
            step(.undo, "polkaDraft.notes.undo", can: notes.answer?.undo == true, else: "polkaPiece.pencil.nothingToUndo", notes.undo)
            step(.redo, "polkaDraft.notes.redo", can: notes.answer?.redo == true, else: "polkaPiece.pencil.nothingToRedo", notes.redo)
            steps
            button(.trash, "polkaDraft.notes.remove", named: named, waits: notes.waits ?? (notes.chosen == nil ? text["polkaDraft.notes.none"] : nil), notes.remove)
                .accessibilityIdentifier("ml-try-notes-remove")
            button(.plus, "polkaDraft.notes.add", named: named, waits: notes.waits, notes.add)
                .accessibilityIdentifier("ml-try-notes-add")
        }
    }

    /// «Правка нот», the try, «Тема · 1–8».
    private func words(from: Bool) -> some View {
        HStack(spacing: PolkaSpace.md) {
            Text(text["polkaDraft.notes.plate"]).polkaText(PolkaType.shelfLabel)
                .padding(.horizontal, PolkaSpace.md)
                .padding(.vertical, PolkaSpace.xs)
                .background(PolkaColor.surface3, in: Capsule())
            if let row = draft.row {
                Text(row.title).polkaText(row.own ? PolkaType.handPlace : PolkaType.titlePage).foregroundStyle(row.own ? PolkaColor.pencil : PolkaColor.ink)
            }
            if from { Text(whole).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel([text["polkaDraft.notes.plate"], draft.row?.title, piece, draft.bars?.words(text)].compactMap { $0 }.joined(separator: ", "))
    }

    private var whole: String { [piece, draft.bars?.text].compactMap { $0 }.joined(separator: " · ") }

    private func step(_ icon: PolkaIconName, _ title: String, can: Bool, else none: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PolkaIcon(icon).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .foregroundStyle(can ? PolkaColor.ink : PolkaColor.nodata)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .polkaUnavailable(can ? nil : text[none])
        .accessibilityLabel(text[title])
        .help(text[title])
    }

    private func button(_ icon: PolkaIconName, _ title: String, named: Bool, waits: String?, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(icon, size: PolkaMeasure.iconSmall)
                if named { Text(text[title]).fixedSize() }
            }
        }
        .buttonStyle(.polka(.normal, place: .panel))
        .polkaUnavailable(waits)
        .accessibilityLabel(text[title])
    }

    // MARK: - The step

    /// «шаг сетки» over the step, and the steps to choose from under it.
    private var steps: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
            stepsOpen.toggle()
        } label: {
            HStack(spacing: PolkaSpace.sm) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(text["polkaDraft.notes.step"]).polkaText(PolkaType.shelfLabel).foregroundStyle(PolkaColor.textMuted)
                    Text(name(of: notes.step)).polkaText(PolkaType.label)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                PolkaIcon(.down, size: PolkaMeasure.iconSmall)
            }
            .padding(.horizontal, PolkaSpace.md)
            .frame(minWidth: PolkaLaneMeasure.editStepWidth, minHeight: PolkaSize.controlCompact)
            .fixedSize(horizontal: true, vertical: false)
            .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(text["polkaDraft.notes.step"])
        .accessibilityValue(name(of: notes.step))
        .accessibilityIdentifier("ml-try-notes-step")
        .polkaPopover(isPresented: $stepsOpen) {
            VStack(spacing: PolkaSpace.sm) {
                ForEach(RollStep.allCases, id: \.self) { step in
                    PolkaChoiceRow(title: name(of: step), chosen: step == notes.step, action: {
                        notes.step = step
                        stepsOpen = false
                    })
                }
            }
            .frame(width: PolkaLaneMeasure.menuWidth)
        }
    }

    private func name(of step: RollStep) -> String { text["polkaDraft.notes.step.\(step)"] }
}
