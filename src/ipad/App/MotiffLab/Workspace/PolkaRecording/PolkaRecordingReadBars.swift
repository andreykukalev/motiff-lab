import SwiftUI

/// The bars read of a stretch, in place of the recording's wave (canvas B-154): the stretch in one row with its bar lines, a card a bar with
/// its chord, the melody's note and the bass, one of them going round in the recording, what is a guess and why, and what can be done next.
struct PolkaRecordingReadBars: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var recognition: PolkaRecordingRecognition
    let shown: PolkaRecordingRecognition.Shown
    let again: () -> Void
    @Environment(\.polkaMaterialsKeeper) private var keeper

    private var text: UIText { session.text }
    private var bars: [RecordingBarsAnswer.Bar] { shown.answer.bars }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                heading
                PolkaRecordingReadWave(session: session, shown: shown, choose: recognition.choose)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: PolkaRecordMeasure.readCard), spacing: PolkaRecordMeasure.readCardGap)],
                          alignment: .leading, spacing: PolkaRecordMeasure.readCardGap) {
                    ForEach(bars) { bar in
                        PolkaRecordingBarCard(bar: bar, chord: recognition.chord(of: bar), chosen: shown.bar == bar, session: session) { recognition.choose(bar) }
                    }
                }
                Text(text["polkaRecording.read.note"] + (shown.answer.signature == nil ? " " + text["polkaRecording.read.noBeat"] : ""))
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.text2)
                    .fixedSize(horizontal: false, vertical: true)
                PolkaFlow(spacing: PolkaSpace.sm) { buttons }
            }
            .padding(.horizontal, PolkaRecordMeasure.margin)
            .padding(.vertical, PolkaSpace.lg)
        }
        .background(PolkaColor.paper)
        .onChange(of: session.wholeSegment) { _, now in recognition.segmentChanged(to: now) }
        .onAppear { UIAccessibility.post(notification: .screenChanged, argument: nil) }
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, recognition.close)
        .accessibilityIdentifier("ml-read-bars")
    }

    /// «Распознано по записи · 1–8», and the metre and the key the bars were read in.
    private var heading: some View {
        let numbers = bars.compactMap(\.number)
        let title = numbers.first.map { first in
            text.format("polkaRecording.read.heading.bars", numbers.count > 1 ? "\(first)–\(numbers.last ?? first)" : String(first))
        } ?? text["polkaRecording.read.heading"]
        let read = [shown.answer.signature.map { said($0.text, $0.inferred) }, shown.answer.key.map { said($0.name, $0.inferred) }].compactMap { $0 }
        return VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            PolkaPanelHeading(title: title)
            if !read.isEmpty { Text(read.joined(separator: " · ")).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
        }
    }

    private func said(_ words: String, _ inferred: Bool) -> String {
        inferred ? text.format("polkaRecording.read.guess", words) : words
    }

    @ViewBuilder private var buttons: some View {
        Button(text["polkaRecording.read.correct"]) { recognition.window = .chord }
            .polkaUnavailable(shown.bar == nil ? text["polkaRecording.read.correct.which"] : nil)
            .accessibilityIdentifier("ml-read-correct")
        if let keeper {
            Button(text["polkaRecording.read.asNotes"]) { Task { await recognition.openAsNotes(keeper) } }
                .accessibilityIdentifier("ml-read-notes")
        }
        Button(text["polkaRecording.read.again"], action: again)
            .accessibilityIdentifier("ml-read-again")
    }
}

/// A bar as it was read: its number, its chord in a dashed frame for a guess, whole for none and in pencil for the musician's own, the
/// melody's note and the bass.
private struct PolkaRecordingBarCard: View {
    let bar: RecordingBarsAnswer.Bar
    let chord: (name: String, own: Bool)?
    let chosen: Bool
    let session: PolkaRecordingSession
    let choose: () -> Void

    private var text: UIText { session.text }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        Button(action: choose) {
            VStack(alignment: .leading, spacing: PolkaRecordMeasure.readCardInset) {
                Text(bar.number.map { text.format("polkaRecording.read.bar", String($0)) } ?? session.exact(bar.startMs))
                    .polkaText(PolkaType.label.sized(PolkaRecordMeasure.readNumber)).monospacedDigit()
                name
                note("polkaRecording.read.melody", bar.melody)
                note("polkaRecording.read.bass", bar.bass)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(PolkaRecordMeasure.readCardInset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(chosen ? PolkaColor.raised : PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(chosen ? PolkaColor.ink : PolkaColor.line, lineWidth: PolkaMeasure.controlBorderWidth).allowsHitTesting(false) }
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.lg))
        .polkaSelected(chosen)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityHint(text["polkaRecording.read.bar.hint"])
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, choose)
        .accessibilityIdentifier("ml-read-bar")
    }

    private var name: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRecordMeasure.readChordRadius)
        let size = chord == nil ? PolkaRecordMeasure.readChordNone : PolkaRecordMeasure.readChord
        let ink = chord.map { $0.own ? PolkaColor.pencil : PolkaColor.app } ?? PolkaColor.text2
        let line = chord == nil ? PolkaColor.nodata : ink
        return Text(chord?.name ?? text["polkaRecording.read.unnamed"]).polkaText(PolkaType.label.sized(size)).foregroundStyle(ink)
            .padding(.horizontal, PolkaRecordMeasure.readCardInset)
            .frame(minHeight: PolkaRecordMeasure.readChordHeight)
            .background(chord == nil ? PolkaColor.paper : PolkaColor.raised, in: shape)
            .overlay {
                shape.strokeBorder(line, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, dash: chord.map { !$0.own } ?? false ? [PolkaSpace.xs, PolkaSpace.xs] : []))
            }
    }

    @ViewBuilder private func note(_ key: String, _ name: String?) -> some View {
        if let name {
            HStack(spacing: PolkaSpace.xs) {
                Text(text[key]).polkaText(PolkaType.body.sized(PolkaRecordMeasure.readNote)).foregroundStyle(PolkaColor.textMuted)
                Text(name).polkaText(PolkaType.label.sized(PolkaRecordMeasure.readNote))
            }
        }
    }

    private var spoken: String {
        let place = bar.number.map { text.format("polkaRecording.read.bar.spoken", String($0)) }
            ?? text.format("polkaRecording.read.upbeat.spoken", session.exact(bar.startMs))
        let named = chord.map { text.format($0.own ? "polkaRecording.read.chord.own.spoken" : "polkaRecording.read.chord.spoken", $0.name) }
            ?? text["polkaRecording.read.unnamed"]
        let notes = [("polkaRecording.read.melody", bar.melody), ("polkaRecording.read.bass", bar.bass)].compactMap { key, name in name.map { text[key] + " " + $0 } }
        return ([place, named] + notes).joined(separator: ", ")
    }
}

/// The stretch in one row: its bars of sound, a line and a number where each bar of the music starts, the one chosen as a place, and the
/// cursor. A touch chooses the bar there; the cards say the same to VoiceOver.
private struct PolkaRecordingReadWave: View {
    @ObservedObject var session: PolkaRecordingSession
    let shown: PolkaRecordingRecognition.Shown
    let choose: (RecordingBarsAnswer.Bar) -> Void

    private let look = PolkaRecordingRow.Look(height: PolkaRecordMeasure.readWave, barStep: PolkaMeasure.waveBarStep, barWidth: PolkaMeasure.waveBarWidth)

    var body: some View {
        let stretch = shown.read.stretch
        VStack(spacing: PolkaSpace.xs) {
            GeometryReader { proxy in
                let rows = RecordingWaveRows(length: session.player.length, width: proxy.size.width, stretch: stretch.count, from: stretch.lowerBound)
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    numbers(rows)
                    wave(rows)
                    PolkaWaveLabels(rows: rows, row: 0, text: session.text)
                }
            }
            .frame(height: look.lineHeight + PolkaSize.touchMin + PolkaSpace.lg)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityHidden(true)
    }

    private func numbers(_ rows: RecordingWaveRows) -> some View {
        ZStack(alignment: .leading) {
            ForEach(shown.answer.bars) { bar in
                if let number = bar.number, let span = rows.span(of: bar.stretch, in: 0), span.upperBound - span.lowerBound >= Double(PolkaSpace.xl) {
                    Text(String(number)).polkaText(PolkaType.label.sized(PolkaRecordMeasure.readNumber)).monospacedDigit()
                        .foregroundStyle(PolkaColor.ink)
                        .offset(x: span.lowerBound + Double(PolkaSpace.xs))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func wave(_ rows: RecordingWaveRows) -> some View {
        ZStack(alignment: .leading) {
            if let bar = shown.bar, let span = rows.span(of: bar.stretch, in: 0) { PolkaWavePlace(span: span, height: look.tintHeight) }
            if let wave = session.wave { PolkaRecordingBars(wave: wave, rows: rows, row: 0, lit: true, look: look).equatable() }
            ForEach(shown.answer.bars) { bar in
                Rectangle().fill(PolkaColor.controlBorder).frame(width: PolkaSize.lineWidth, height: look.tintHeight)
                    .offset(x: rows.x(of: bar.startMs, in: 0))
            }
            PolkaRecordingFollowing(session: session) { heard in
                if rows.holds(heard, in: 0) { PolkaWaveCursor(x: rows.x(of: heard, in: 0), height: look.lineHeight) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: look.lineHeight)
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { touch in
            let moment = rows.moment(at: touch.location.x, in: 0)
            if let bar = shown.answer.bars.first(where: { $0.stretch.contains(moment) }) { choose(bar) }
        })
    }
}
