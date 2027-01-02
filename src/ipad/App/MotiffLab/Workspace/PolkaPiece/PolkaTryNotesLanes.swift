import SwiftUI

/// Under the try's line of notes while they are changed by hand (canvas B-31): what the lanes' looks mean and their scale in one row, and the notes falling
/// onto the keyboard, where a finger or the stylus chooses one and leads it. What the finger does to it the note's button of that row does too.
struct PolkaTryNotesLanes: View {
    let notes: PolkaTryNotes
    @ObservedObject var roll: RollController
    @ObservedObject var panels: PolkaPanelsAway
    let text: UIText
    @Environment(\.colorScheme) private var scheme

    init(notes: PolkaTryNotes, panels: PolkaPanelsAway, text: UIText) {
        self.notes = notes
        roll = notes.roll
        self.panels = panels
        self.text = text
    }

    var body: some View {
        VStack(spacing: 0) {
            PolkaRule(colour: PolkaColor.line)
            top
            PolkaRule(colour: PolkaColor.line)
            if roll.failed {
                PolkaLanesFailure(roll: roll, text: text)
            } else {
                ScoreRollView(roll: roll)
                    .accessibilityHidden(true)
                    .overlay { PolkaTryNoteElement(notes: notes, text: text).padding(.bottom, PolkaMeasure.keyboardHeight) }
            }
        }
        .background(PolkaColor.paper)
        .preference(key: PolkaThemedEnds.self, value: .bottom)
        .onChange(of: scheme, initial: true) { notes.looks(dark: scheme == .dark) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-try-notes")
    }

    /// Under each other where one row is too narrow (the iPad upright, a large text).
    private var top: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) {
                PolkaTryNotesLegend(text: text)
                Spacer(minLength: 0)
                tools
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaTryNotesLegend(text: text)
                tools
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaTryNotesLegend(text: text, inLines: true)
                PolkaTryNoteButton(notes: notes, text: text)
                zoom
            }
        }
        .polkaLanesRow(panels)
    }

    private var tools: some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaTryNoteButton(notes: notes, text: text)
            zoom
        }
    }

    private var zoom: some View { PolkaLanesZoom(shown: .falling, roll: roll, half: true, text: text).polkaAway(panels.away) }
}

/// «правая», «левая», «изменено вами», «было написано», each with how it looks on the lanes.
private struct PolkaTryNotesLegend: View {
    let text: UIText
    /// In as many lines as its words need; else in one, as wide as they are.
    var inLines = false

    var body: some View {
        let row = inLines ? AnyLayout(PolkaFlow(spacing: PolkaLaneMeasure.handsGap, lineSpacing: PolkaSpace.xs)) : AnyLayout(HStackLayout(spacing: PolkaLaneMeasure.handsGap))
        row {
            item("right") { swatch.fill(PolkaColor.ink) }
            item("left") { swatch.fill(PolkaLaneMeasure.left) }
            item("changed") {
                swatch.fill(PolkaColor.ink)
                    .padding(PolkaLaneMeasure.editRimInset)
                    .frame(width: PolkaLaneMeasure.editRimWidth, height: PolkaLaneMeasure.editRimHeight)
                    .overlay {
                        RoundedRectangle(cornerRadius: PolkaLaneMeasure.handRadius).strokeBorder(PolkaColor.ink, lineWidth: PolkaLaneMeasure.editRimLine)
                    }
            }
            item("before") {
                swatch.strokeBorder(PolkaColor.ink, style: StrokeStyle(lineWidth: PolkaLaneMeasure.editGhostLine, dash: [PolkaLaneMeasure.editGhostDash]))
                    .opacity(PolkaLaneMeasure.editGhostFaint)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var swatch: RoundedRectangle { RoundedRectangle(cornerRadius: PolkaRadius.xs) }

    private func item(_ name: String, @ViewBuilder sign: () -> some View) -> some View {
        HStack(spacing: PolkaSpace.xs) {
            sign().frame(minWidth: PolkaLaneMeasure.editSwatchWidth, minHeight: PolkaLaneMeasure.editSwatchHeight).fixedSize()
            Text(text["polkaDraft.notes.legend.\(name)"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink).lineLimit(1)
        }
    }
}

/// The note chosen, by name, as a button: higher, lower, earlier, later, longer, shorter and as it was, for whoever leads no lane with a finger.
private struct PolkaTryNoteButton: View {
    @ObservedObject var notes: PolkaTryNotes
    let text: UIText
    @State private var open = false

    var body: some View {
        if let chosen = notes.chosen {
            Button {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                open.toggle()
            } label: {
                HStack(spacing: PolkaSpace.sm) {
                    Text(notes.name).fixedSize()
                    PolkaIcon(.down, size: PolkaMeasure.iconSmall)
                }
            }
            .buttonStyle(.polka(open ? .main : .normal, place: .panel, sides: PolkaSpace.md))
            .accessibilityLabel(text.format("polkaDraft.notes.note", NoteNaming.said(notes.name, text)))
            .accessibilityIdentifier("ml-try-note")
            .polkaPopover(isPresented: $open) { steps(chosen) }
        }
    }

    private func steps(_ note: RollAnswer.Placed) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            row("pitch", value: notes.name, notes.moved(pitch: -1), notes.moved(pitch: 1))
            row("time", value: notes.place(of: note), notes.moved(onset: -1), notes.moved(onset: 1))
            row("length", value: note.value, notes.moved(length: -1), notes.moved(length: 1))
            if notes.changed {
                PolkaMoreItem(title: text[notes.was == nil ? "polkaDraft.notes.remove" : "polkaDraft.notes.putBack"], sign: .icon(.undo), close: { open = false }, action: notes.putBack)
            }
        }
        .frame(width: PolkaToolMeasure.tryMenu)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-try-note-steps")
    }

    private func row(_ name: String, value: String, _ less: RollAnswer.Placed?, _ more: RollAnswer.Placed?) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(text["polkaDraft.notes.\(name)"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).accessibilityHidden(true)
            Spacer(minLength: 0)
            PolkaTempo(value: value, caption: nil, name: text["polkaDraft.notes.\(name)"],
                       slower: PolkaAction(title: text["polkaDraft.notes.\(name).less"]) { less.map { notes.put($0) } },
                       faster: PolkaAction(title: text["polkaDraft.notes.\(name).more"]) { more.map { notes.put($0) } }, canSlow: less != nil, canSpeed: more != nil)
        }
        .padding(.horizontal, PolkaSpace.md)
    }
}

/// The lanes for VoiceOver: a swipe up or down chooses the next note or the one before it, and the value says what it is.
private struct PolkaTryNoteElement: View {
    @ObservedObject var notes: PolkaTryNotes
    let text: UIText

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text["polkaDraft.notes.lanes"])
            .accessibilityValue(notes.spoken)
            .accessibilityHint(text["polkaDraft.notes.lanes.hint"])
            .accessibilityAdjustableAction { notes.chooseNext($0 == .increment) }
            .accessibilityIdentifier("ml-try-notes-lanes")
    }
}
