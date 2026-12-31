import SwiftUI

/// «Подсказки» (canvas ZV-18 to ZV-24; brief 4.13.11), opened from «•••»: four rows, each a hint to the segment behind «Показать», one open
/// at a time. A hint narrows where the musician looks and is worded as a guess, with what it stands on under it; the recording and the keys
/// stay theirs to use beside it. What the open hint marks on the keyboard and over the wave is in PolkaRecordingHintMarks.swift. Where there
/// is nothing to hint at, the panel says why: no segment, the iPad still listening or not able to, nothing heard.
struct PolkaRecordingHintsPanel: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject private var hints: RecordingHints

    init(session: PolkaRecordingSession) {
        self.session = session
        hints = session.hints
    }

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if session.wholeSegment == nil {
                PolkaMissingLine(words: text["polkaRecording.hints.noSegment"]).accessibilityIdentifier("ml-hints-no-segment")
            } else if let words = waits {
                note(words).accessibilityIdentifier("ml-hints-wait")
            } else if let answer = hints.answer {
                card(rows(of: answer))
                if hints.open == nil { note(text["polkaRecording.hints.guesses"]) }
            }
        }
        .onAppear { hints.show(true) }
        .onDisappear { hints.show(false) }
    }

    /// Why there are no hints to the segment.
    private var waits: String? {
        if let answer = hints.answer { return rows(of: answer).isEmpty ? text["polkaRecording.hints.nothing"] : nil }
        return switch hints.wait {
        case .tooSlow, .failed, .off: PolkaRecordingKeyboard.words(hints.wait).map { text[$0] }
        case .resting, .hearing, .heard, nil: text["polkaRecording.hints.hearing"]
        }
    }

    private func card(_ rows: [PolkaRecordingHintRow.Hint]) -> some View {
        VStack(spacing: 0) {
            ForEach(rows, id: \.kind) { hint in
                if hint.kind != rows.first?.kind { PolkaRule() }
                PolkaRecordingHintRow(hint: hint, open: hints.open == hint.kind, session: session)
            }
        }
        .background(PolkaColor.paper)
        .clipShape(RoundedRectangle(cornerRadius: PolkaRadius.lg))
        .overlay { RoundedRectangle(cornerRadius: PolkaRadius.lg).strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
    }

    /// The hints there are, in the canvas's order.
    private func rows(of answer: RecordingHintsAnswer) -> [PolkaRecordingHintRow.Hint] {
        typealias Hint = PolkaRecordingHintRow.Hint
        var rows: [Hint] = []
        if let hint = answer.region { rows.append(Hint(kind: .region, sign: .icon(.keyboard), result: hint.text, why: hint.why)) }
        if let hint = answer.first { rows.append(Hint(kind: .first, sign: .canvas(.hintFirst), result: hint.text, why: hint.why)) }
        if let hint = answer.home { rows.append(Hint(kind: .home, sign: .canvas(.hintHome), result: hint.text, why: hint.why, choices: hint.choices)) }
        if let hint = answer.bass {
            let why = hints.place.map { "\(hint.why) \($0.chord)" } ?? hint.why
            rows.append(Hint(kind: .bass, sign: .canvas(.hintBass), result: hint.text, why: why))
        }
        return rows
    }

    private func note(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One hint: its sign, its name with what it tells, «Показать»; open, what it says in the app's colour under a dashed bar at its side, what
/// that stands on, and with two homes the ear cannot tell apart a button for each (ZV-23).
private struct PolkaRecordingHintRow: View {
    struct Hint {
        let kind: RecordingHints.Kind
        let sign: PolkaMoreItem.Sign
        let result: String
        let why: String
        var choices: [RecordingHintsAnswer.Home.Choice] = []
    }

    let hint: Hint
    let open: Bool
    let session: PolkaRecordingSession

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: toggle) { face }
                .buttonStyle(PolkaPressStyle())
                .accessibilityLabel(text["polkaRecording.hints.\(hint.kind.rawValue)"])
                .accessibilityValue(text["polkaRecording.hints.\(hint.kind.rawValue).about"])
                .accessibilityHint(action)
                .accessibilityIdentifier("ml-hint-\(hint.kind.rawValue)")
            if open { said }
        }
        .overlay(alignment: .leading) { if open { bar } }
    }

    private var action: String { text[open ? "polkaRecording.hints.hide" : "polkaRecording.hints.show"] }

    /// A hint opened shows on the keyboard, so the keyboard shows with it.
    private func toggle() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        session.hints.toggle(hint.kind)
        guard session.hints.open == hint.kind else { return }
        session.keys.show(true)
        UIAccessibility.post(notification: .announcement, argument: hint.result)
    }

    private var face: some View {
        HStack(spacing: PolkaSpace.md) {
            hint.sign.drawn(PolkaRecordMeasure.hintIcon)
                .foregroundStyle(open ? PolkaColor.app : PolkaColor.ink)
                .frame(width: PolkaRecordMeasure.hintTile, height: PolkaRecordMeasure.hintTile)
                .background(open ? PolkaColor.appBg : PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRecordMeasure.hintTileRadius))
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(text["polkaRecording.hints.\(hint.kind.rawValue)"]).polkaText(PolkaType.label.sized(PolkaRecordMeasure.hintTitle))
                    .foregroundStyle(PolkaColor.ink)
                if !open {
                    Text(text["polkaRecording.hints.\(hint.kind.rawValue).about"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(action).polkaText(PolkaType.label).foregroundStyle(open ? PolkaColor.app : PolkaColor.ink)
        }
        .padding(.horizontal, PolkaRecordMeasure.hintInset)
        .padding(.vertical, PolkaSpace.sm)
        .frame(minHeight: PolkaRecordMeasure.hintRow)
        .contentShape(Rectangle())
    }

    private var said: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            Text(hint.result).polkaText(PolkaType.lead.sized(PolkaRecordMeasure.hintResult)).foregroundStyle(PolkaColor.app)
                .accessibilityIdentifier("ml-hint-said")
            Text(hint.why).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
            if !hint.choices.isEmpty {
                PolkaFlow(spacing: PolkaSpace.sm) {
                    ForEach(hint.choices) { choice in home(choice) }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, PolkaRecordMeasure.hintInset + PolkaRecordMeasure.hintTile + PolkaSpace.md)
        .padding(.trailing, PolkaSpace.lg)
        .padding(.bottom, PolkaRecordMeasure.hintInset)
    }

    private func home(_ choice: RecordingHintsAnswer.Home.Choice) -> some View {
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            session.hints.choose(home: choice.home)
        } label: {
            Text(text.format("polkaRecording.hints.home.choose", choice.name))
        }
        .buttonStyle(PolkaRecordingHomeStyle(chosen: choice.chosen))
        .polkaSelected(choice.chosen)
        .accessibilityIdentifier("ml-hint-home-\(choice.home)")
    }

    private var bar: some View {
        PolkaVerticalLine()
            .stroke(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaRecordMeasure.hintBar, dash: [PolkaRecordMeasure.hintBarDash, PolkaRecordMeasure.hintBarGap]))
            .frame(width: PolkaRecordMeasure.hintBar)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// «Дом A»: a home to choose; the one chosen in an `ink` frame, as the kit's choices are.
private struct PolkaRecordingHomeStyle: PolkaPressable {
    let chosen: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return label
            .polkaText(PolkaType.label)
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaRecordMeasure.hintInset)
            .frame(minHeight: PolkaRecordMeasure.hintHome)
            .background(chosen ? PolkaColor.surfaceSelected : state.pressed ? state.pressFill : PolkaColor.paper, in: shape)
            .overlay {
                shape.strokeBorder(chosen ? PolkaColor.ink : PolkaColor.controlBorder, lineWidth: chosen ? PolkaMeasure.selectedBorder : PolkaMeasure.controlBorderWidth)
            }
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
    }
}

/// «Подсказки» in the panel's place, the segment they speak of under its title and at its foot that they may be wrong.
struct PolkaRecordingHintsPanelHost: View {
    @ObservedObject var session: PolkaRecordingSession
    let layout: PolkaPiecePanelLayout
    let close: () -> Void

    var body: some View {
        let text = session.text
        PolkaPiecePanelHost(layout: layout, title: text["polkaRecording.hints"], icon: .keyboard, row: PolkaRecordingSegmentRow(session: session), text: text, close: close) {
            PolkaRecordingHintsPanel(session: session)
        } footer: {
            Text(text["polkaRecording.hints.mayErr"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, PolkaSpace.lg)
                .padding(.vertical, PolkaSpace.md)
                .accessibilityIdentifier("ml-hints-may-err")
        }
    }
}

/// The segment a panel is about, in the row under its header: its ends and nothing with none (canvas ZV-19, ZV-28).
struct PolkaRecordingSegmentRow: View {
    @ObservedObject var session: PolkaRecordingSession

    var body: some View {
        if let whole = session.wholeSegment {
            HStack(spacing: PolkaSpace.sm) {
                PolkaSign(.wavePlace, size: CGSize(width: PolkaMeasure.iconMedium, height: PolkaMeasure.iconMedium))
                Text(session.span(from: whole.lowerBound, to: whole.upperBound)).polkaText(PolkaType.label).lineLimit(1)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.lg)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.panelContext, alignment: .leading)
            .background(PolkaColor.paper)
            .overlay(alignment: .bottom) { PolkaRule() }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Tells the hints what they are asked about as it changes: the segment, once no finger draws it, the pitch, and what the musician named.
struct PolkaRecordingHintsFollowing: ViewModifier {
    @ObservedObject private var session: PolkaRecordingSession
    @ObservedObject private var shaping: RecordingShaping

    init(session: PolkaRecordingSession) {
        self.session = session
        shaping = session.player.shaping
    }

    /// The question as it stands, and whether a finger is still on it.
    private struct Asked: Equatable {
        let question: RecordingHints.Question?
        let drawing: Bool
    }

    func body(content: Content) -> some View {
        content.onChange(of: Asked(question: question, drawing: session.drawing != nil), initial: true) { _, asked in
            if !asked.drawing { session.hints.look(asked.question) }
        }
    }

    private var question: RecordingHints.Question? {
        session.wholeSegment.map { stretch in
            RecordingHints.Question(stretch: stretch, moved: shaping.semitones, names: session.bookmarks.entries.compactMap { entry in
                guard let end = entry.endMs, let name = entry.name else { return nil }
                return .init(start: entry.startMs, end: end, name: name)
            })
        }
    }
}
