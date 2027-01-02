import SwiftUI

/// Under the try's line of notes while they are changed by hand (canvas B-31): what the lanes' looks mean, and the notes falling
/// onto the keyboard, where a finger or the stylus chooses one and leads it. VoiceOver does the same by the actions of the note chosen.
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
                    .overlay { PolkaTryNoteElement(notes: notes, text: text).padding(.bottom, PolkaLaneMeasure.keysLeast) }
            }
        }
        .background(PolkaColor.paper)
        .preference(key: PolkaThemedEnds.self, value: .bottom)
        .onChange(of: scheme, initial: true) { notes.looks(dark: scheme == .dark) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-try-notes")
    }

    /// In lines where one row is too narrow (the iPad upright, a large text).
    private var top: some View {
        ViewThatFits(in: .horizontal) {
            PolkaTryNotesLegend(text: text)
            PolkaTryNotesLegend(text: text, inLines: true)
        }
        .polkaLanesRow(panels)
    }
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

/// The lanes for VoiceOver: a swipe up or down chooses the next note or the one before it, the value says what it is, and its actions
/// do what a finger does: higher, lower, earlier, later, shorter, longer and as it was.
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
            .accessibilityActions {
                step("pitch.more", notes.moved(pitch: 1))
                step("pitch.less", notes.moved(pitch: -1))
                step("time.less", notes.moved(onset: -1))
                step("time.more", notes.moved(onset: 1))
                step("length.less", notes.moved(length: -1))
                step("length.more", notes.moved(length: 1))
                if notes.was != nil { Button(text["polkaDraft.notes.putBack"], action: notes.putBack) }
            }
            .accessibilityIdentifier("ml-try-notes-lanes")
    }

    /// An action there is room for.
    @ViewBuilder private func step(_ name: String, _ moved: RollAnswer.Placed?) -> some View {
        if let moved { Button(text["polkaDraft.notes.\(name)"]) { notes.put(moved) } }
    }
}
