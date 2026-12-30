import SwiftUI

/// The ramp as a ladder (canvas IN-23): a column for each of its tempos, the lowest at its start, the one that sounds dark under
/// «сейчас», the ones past pale; under it the rail with the tempo it starts at and the one it comes to at its two ends, each
/// pulled along to another («с ♪ = 101», «до ♪ = 144»).
struct PolkaTempoLadder: View {
    let run: TempoRamp.Run
    let tempo: TempoSetting
    let words: PolkaTempoWords
    @State private var width: CGFloat = 1

    private var text: UIText { words.text }
    private var ramp: TempoRamp { run.ramp }

    var body: some View {
        VStack(spacing: 0) {
            columns
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(text["polkaPiece.ramp"])
                .accessibilityValue(text.format("polkaPiece.ramp.ladder", words.spokenNumber(ramp.from), words.spokenNumber(ramp.target),
                                                words.spokenNumber(run.pace)))
            rail
            ends
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = max($0, 1) }
    }

    // MARK: - The columns

    private var columns: some View {
        let count = ramp.steps + 1
        let now = ramp.stepped(after: run.laps)
        return ZStack(alignment: .bottom) {
            Canvas { context, size in
                for index in 0..<count {
                    let shape = Path(roundedRect: Self.column(index, of: count, in: size), cornerRadius: min(PolkaTempoMeasure.ladderRadius, size.width / CGFloat(count) / 2))
                    context.fill(shape, with: .color(index < now ? PolkaColor.hair : index == now ? PolkaColor.ink : PolkaColor.contextChip))
                }
            }
            .frame(height: PolkaTempoMeasure.ladderHigh)
            nowWords(over: now, of: count)
            // The room of the words over the last column, so the ladder is as high whichever sounds.
            nowWords(over: count - 1, of: count).hidden()
        }
    }

    private func nowWords(over index: Int, of count: Int) -> some View {
        PolkaAlong(part: CGFloat(index * 2 + 1) / CGFloat(count * 2)) {
            Text(text["polkaPiece.ramp.nowWord"]).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.ink).fixedSize()
        }
        .padding(.bottom, Self.height(index, of: count) + PolkaSpace.xs)
    }

    /// The column of step `index`, all of them across `size` with a gap between, no more than a quarter of a column's room.
    static func column(_ index: Int, of count: Int, in size: CGSize) -> CGRect {
        let room = size.width / CGFloat(count)
        let gap = min(PolkaRadius.xs, room / 2 / 2)
        let tall = height(index, of: count)
        return CGRect(x: CGFloat(index) * room + gap / 2, y: size.height - tall, width: room - gap, height: tall)
    }

    /// From `tempo-ladder-low` at the start to `tempo-ladder-high` at the target.
    static func height(_ index: Int, of count: Int) -> CGFloat {
        guard count > 1 else { return PolkaTempoMeasure.ladderHigh }
        let part = CGFloat(index) / CGFloat(count - 1)
        return PolkaTempoMeasure.ladderLow + part * (PolkaTempoMeasure.ladderHigh - PolkaTempoMeasure.ladderLow)
    }

    // MARK: - The two ends

    private var rail: some View {
        HStack(spacing: 0) {
            PolkaRampHandle(name: text["polkaPiece.ramp.from"], spoken: words.spokenNumber(ramp.from), value: ramp.from, width: width) { pull(from: $0) } step: {
                pull(from: tempo.stepped(from: ramp.from, up: $0))
            }
            Spacer(minLength: 0)
            PolkaRampHandle(name: text["polkaPiece.ramp.to"], spoken: words.spokenNumber(ramp.target), value: ramp.target, width: width) { pull(to: $0) } step: {
                pull(to: tempo.stepped(from: ramp.target, up: $0))
            }
        }
        // The handles' discs, not their touches, stand at the rail's ends.
        .padding(.horizontal, -(PolkaSize.touchMin - PolkaTempoMeasure.handle) / 2)
        .background {
            Capsule().fill(PolkaColor.edge).frame(height: PolkaTempoMeasure.rail).padding(.horizontal, PolkaTempoMeasure.handle / 2)
        }
    }

    private func pull(from share: Double) {
        tempo.rampNumbers = tempo.rampNumbers.starting(at: tempo.rounded(share))
    }

    private func pull(to share: Double) {
        tempo.rampNumbers = tempo.rampNumbers.ending(at: tempo.rounded(share))
    }

    private var ends: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                end("polkaPiece.ramp.since", ramp.from)
                Spacer(minLength: PolkaSpace.sm)
                end("polkaPiece.tempo.upTo", ramp.target)
            }
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                end("polkaPiece.ramp.since", ramp.from)
                end("polkaPiece.tempo.upTo", ramp.target)
            }
        }
        .accessibilityHidden(true)
    }

    private func end(_ key: String, _ share: Double) -> some View {
        Text(PolkaTempoMark.line(text.format(key, words.number(share)), PolkaType.label)).polkaText(PolkaType.label).monospacedDigit()
            .foregroundStyle(PolkaColor.ink)
            .fixedSize()
    }
}

/// An end of the ramp's rail: a disc in a touch of 44, pulled sideways: the rail's length is the tempo's whole range. It stays at
/// its end while the tempo under it changes. For VoiceOver one adjustable element that goes by a metronome's marks.
private struct PolkaRampHandle: View {
    let name: String
    let spoken: String
    let value: Double
    /// The rail's.
    let width: CGFloat
    let pulled: (Double) -> Void
    let step: (_ up: Bool) -> Void
    /// The touch that pulls now and the share it began at.
    @State private var held: (start: CGPoint, share: Double)?

    var body: some View {
        Circle().fill(PolkaColor.paper)
            .overlay { Circle().strokeBorder(PolkaColor.edge, lineWidth: PolkaTempoMeasure.handleBorder) }
            .frame(width: PolkaTempoMeasure.handle, height: PolkaTempoMeasure.handle)
            .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
            .contentShape(Rectangle())
            .polkaListTouch(nil)
            .gesture(DragGesture().onChanged(pull).onEnded { _ in held = nil })
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityValue(spoken)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(true)
                case .decrement: step(false)
                @unknown default: break
                }
            }
    }

    private func pull(_ touch: DragGesture.Value) {
        // Another touch than the one kept, though that one's end was never told; one that goes along the rail, not the list's scroll.
        if held?.start != touch.startLocation {
            held = nil
            if abs(touch.translation.width) > abs(touch.translation.height) { held = (touch.startLocation, value) }
        }
        guard let held else { return }
        let range = TempoShare.range
        pulled(held.share + Double(touch.translation.width / width) * (range.upperBound - range.lowerBound))
    }
}
