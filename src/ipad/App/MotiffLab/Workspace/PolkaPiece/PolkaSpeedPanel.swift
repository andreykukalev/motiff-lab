import SwiftUI

/// «Скорость» (canvas B-65; brief 4.4.5), opened from the shelf's tempo: the tempo heard in percent and in beats a
/// minute with «Ввести свой», which asks for the tempo to play at (`enterOwn`, PolkaOwnTempo), its slider in steps of
/// 1 %, its coarse steps, the repeat that speeds up with each lap (TempoRamp: its switch, its four numbers, the lap it
/// is on), and the piece's own tempo with where it comes from. Only the player's tempo (TempoSetting) changes here;
/// the piece's stays. «Ввести свой» stands by the tempo heard, not in the piece's tempo as the canvas drew it for the
/// printed tempo: it sets the pace (the owner's answer 2 of 7.22), and there it shows without scrolling.
struct PolkaSpeedPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var tempo: TempoSetting
    @ObservedObject var selection: SelectionModel
    let enterOwn: () -> Void

    init(session: PolkaPieceSession, enterOwn: @escaping () -> Void) {
        self.session = session
        self.enterOwn = enterOwn
        tempo = session.player.tempo
        selection = session.score.selectionModel
    }

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.lg) {
            heard
            PolkaSegments(name: text["polkaPiece.speed.steps"], options: TempoReading.steps.map {
                PolkaOption(value: $0, title: String($0))
            }, selection: Binding(get: { tempo.percent }, set: { tempo.percent = $0 }))
            PolkaRule()
            ramp
            if let reading = tempo.reading, reading.known, reading.pieceSource != "default" {
                PolkaRule()
                PolkaTitleAndDetail(title: text.format("polkaPiece.speed.piece", String(reading.pieceStartBeats)),
                                    detail: text[Self.sourceKey(reading.pieceSource)])
            }
        }
    }

    /// The tempo heard, large, with «Ввести свой» at the row's end and under it what it is in beats a minute, both when
    /// the piece's tempo is known, and its slider. VoiceOver reads the percent and the beats as one.
    private var heard: some View {
        let beats = heardBeats
        let spoken = [percent(tempo.percent), beats].compactMap { $0 }.joined(separator: ", ")
        return PolkaCard {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                HStack(spacing: PolkaSpace.md) {
                    Text(percent(tempo.percent)).polkaText(PolkaType.display).monospacedDigit()
                        .accessibilityLabel(spoken)
                    Spacer(minLength: 0)
                    if beats != nil {
                        Button(text["polkaPiece.speed.own"], action: enterOwn).buttonStyle(.polka(.normal, place: .panel))
                            .accessibilityLabel(text["polkaPiece.speed.ownSpoken"])
                    }
                }
                if let beats {
                    Text(beats).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).accessibilityHidden(true)
                }
                PolkaSlider(name: text["polkaPiece.speed"], range: TempoReading.percentRange,
                            value: Binding(get: { tempo.percent }, set: { tempo.percent = $0 }), spoken: percent)
            }
        }
    }

    /// The tempo heard in the piece's beats a minute, in words; nil while the piece's tempo is not known.
    private var heardBeats: String? {
        guard let reading = tempo.reading, reading.known else { return nil }
        let key = reading.dotted ? "polkaPiece.speed.dottedHeard" : "polkaPiece.speed.heard"
        return text.format(key, String(reading.heard(at: tempo.percent)))
    }

    private func percent(_ value: Int) -> String {
        text.format("polkaPiece.percent", String(value))
    }

    /// «Ускоряться с каждым кругом»: on over the place, its numbers, and while it runs the lap and the tempo it is at.
    @ViewBuilder private var ramp: some View {
        PolkaToggle(title: text["polkaPiece.ramp"], detail: text["polkaPiece.ramp.detail"],
                    isOn: Binding(get: { tempo.ramp != nil }, set: { session.setRamp($0) }),
                    unavailable: selection.selection == nil ? text["polkaPiece.choosePlaceFirst"] : nil)
        Grid(horizontalSpacing: PolkaSpace.sm, verticalSpacing: PolkaSpace.sm) {
            GridRow {
                number("polkaPiece.ramp.from", TempoRamp.fromChoices, \.from) { $0.starting(at: $1) }
                number("polkaPiece.ramp.to", tempo.rampNumbers.toOffered, \.to) { numbers, to in
                    var next = numbers
                    next.to = to
                    return next
                }
            }
            GridRow {
                number("polkaPiece.ramp.step", TempoRamp.stepChoices, \.step, words: { text.format("polkaPiece.ramp.stepValue", String($0)) }) { numbers, step in
                    var next = numbers
                    next.step = step
                    return next
                }
                number("polkaPiece.ramp.every", TempoRamp.everyChoices, \.every, words: { text.count("polkaPiece.laps", $0) }) { numbers, every in
                    var next = numbers
                    next.every = every
                    return next
                }
            }
        }
        if let run = tempo.ramp {
            PolkaTitleAndDetail(title: text.format("polkaPiece.ramp.now", String(run.laps + 1), String(tempo.percent), String(run.ramp.target)),
                                detail: text["polkaPiece.ramp.howToStop"])
        }
    }

    /// One of the ramp's numbers as a drop-down list; a choice changes the numbers kept on this iPad, at once while it runs.
    private func number(_ caption: String, _ choices: [Int], _ value: KeyPath<TempoRamp, Int>,
                        words: ((Int) -> String)? = nil, change: @escaping (TempoRamp, Int) -> TempoRamp) -> some View {
        let say = words ?? percent
        return PolkaDropdown(caption: text[caption], options: choices.map { PolkaOption(value: $0, title: say($0)) },
                             selection: Binding(get: { tempo.rampNumbers[keyPath: value] },
                                                set: { tempo.rampNumbers = change(tempo.rampNumbers, $0) }))
    }

    /// Where the piece's tempo comes from, in words.
    static func sourceKey(_ source: String) -> String {
        switch source {
        case "player": "polkaPiece.speed.fromPlayer"
        case "inferred": "polkaPiece.speed.inferred"
        default: "polkaPiece.speed.fromNotes"
        }
    }
}

/// «Скорость» in the panel's place, with the row of the place it is about while there is one (B-65: «о месте»).
struct PolkaSpeedPanelHost: View {
    let session: PolkaPieceSession
    let layout: PolkaPiecePanelLayout
    let enterOwn: () -> Void
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    @ObservedObject var selection: SelectionModel

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, enterOwn: @escaping () -> Void, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void) {
        self.session = session
        self.layout = layout
        self.enterOwn = enterOwn
        self.close = close
        self.resize = resize
        selection = session.score.selectionModel
    }

    var body: some View {
        let text = session.text
        let place = selection.selection.map { chosen in
            PolkaPanelPlace(about: text["polkaPiece.aboutPlace"], name: text.count("polkaPiece.barCount", chosen.lastBar - chosen.firstBar + 1),
                            handwritten: false, bars: session.bars(chosen.firstBar, chosen.lastBar))
        }
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.speed"], icon: nil, place: place, text: text,
                            close: close, resize: resize) {
            PolkaSpeedPanel(session: session, enterOwn: enterOwn)
        }
    }
}
