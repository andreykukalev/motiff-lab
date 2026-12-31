import SwiftUI

/// «Запись и вы» (canvas ZV-28), opened from «•••» and by «Стоп» of a take: the segment, the recording and the musician one under the other, the one that
/// sounds in `band`'s colour, the button that records again, and the earlier takes, each to be heard by itself or by turns with the recording. A
/// touch of either row starts the two with it. No score, no comparison, no praise. With no segment it says how one is made, and lists every take of the
/// recording with its segment.
struct PolkaRecordingTurnsPanel: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject private var turns: PolkaRecordingTurns
    @ObservedObject private var list: PolkaTakeList
    let layout: PolkaPiecePanelLayout
    let close: () -> Void

    init(session: PolkaRecordingSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void) {
        self.session = session
        turns = session.turns
        list = session.turns.takes.list
        self.layout = layout
        self.close = close
    }

    private var text: UIText { session.text }
    private var takes: PolkaTakes { turns.takes }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaRecording.turns"], icon: .mic, row: PolkaRecordingSegmentRow(session: session), text: text, close: close) {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                if let whole = session.wholeSegment {
                    pair(whole)
                } else {
                    PolkaMissingLine(words: text["polkaRecording.turns.noSegment"]).accessibilityIdentifier("ml-turns-no-segment")
                }
                recordButton
                if let problem = takes.problem { PolkaTakeProblem(problem: problem, text: text) }
                kept
                earlier
            }
        } footer: {}
        .onAppear { takes.listed = true }
        .onDisappear {
            takes.listed = false
            // One heard by itself has no other way to be stopped; the two have the bar's Play.
            if turns.turn == nil { takes.stopPlaying() }
        }
    }

    /// «сегодня, 19:48» in the middle of a card.
    private static func lowered(_ when: String) -> String { when.prefix(1).lowercased() + when.dropFirst() }

    // MARK: - The two

    private func pair(_ whole: Range<Int>) -> some View {
        VStack(spacing: 0) {
            PolkaRecordingTurnRow(sign: .wave, name: text["polkaRecording.turns.recording"], detail: session.length(from: whole.lowerBound, to: whole.upperBound),
                                  heights: session.wave?.columns(PolkaRecordingTurnRow.columns, from: whole.lowerBound, to: whole.upperBound),
                                  sounding: turns.turn == .recording, waits: turns.you == nil ? text["polkaRecording.turns.none"] : session.soundWaits,
                                  said: text["polkaRecording.turns.from.recording"], text: text) { turns.hear(from: .recording) }
                .accessibilityIdentifier("ml-turns-recording")
            PolkaRule()
            if let you = turns.you {
                PolkaRecordingTurnRow(sign: .mic, name: text["polkaRecording.turns.you"], detail: Self.lowered(PolkaTakes.when(you.recorded, text)),
                                      heights: list.waves[you.id]?.columns(PolkaRecordingTurnRow.columns),
                                      sounding: turns.turn == .you, waits: nil,
                                      said: text["polkaRecording.turns.from.you"], text: text) { turns.hear(from: .you) }
                    .task(id: you.id) { await list.readWave(of: you) }
                    .accessibilityIdentifier("ml-turns-you")
            } else {
                Text(text["polkaRecording.turns.none"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(PolkaSpace.lg)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("ml-turns-none")
            }
        }
        .background(PolkaColor.paper)
        .clipShape(RoundedRectangle(cornerRadius: PolkaRadius.lg))
        .overlay {
            RoundedRectangle(cornerRadius: PolkaRadius.lg).strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth).allowsHitTesting(false)
        }
    }

    private var recordButton: some View {
        let title = text[turns.you == nil ? "polkaRecording.turns.record" : "polkaRecording.turns.recordAgain"], waits = turns.recordWaits
        return Button(action: turns.record) {
            ZStack {
                Circle().strokeBorder(waits == nil ? PolkaColor.ink : PolkaColor.nodata, lineWidth: PolkaTakeMeasure.recordRing)
                Circle().fill(waits == nil ? PolkaColor.danger : PolkaColor.nodata)
                    .frame(width: PolkaTakeMeasure.recordDot, height: PolkaTakeMeasure.recordDot)
            }
            .frame(width: PolkaTakeMeasure.recordButton, height: PolkaTakeMeasure.recordButton)
            .background(PolkaColor.paper, in: Circle())
            .contentShape(Circle())
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaTakeMeasure.recordButton / 2))
        .polkaUnavailable(waits)
        .accessibilityLabel(title)
        .help(title)
        .accessibilityIdentifier("ml-turns-record")
        .frame(maxWidth: .infinity)
        .padding(.vertical, PolkaRecordMeasure.turnsInset)
    }

    private var kept: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.lock, size: PolkaMeasure.iconSmall).accessibilityHidden(true)
            Text(text["polkaPiece.takes.note"]).polkaText(PolkaType.caption).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(PolkaColor.textMuted)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ml-turns-kept")
    }

    // MARK: - The earlier takes

    @ViewBuilder private var earlier: some View {
        let listed = turns.earlier, hasSegment = session.wholeSegment != nil
        if !listed.isEmpty {
            PolkaPanelHeading(title: text[hasSegment ? "polkaRecording.turns.earlier" : "polkaRecording.turns.all"])
            VStack(spacing: 0) {
                ForEach(listed) { take in
                    PolkaTakeRow(take: take, words: words(of: take, at: hasSegment), wave: list.waves[take.id], playing: takes.playing == take.id && turns.turn == nil,
                                 waits: takes.busy(text), text: text, play: { turns.hearAlone(take) },
                                 compare: hasSegment ? { turns.hear(with: take) } : nil, compareTitle: text["polkaRecording.turns.with"],
                                 remove: { turns.remove(take) }, hearClick: { takes.hearClick($0, of: take) })
                        .task(id: take.id) { await list.readWave(of: take) }
                }
            }
        }
    }

    /// «Вчера, 21:15» over its length; with no segment chosen its own after it.
    private func words(of take: Take, at segment: Bool) -> PolkaTakeRow.Words {
        let length = session.length(from: 0, to: take.milliseconds)
        let span = segment ? nil : take.moments.map { session.span(from: $0.lowerBound, to: $0.upperBound) }
        let detail = [length, span].compactMap { $0 }.joined(separator: " · ")
        return .init(name: PolkaTakes.when(take.recorded, text), detail: detail, spoken: detail)
    }
}

/// One of the two in «Запись и вы»: its sign, its name over its length or its day, and its wave, on the segment's colour while it sounds.
private struct PolkaRecordingTurnRow: View {
    let sign: PolkaIconName
    let name: String
    let detail: String
    let heights: [Double]?
    let sounding: Bool
    let waits: String?
    /// What a touch does, for VoiceOver.
    let said: String
    let text: UIText
    let action: () -> Void

    static let columns = Int(PolkaTakeMeasure.waveWidth / PolkaMeasure.waveBarStep)
    private static let look = PolkaRecordingRow.Look(height: PolkaTakeMeasure.waveHeight, barStep: PolkaMeasure.waveBarStep, barWidth: PolkaMeasure.waveBarWidth)

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.md) {
                PolkaIcon(sign, size: PolkaMeasure.iconLarge)
                VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                    Text(name).polkaText(PolkaType.label.sized(PolkaRecordMeasure.turnsName))
                    Text(detail).polkaText(PolkaType.caption.sized(PolkaRecordMeasure.turnsDetail)).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let heights {
                    PolkaRecordingBarsShape(heights: heights, look: Self.look).fill(PolkaColor.ink)
                        .frame(width: PolkaTakeMeasure.waveWidth, height: PolkaTakeMeasure.waveHeight)
                }
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, PolkaRecordMeasure.turnsInset)
            .frame(maxWidth: .infinity, minHeight: PolkaRecordMeasure.turnsRow)
            .background(sounding ? PolkaRecordMeasure.turnsSounding : PolkaColor.paper)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        .polkaUnavailable(waits)
        .accessibilityLabel([name, detail].joined(separator: ", "))
        .accessibilityValue(sounding ? text["polkaRecording.turns.now"] : "")
        .accessibilityHint(said)
    }
}

/// The time and «Стоп» while the musician records themselves (canvas ZV-27): all else of the screen but the wave is away. It is the one thing there for
/// VoiceOver too.
struct PolkaRecordingCapsule: View {
    let turns: PolkaRecordingTurns
    let text: UIText

    var body: some View {
        let run = turns.takes.run, stop = text["polkaPiece.takes.stop"]
        HStack(spacing: PolkaSpace.md) {
            Circle().fill(PolkaColor.danger).frame(width: PolkaTakeMeasure.plaqueDot, height: PolkaTakeMeasure.plaqueDot).accessibilityHidden(true)
            PolkaTakeTime(run: run, beats: run.beats, counted: nil, text: text)
                .polkaText(PolkaType.tempo.sized(PolkaRecordMeasure.capsuleTime)).foregroundStyle(PolkaColor.ink)
                .fixedSize()
            Spacer(minLength: 0)
            Button(action: turns.stop) {
                ZStack {
                    Circle().strokeBorder(PolkaColor.ink, lineWidth: PolkaTakeMeasure.recordRing)
                    RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(PolkaColor.danger)
                        .frame(width: PolkaRecordMeasure.capsuleStop, height: PolkaRecordMeasure.capsuleStop)
                }
                .frame(width: PolkaRecordMeasure.capsuleButton, height: PolkaRecordMeasure.capsuleButton)
                .contentShape(Circle())
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRecordMeasure.capsuleButton / 2))
            .accessibilityLabel(stop)
            .help(stop)
            .accessibilityIdentifier("ml-turns-stop")
        }
        .padding(.leading, PolkaRecordMeasure.capsuleLead)
        .padding(.trailing, PolkaSpace.sm)
        .frame(minWidth: PolkaRecordMeasure.capsuleWidth, minHeight: PolkaRecordMeasure.capsuleHeight)
        .fixedSize()
        .background { Capsule().fill(PolkaColor.paper).polkaShadow(PolkaShadow.popover) }
        .overlay { Capsule().strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth).allowsHitTesting(false) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaRecording.turns.record"])
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("ml-turns-capsule")
        .padding(.bottom, PolkaRecordMeasure.capsuleFoot)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea(edges: .bottom)
    }
}
