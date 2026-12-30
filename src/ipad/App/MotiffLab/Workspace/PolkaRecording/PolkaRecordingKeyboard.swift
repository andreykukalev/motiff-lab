import SwiftUI

/// The piano under the recording's wave while «Клавиши» is on (canvas ZV-30, ZV-24): the keys that sound where the cursor is, in the app's
/// colour, for the iPad hears them and may be wrong; none is lit where it has not heard yet, and the line over the keys says why. While a
/// hint is open the keys and the line are the hint's (ZV-19 to ZV-24, `RecordingKeyMarks`). The keys
/// are those to press now: a sound moved by semitones moves them; the bass an octave up does not.
struct PolkaRecordingKeyboard: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject private var keys: RecordingSoundingKeys
    @ObservedObject private var hints: RecordingHints
    @ObservedObject private var shaping: RecordingShaping

    init(session: PolkaRecordingSession) {
        self.session = session
        keys = session.keys
        hints = session.hints
        shaping = session.player.shaping
    }

    var body: some View {
        if keys.shown {
            VStack(spacing: 0) {
                if let marks = hints.marks {
                    hinted(marks)
                } else {
                    wait.frame(height: PolkaRecordMeasure.keysOver)
                    PolkaRecordingFollowing(session: session) { heard in
                        let sounding = keys.sounding(at: session.sounds.struck ?? heard)
                        piano(keys.range, RecordingKeyMarks(sounding: sounding ?? []), PolkaKeyNames.current(session.text), said: said(sounding))
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }
            }
            .frame(height: PolkaRecordMeasure.keys, alignment: .top)
            .background(PolkaColor.ground)
            .task(id: session.player.state == .playing) { await follow() }
            .onChange(of: session.moves, initial: true) { _, _ in look() }
            .onChange(of: shaping.semitones) { _, _ in look() }
        }
    }

    /// The keys an open hint marks, whatever sounds, named as it names them.
    @ViewBuilder private func hinted(_ marks: RecordingKeyMarks) -> some View {
        let range = keys.range.holding(marks.keys)
        PolkaPianoSigns(range: range, marks: marks).equatable()
            .frame(height: PolkaRecordMeasure.keysOver)
            .padding(.horizontal, PolkaRecordMeasure.keysSide)
        piano(range, marks, PolkaKeyNames.current(session.text).spelled(hints.answer?.names), said: hints.said ?? "")
    }

    private func piano(_ range: RecordingPianoRange, _ marks: RecordingKeyMarks, _ names: PolkaKeyNames, said: String) -> some View {
        PolkaPiano(range: range, marks: marks, names: names).equatable()
            .accessibilityElement()
            .accessibilityLabel(session.text["polkaRecording.keys"])
            .accessibilityValue(said)
            .accessibilityIdentifier("ml-recording-keys")
            .frame(height: PolkaRecordMeasure.keysHeight)
            .padding(.horizontal, PolkaRecordMeasure.keysSide)
    }

    /// While the sound plays the notes ahead of it are asked for in time.
    private func follow() async {
        while !Task.isCancelled, session.player.state == .playing {
            look()
            try? await Task.sleep(for: .seconds(RecordingWaveRows.followEvery))
        }
    }

    private func look() {
        keys.follow(session.player.heard, moved: shaping.semitones)
    }

    @ViewBuilder private var wait: some View {
        if let words = Self.words(keys.wait) {
            Text(session.text[words]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .lineLimit(1).minimumScaleFactor(PolkaRecordMeasure.time / PolkaRecordMeasure.word)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, PolkaRecordMeasure.keysSide)
                .accessibilityIdentifier("ml-recording-keys-wait")
        } else {
            Color.clear
        }
    }

    /// Why no key is lit.
    nonisolated static func words(_ wait: RecordingNotes.State?) -> String? {
        switch wait {
        case .resting, .hearing: "polkaRecording.keys.hearing"
        case .tooSlow: "polkaRecording.keys.tooSlow"
        case .failed, .off: "polkaRecording.keys.failed"
        case .heard, nil: nil
        }
    }

    private func said(_ sounding: Set<Int>?) -> String {
        let text = session.text
        guard let sounding else { return Self.words(keys.wait).map { text[$0] } ?? "" }
        guard !sounding.isEmpty else { return text["polkaRecording.keys.none"] }
        let names = PolkaKeyNames.current(text)
        return text.format("polkaRecording.keys.sounding", sounding.sorted().map { NoteNaming.said(names[$0], text) }.joined(separator: ", "))
    }
}

/// How the keys are named, as the musician chose for all the app (`NoteNaming`): with no key known, a black one by the sharp; an open hint
/// names them by the key it guesses.
struct PolkaKeyNames: Equatable {
    /// The seven white keys from C.
    let whites: [String]
    /// All twelve from C, by a key.
    var twelve: [String] = []

    static func current(_ text: UIText) -> PolkaKeyNames {
        PolkaKeyNames(whites: text["polkaRecording.keys.\(NoteNaming.kept().rawValue)"].split(separator: " ").map(String.init))
    }

    func spelled(_ names: [String]?) -> PolkaKeyNames {
        PolkaKeyNames(whites: whites, twelve: names ?? [])
    }

    subscript(key: Int) -> String {
        let pitchClass = RecordingPianoRange.pitchClass(of: key)
        if twelve.indices.contains(pitchClass) { return twelve[pitchClass] }
        let step = RecordingPianoRange.step(of: key)
        guard whites.indices.contains(step) else { return "" }
        return whites[step] + (RecordingPianoRange.isBlack(key) ? "♯" : "")
    }
}

/// The keyboard drawn: equal while the same keys are lit, so while the sound plays it is drawn only as they change. A piano is white in
/// both themes.
struct PolkaPiano: View, Equatable {
    let range: RecordingPianoRange
    let marks: RecordingKeyMarks
    let names: PolkaKeyNames

    var body: some View {
        Canvas { context, size in
            for key in range.whites { white(key, in: &context, size) }
            for key in range.blackKeys { black(key, in: &context, size) }
            if let region = marks.region {
                let around = range.frame(of: region.lowerBound, in: size).union(range.frame(of: region.upperBound, in: size))
                context.fill(Path(around), with: .color(PolkaColor.app.opacity(PolkaRecordMeasure.keysLit)))
            }
        }
        .environment(\.colorScheme, .light)
    }

    private func white(_ key: Int, in context: inout GraphicsContext, _ size: CGSize) {
        let lit = marks.lights(key)
        let edge = lit ? PolkaMeasure.selectedBorder : PolkaSize.lineWidth
        let shape = Path(roundedRect: range.frame(of: key, in: size).insetBy(dx: edge / 2, dy: edge / 2), cornerRadius: PolkaRecordMeasure.keysRadius)
        context.fill(shape, with: .color(PolkaColor.paper))
        if lit { context.fill(shape, with: .color(PolkaColor.app.opacity(PolkaRecordMeasure.keysLit))) }
        context.stroke(shape, with: .color(lit ? PolkaColor.app : PolkaColor.line), lineWidth: edge)
        if lit || RecordingPianoRange.isC(key) { name(key, lit: lit, in: &context, size) }
    }

    private func black(_ key: Int, in context: inout GraphicsContext, _ size: CGSize) {
        let lit = marks.lights(key)
        let frame = range.frame(of: key, in: size)
        let shape = Path(roundedRect: frame, cornerRadius: PolkaRecordMeasure.keysRadius)
        context.fill(shape, with: .color(lit ? PolkaColor.app : PolkaColor.ink))
        guard lit else { return }
        let words = Text(names[key]).font(PolkaType.label.sized(PolkaRecordMeasure.keysName).fixedFont).foregroundColor(PolkaColor.paper)
        write(words, at: CGPoint(x: frame.midX, y: frame.maxY - PolkaRecordMeasure.keysName), within: frame.width, in: &context)
    }

    private func name(_ key: Int, lit: Bool, in context: inout GraphicsContext, _ size: CGSize) {
        let frame = range.frame(of: key, in: size)
        let words = Text(names[key]).font(PolkaType.label.sized(PolkaRecordMeasure.keysName).fixedFont).foregroundColor(lit ? PolkaColor.app : PolkaColor.textMuted)
        write(words, at: CGPoint(x: frame.midX, y: frame.maxY - PolkaRecordMeasure.keysName), within: frame.width, in: &context)
    }

    /// The words in the middle of a key, smaller where the key is narrower than they are.
    private func write(_ words: Text, at middle: CGPoint, within width: CGFloat, in context: inout GraphicsContext) {
        let drawn = context.resolve(words)
        let own = drawn.measure(in: CGSize(width: CGFloat.infinity, height: .infinity))
        let scale = min(1, (width - 2 * PolkaSize.lineWidth) / max(own.width, 1))
        context.drawLayer { layer in
            layer.translateBy(x: middle.x, y: middle.y)
            layer.scaleBy(x: scale, y: scale)
            layer.draw(drawn, at: .zero)
        }
    }
}
