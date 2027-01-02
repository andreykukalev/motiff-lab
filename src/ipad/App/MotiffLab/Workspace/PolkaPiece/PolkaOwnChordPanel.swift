import SwiftUI

/// The sheet of one chord (brief 4.7.17; canvas B-18): what sounds in the bar, on a keyboard and aloud, with what the app says of it; the musician's own reading put
/// together of its root, sign and kind; and at the foot their chord in their hand, which stands over the notes once they set it.
/// PolkaOwnChord owns it.
struct PolkaOwnChordPanel: View {
    @ObservedObject var session: PolkaPieceSession
    let layout: PolkaPiecePanelLayout
    @ObservedObject var own: PolkaOwnChord
    @ObservedObject var sound: PolkaHeardAlone<String>
    let close: () -> Void

    private var text: UIText { session.text }

    var body: some View {
        if let bar = own.bar {
            PolkaPiecePanelHost(layout: layout, title: text.format("polkaPiece.ownChord.title", bar.address.text),
                                titleSpoken: text.format("polkaPiece.ownChord.title.spoken", bar.address.words(text)), icon: .pencil, text: text, close: close) {
                VStack(alignment: .leading, spacing: PolkaSpace.md) {
                    PolkaPanelHeading(title: text.format("polkaPiece.ownChord.sounds", bar.address.text),
                                      spoken: text.format("polkaPiece.ownChord.sounds.spoken", bar.address.words(text)))
                    if let sheet = own.sheet {
                        sounds(sheet, bar)
                        reading(sheet)
                    }
                }
            } footer: {
                if let sheet = own.sheet, own.chosen != nil { foot(sheet, bar) }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ml-own-chord")
        }
    }

    @ViewBuilder private func sounds(_ sheet: OwnChordAnswer, _ bar: PolkaOwnChord.Bar) -> some View {
        let sounding = sound.sounding == Self.barSound
        HStack(spacing: PolkaSpace.md) {
            if !sheet.sounding.isEmpty { PolkaChordKeys(sheet: sheet, text: text) }
            PolkaRoundPlay(sounding: sounding, name: text.format("polkaPiece.ownChord.hearBar", bar.address.words(text)), size: PolkaToolMeasure.chordPlay) {
                PolkaPieceAssistant(session).hear(Self.barSound, AssistantAnswer.Place(from: bar.address.bars.lowerBound, to: bar.address.bars.upperBound), against: nil)
            }
            .polkaUnavailable(session.soundWaits)
        }
        PolkaStripeCard(ground: sheet.app == nil ? .missing : .assumed) {
            Text(sheet.why).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true).padding(PolkaSpace.md)
        }
    }

    @ViewBuilder private func reading(_ sheet: OwnChordAnswer) -> some View {
        PolkaPanelHeading(title: text["polkaPiece.ownChord.yours"])
        HStack(alignment: .top, spacing: PolkaSpace.md) {
            PolkaListField(label: text["polkaDraft.chord.root"], options: PolkaChordParts.roots, selection: part(\.step, 0))
            PolkaListField(label: text["polkaDraft.chord.sign"], options: PolkaChordParts.signs(text), selection: part(\.alter, 0))
        }
        PolkaListField(label: text["polkaDraft.chord.kind"], options: sheet.types.map { PolkaOption(value: $0.type, title: $0.title) }, selection: part(\.type, ""))
    }

    private func part<Value>(_ path: WritableKeyPath<ChordChoice, Value>, _ none: Value) -> Binding<Value> {
        Binding(get: { own.chosen?[keyPath: path] ?? none }, set: { own.chosen?[keyPath: path] = $0 })
    }

    private func foot(_ sheet: OwnChordAnswer, _ bar: PolkaOwnChord.Bar) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            HStack(spacing: PolkaSpace.md) {
                Text(own.symbol).polkaText(PolkaType.handMark.sized(PolkaToolMeasure.chordSymbol)).foregroundStyle(PolkaColor.pencil)
                    .lineLimit(1).fixedSize()
                    .frame(minWidth: PolkaToolMeasure.chordSymbolWidth, alignment: .leading)
                    .accessibilityHidden(true)
                setButton
                hearButton(bar)
            }
            if sheet.own != nil {
                PolkaFlow(spacing: PolkaSpace.sm, lineSpacing: 0) {
                    Text(text["polkaPiece.ownChord.inHand"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
                    Button(text["polkaPiece.ownChord.giveBack"], action: own.clear).buttonStyle(.polka(.text, place: .panel, sides: 0))
                        .accessibilityIdentifier("ml-own-chord-clear")
                }
            }
        }
    }

    private var setButton: some View {
        Button(action: own.put) {
            HStack(spacing: PolkaSpace.sm) {
                if own.stands { PolkaIcon(.check, size: PolkaMeasure.iconSmall) }
                Text(text.format(own.stands ? "polkaPiece.ownChord.stands" : "polkaDraft.chord.put", own.symbol))
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.polka(own.stands ? .normal : .main))
        // It stands there already: there is nothing to set.
        .allowsHitTesting(!own.stands)
        .accessibilityRemoveTraits(own.stands ? .isButton : [])
        .accessibilityIdentifier("ml-own-chord-put")
    }

    private func hearButton(_ bar: PolkaOwnChord.Bar) -> some View {
        let sounding = sound.sounding == Self.chordSound
        return Button {
            guard let chosen = own.chosen else { return }
            PolkaReferenceHeard(session: session).press(Self.chordSound, ["step": chosen.step, "alter": chosen.alter, "type": chosen.type, "id": "block.0"], at: bar.ticks.lowerBound)
        } label: {
            PolkaIcon(sounding ? .pause : .play, size: PolkaMeasure.iconMedium).frame(width: PolkaToolMeasure.chordHear)
        }
        .buttonStyle(.polka(.normal, sides: 0))
        .polkaUnavailable(session.soundWaits)
        .accessibilityLabel(text.format("polkaPiece.ownChord.hear", own.symbol))
        .accessibilityValue(sounding ? text["polkaPiece.assistant.sounds"] : "")
    }

    private static let barSound = "ownChordBar"
    private static let chordSound = "ownChordAlone"
}

/// What sounds in the bar on a piano's keys, each sounding one filled with its name (canvas B-18). A piano is white in both themes.
struct PolkaChordKeys: View {
    let sheet: OwnChordAnswer
    let text: UIText

    /// From the white key at the lowest that sounds, at least so many white keys on.
    private var range: RecordingPianoRange { Self.range(of: sheet.sounding) }

    static func range(of sounding: [Int]) -> RecordingPianoRange {
        guard let low = sounding.first, let high = sounding.last else { return .least }
        let lowest = RecordingPianoRange.isBlack(low) ? low - 1 : low
        var highest = RecordingPianoRange.isBlack(high) ? high + 1 : high
        while RecordingPianoRange(lowest: lowest, highest: highest).whites.count < PolkaToolMeasure.chordWhiteKeys || RecordingPianoRange.isBlack(highest) { highest += 1 }
        return RecordingPianoRange(lowest: lowest, highest: highest)
    }

    var body: some View {
        Canvas { context, size in
            for key in range.whites { draw(key, in: &context, size) }
            for key in range.blackKeys { draw(key, in: &context, size) }
        }
        .environment(\.colorScheme, .light)
        .frame(maxWidth: .infinity)
        .frame(height: PolkaToolMeasure.chordKeys)
        .accessibilityElement()
        .accessibilityLabel(text.format("polkaPiece.ownChord.keys", sheet.sounding.compactMap(name).joined(separator: ", ")))
    }

    private func draw(_ key: Int, in context: inout GraphicsContext, _ size: CGSize) {
        let sounds = sheet.sounding.contains(key), black = RecordingPianoRange.isBlack(key)
        let frame = range.frame(of: key, in: size).insetBy(dx: black ? 0 : PolkaSize.lineWidth, dy: 0)
        let shape = Path(roundedRect: frame, cornerRadius: PolkaToolMeasure.chordKeyRadius)
        context.fill(shape, with: .color(sounds ? PolkaColor.on : black ? PolkaColor.ink : PolkaColor.raised))
        if sounds || !black { context.stroke(shape, with: .color(PolkaColor.controlBorder), lineWidth: PolkaSize.lineWidth) }
        guard sounds, let name = name(key) else { return }
        let words = Text(name).font(PolkaType.label.bolder.sized(PolkaToolMeasure.chordKeyName).fixedFont).foregroundColor(PolkaColor.ink)
        context.draw(words, at: CGPoint(x: frame.midX, y: frame.maxY - PolkaSpace.xs), anchor: .bottom)
    }

    private func name(_ key: Int) -> String? { sheet.notes.first { $0.pitchClass == RecordingPianoRange.pitchClass(of: key) }?.name }
}
