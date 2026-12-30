import Combine
import SwiftUI

/// The plaque of recording oneself (canvas TL-02; kit rules 30.12, «Запись себя»; behavior.ru.md, part 10): while a take is counted or recorded and its card is
/// not in view, what goes on, the time, «Пауза» and «Стоп», all of one width; then the take made (`made`): how long it is, to hear it, «Ещё раз» and the × that takes only
/// the plaque away. Its name opens the card (`open`). The frame gives it its place at the notes' top right corner, with the notes lower while it is
/// there (PolkaPieceFrame); PolkaTakePlaqueReader says when that is.
struct PolkaTakePlaque: View {
    @ObservedObject var takes: PolkaTakes
    let made: PolkaTakes.Made?
    let text: UIText
    let open: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaTakeMeasure.plaqueRadius)
        // In a narrow window the signs alone.
        ViewThatFits(in: .horizontal) {
            parts(worded: true)
            parts(worded: false)
        }
        .frame(height: PolkaSize.recordPlaque)
        .background(PolkaColor.paper)
        .clipShape(shape)
        .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaTakeMeasure.plaqueLine).allowsHitTesting(false) }
        .polkaShadow(PolkaShadow.cue)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .polkaCatches(overNotes: true)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.takes"])
        .accessibilityIdentifier("ml-takes-plaque")
    }

    private func parts(worded: Bool) -> some View {
        HStack(spacing: 0) {
            if let made { ready(made, worded) } else { going(worded) }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    // MARK: - A take on its way

    @ViewBuilder private func going(_ worded: Bool) -> some View {
        let stage = takes.run.stage, waits = takes.pauseWaits(text)
        name(text[stage.words(count: "polkaPiece.takes.plaque.count", recording: "polkaPiece.takes.plaque.recording", paused: "polkaPiece.takes.plaque.paused")],
             worded ? PolkaTakeMeasure.plaqueName : nil) {
            if takes.recording, !takes.paused {
                Circle().fill(PolkaColor.danger)
            } else {
                Circle().strokeBorder(PolkaColor.danger, lineWidth: PolkaTakeMeasure.recordRing)
            }
        }
        time(PolkaTakeTime(run: takes.run, beats: takes.run.beats, counted: nil, text: text))
        button(text[takes.paused ? "polkaPiece.takes.goOn" : "polkaPiece.takes.stand"], "ml-takes-plaque-pause", waits: waits, action: takes.togglePause) {
            PolkaTakePauseSign(paused: takes.paused)
        }
        button(text[takes.counting ? "polkaPiece.countIn.cancel" : "polkaPiece.takes.stop"], "ml-takes-plaque-stop", action: takes.stopOnPlaque) {
            RoundedRectangle(cornerRadius: PolkaTakeMeasure.plaqueStopRadius).fill(PolkaColor.danger)
                .frame(width: PolkaTakeMeasure.plaqueSign, height: PolkaTakeMeasure.plaqueSign)
        }
    }

    // MARK: - The take made

    @ViewBuilder private func ready(_ made: PolkaTakes.Made, _ worded: Bool) -> some View {
        let named = PolkaTakes.name(made.take, text), playing = takes.playing == made.take.id
        name(named, worded ? PolkaTakeMeasure.plaqueNameMade : nil) { PolkaIcon(.mic, size: PolkaTakeMeasure.plaqueSign) }
        time(Text(SourceLayers.duration(made.take.milliseconds)).monospacedDigit().opacity(made.kept ? 1 : 0))
        button(text.format(playing ? "polkaPiece.takes.pause" : "polkaPiece.takes.listen", named), "ml-takes-plaque-play",
               waits: made.kept ? nil : text["polkaPiece.takes.keeping"], action: { takes.play(made.take) }) {
            PolkaIcon(playing ? .pause : .play, size: PolkaTakeMeasure.plaqueSign)
        }
        button(text["polkaPiece.takes.again"], "ml-takes-plaque-again", action: takes.again) {
            HStack(spacing: PolkaSpace.sm) {
                Circle().fill(PolkaColor.danger).frame(width: PolkaTakeMeasure.plaqueDot, height: PolkaTakeMeasure.plaqueDot)
                if worded { Text(text["polkaPiece.takes.again"]).polkaText(PolkaType.label) }
            }
        }
        button(text["polkaPiece.takes.closePlaque"], "ml-takes-plaque-close", action: takes.closeMade) { PolkaIcon(.x, size: PolkaTakeMeasure.plaqueSign) }
    }

    // MARK: - Its parts

    /// The state or the take's name with its sign, which opens the card; `width` nil: the sign alone.
    private func name(_ words: String, _ width: CGFloat?, @ViewBuilder sign: () -> some View) -> some View {
        Button(action: open) {
            HStack(spacing: PolkaSpace.sm) {
                sign().frame(width: PolkaTakeMeasure.plaqueDot, height: PolkaTakeMeasure.plaqueDot)
                if width != nil { Text(words).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink) }
                PolkaIcon(.right, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.textMuted)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minWidth: width ?? PolkaTakeMeasure.plaqueButton, maxHeight: .infinity)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        .accessibilityLabel(text.format("polkaPiece.takes.plaque.open", words))
        .accessibilityIdentifier("ml-takes-plaque-name")
    }

    private func time(_ shown: some View) -> some View {
        shown.polkaText(PolkaType.tempo.sized(PolkaTakeMeasure.plaqueNumber)).foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.md)
            .frame(minWidth: PolkaTakeMeasure.plaqueTime, maxHeight: .infinity)
            .overlay(alignment: .leading) { divider }
    }

    private func button(_ said: String, _ id: String, waits: String? = nil, action: @escaping () -> Void, @ViewBuilder sign: () -> some View) -> some View {
        Button(action: action) {
            sign().padding(.horizontal, PolkaTakeMeasure.plaqueEnd).frame(minWidth: PolkaTakeMeasure.plaqueButton, maxHeight: .infinity)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        .polkaUnavailable(waits)
        .overlay(alignment: .leading) { divider }
        .accessibilityLabel(said)
        .help(said)
        .accessibilityIdentifier(id)
    }

    private var divider: some View { PolkaColor.line.frame(width: PolkaSize.lineWidth).allowsHitTesting(false) }
}

/// When the plaque shows (instruction of 30 December, part 10): of a take on its way always but while its card is in view, whatever hides the panels; of a take made till the ×, the
/// card or the next take, and not while the eye (`clean`) or a touch of the paper (`away`), after it came, leaves the notes alone. Only this observes it: the
/// `content`, a screen's frame, is built anew as the plaque comes and goes, and at nothing else of a take.
struct PolkaTakePlaqueReader<Content: View>: View {
    /// nil: nothing is recorded here.
    let takes: PolkaTakes?
    /// The eye leaves the notes alone.
    var clean: AnyPublisher<Bool, Never> = Just(false).eraseToAnyPublisher()
    let away: Bool
    /// The takes' panel is open.
    let listed: Bool
    let text: UIText
    let open: () -> Void
    @ViewBuilder let content: (PolkaFramePlaque?) -> Content
    @State private var going = false
    @State private var made: PolkaTakes.Made?
    @State private var closed = false
    @State private var hidden = false

    /// What the plaque shows, if it does.
    enum Shown { case going, made }

    nonisolated static func shown(going: Bool, made: Bool, listed: Bool, away: Bool, hidden: Bool) -> Shown? {
        if listed, !away { return nil }
        if going { return .going }
        return made && !hidden ? .made : nil
    }

    var body: some View {
        let shown = Self.shown(going: going, made: made != nil, listed: listed, away: away, hidden: hidden)
        content(takes.flatMap { takes in
            shown.map { PolkaFramePlaque(PolkaTakePlaque(takes: takes, made: $0 == .made ? made : nil, text: text, open: open)) }
        })
            .onReceive(takes?.run.$stage.map { $0 != .none }.eraseToAnyPublisher() ?? Just(false).eraseToAnyPublisher()) { if $0 != going { going = $0 } }
            .onReceive(takes?.$made.eraseToAnyPublisher() ?? Just(nil).eraseToAnyPublisher()) { now in
                if now?.take.id != made?.take.id { hidden = false }
                if now != made { made = now }
            }
            .onReceive(clean) { if $0 != closed { closed = $0 } }
            .onChange(of: away || closed) { _, alone in hidden = alone }
            // The card lists the take the plaque offered, and shows what went wrong.
            .onChange(of: listed && !away, initial: true) { _, seen in
                takes?.listed = seen
                if seen { takes?.closeMade() }
            }
    }
}
