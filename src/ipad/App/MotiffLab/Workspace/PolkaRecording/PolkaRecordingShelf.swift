import SwiftUI

/// The bar of a recording's screen (kit rules, «Запись: подбор на слух», «Нижняя панель»; canvas ZV-01, ZV-04, ZV-05, ZV-29): Play, «Цикл»,
/// the arrows to the bookmarks before and after, the segment exactly in the middle of the screen, the speed beside it, and at the end «EQ» and
/// «Клавиши | Волна». One row from `record-wide` on, «EQ» with its word where there is room for it; narrower the segment has a row of its own over the buttons and «Цикл» is its sign alone. What there is nothing
/// for leaves its place empty and nothing moves: the middle with no segment, the arrows with no bookmark. In the
/// narrowest window the arrows are not there: «Закладки» has them. What needs the sound cannot act and says why.
struct PolkaRecordingShelf: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var tempo: RecordingSpeed
    @ObservedObject private var bookmarks: PolkaRecordingBookmarks
    /// Whether the speed's popover is open, kept here, where it stays through a turn of the iPad (E-speed-4).
    @State private var speedOpen = false
    @State private var balanceOpen = false

    init(session: PolkaRecordingSession) {
        self.session = session
        tempo = session.player.tempo
        bookmarks = session.bookmarks
    }

    private var text: UIText { session.text }
    private var player: RecordingPlayer { session.player }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row(worded: true).frame(minWidth: Self.worded, idealWidth: Self.worded, maxWidth: .infinity)
            row(worded: false).frame(minWidth: PolkaRecordMeasure.wide, idealWidth: PolkaRecordMeasure.wide, maxWidth: .infinity)
            rows(edge: PolkaSpace.lg, speed: PolkaRecordMeasure.speed)
                .frame(minWidth: PolkaSize.libraryWordMin, idealWidth: PolkaSize.libraryWordMin, maxWidth: .infinity)
            rows(edge: PolkaSpace.sm, speed: PolkaRecordMeasure.speedNarrow)
                .frame(minWidth: PolkaRecordMeasure.arrows, idealWidth: PolkaRecordMeasure.arrows, maxWidth: .infinity)
            rows(edge: PolkaSpace.sm, speed: PolkaRecordMeasure.speedNarrow, arrows: false).frame(idealWidth: 0, maxWidth: .infinity)
        }
        .polkaCatches(overNotes: true)
        .background(PolkaColor.shelf.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { PolkaRule(colour: PolkaColor.hair).accessibilityHidden(true) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-shelf")
    }

    /// The least width where «EQ» has its word: twice what lies right of the screen's middle.
    private static let worded = PolkaSize.recordRegion
        + 2 * (PolkaRecordMeasure.speed + PolkaRecordMeasure.eq + PolkaRecordMeasure.barGap + 2 * (PolkaRecordMeasure.view + PolkaRecordMeasure.barGap) + PolkaSpace.lg)

    /// One row, the segment in the middle of the screen whatever stands beside it.
    private func row(worded: Bool) -> some View {
        ZStack {
            HStack(spacing: PolkaRecordMeasure.barGap) {
                playButton()
                loopButton(worded: true)
                arrow(later: false)
                arrow(later: true)
            }
            .padding(.leading, PolkaSpace.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            region
            speedButton(PolkaRecordMeasure.speed)
                .offset(x: (PolkaSize.recordRegion + PolkaRecordMeasure.speed) / 2 + PolkaRecordMeasure.barGap)
            HStack(spacing: PolkaRecordMeasure.barGap) {
                equaliser(worded: worded)
                views()
            }
            .padding(.trailing, PolkaSpace.lg)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(height: PolkaSize.recordBarLandscape)
    }

    /// The segment over the buttons; with no `arrows` all but the speed may be as narrow as a finger, for a window of 320.
    private func rows(edge: CGFloat, speed: CGFloat, arrows: Bool = true) -> some View {
        let least = arrows ? nil : PolkaSize.touchMin
        return VStack(spacing: 0) {
            region
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                playButton(least: least)
                Spacer(minLength: 0)
                loopButton(worded: false, least: least)
                Spacer(minLength: 0)
                if arrows {
                    arrow(later: false)
                    Spacer(minLength: 0)
                    arrow(later: true)
                    Spacer(minLength: 0)
                }
                speedButton(speed)
                Spacer(minLength: 0)
                equaliser(worded: false, least: least)
                Spacer(minLength: 0)
                views(least: least ?? PolkaRecordMeasure.view)
            }
        }
        .padding(.horizontal, edge)
        .padding(.vertical, PolkaRecordMeasure.barTop)
        .frame(height: PolkaSize.recordBarPortrait)
    }

    // MARK: - The buttons

    private func playButton(least: CGFloat? = nil) -> some View {
        let sounding = session.sounding
        return PolkaRecordingButton(title: sounding ? text["polkaPiece.pause"] : session.listenTitle, width: PolkaRecordMeasure.play, least: least,
                                    lit: sounding, saysLit: false, unavailable: session.soundWaits, action: session.play) {
            PolkaIcon(sounding ? .pause : .play, size: PolkaRecordMeasure.iconPlay)
        }
        .accessibilityIdentifier("ml-recording-play")
    }

    private func loopButton(worded: Bool, least: CGFloat? = nil) -> some View {
        PolkaRecordingButton(title: text["polkaRecording.repeat.spoken"], width: worded ? PolkaRecordMeasure.loop : PolkaRecordMeasure.signAlone, least: least,
                             lit: session.turns.turn != nil || player.cycle && !session.sounds.open, unavailable: session.soundWaits, action: session.toggleCycle) {
            PolkaIcon(.loop, size: PolkaRecordMeasure.iconLoop)
            if worded { Text(text["polkaRecording.cycle"]) }
        }
        .accessibilityIdentifier("ml-recording-loop")
    }

    /// An arrow to the bookmark after or before the cursor, pale where there is none; its place alone with no bookmark at all.
    @ViewBuilder
    private func arrow(later: Bool) -> some View {
        if bookmarks.entries.isEmpty {
            Color.clear.frame(minWidth: PolkaSize.touchMin, idealWidth: PolkaRecordMeasure.button, maxWidth: PolkaRecordMeasure.button)
                .frame(height: PolkaRecordMeasure.button).accessibilityHidden(true)
        } else {
            PolkaRecordingButton(title: text[later ? "polkaRecording.bookmark.next" : "polkaRecording.bookmark.previous"],
                                 width: PolkaRecordMeasure.button, least: PolkaSize.touchMin,
                                 unavailable: session.soundWaits ?? (bookmarks.neighbour(after: later) != nil ? nil : text[later ? "polkaRecording.bookmark.last" : "polkaRecording.bookmark.first"]),
                                 action: { step(later: later) }) {
                PolkaIcon(later ? .skipnext : .skipprev, size: PolkaRecordMeasure.iconStep)
            }
        }
    }

    private func step(later: Bool) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        bookmarks.chooseNeighbour(after: later)
    }

    /// The speed, kept as any setting of the sound (RecordingWorkKeeper) within music-core's limits.
    private func speedButton(_ width: CGFloat) -> some View {
        PolkaSpeedControl(percent: Binding(get: { tempo.percent }, set: { session.settings.set(.speed($0)) }), text: text,
                          range: session.settings.work?.limits.speeds ?? RecordingSpeed.range,
                          width: width, unavailable: session.soundWaits, isOpen: $speedOpen)
    }

    private func equaliser(worded: Bool, least: CGFloat? = nil) -> some View {
        PolkaRecordingEqualiser(shaping: player.shaping, text: text, worded: worded, least: least, unavailable: session.soundWaits, isOpen: $balanceOpen)
    }

    private func views(least: CGFloat = PolkaRecordMeasure.view) -> some View {
        PolkaRecordingViews(keys: session.keys, text: text, least: least, unavailable: session.soundWaits)
    }

    // MARK: - The segment

    @ViewBuilder private var region: some View {
        Group {
            if session.segmentOpen {
                // It grows behind the cursor (R-06): its words follow the sound as the wave's band does.
                PolkaRecordingFollowing(session: session) { heard in
                    if let words = session.placeWords(at: heard) { PolkaRecordingRegion(session: session, words: words) }
                }
            } else if let words = session.placeWords {
                PolkaRecordingRegion(session: session, words: words)
            } else {
                Color.clear.accessibilityHidden(true)
            }
        }
        .frame(maxWidth: PolkaSize.recordRegion)
        .frame(height: PolkaRecordMeasure.button)
    }
}

/// The segment in the middle of the bar (kit rules, «Участок в панели»; canvas ZV-29, ZV-33): the flag that keeps it as a bookmark or
/// takes the bookmark out, the bookmark's number and name in the musician's hand over its times, or the times alone, and the cross that
/// takes the segment off.
struct PolkaRecordingRegion: View {
    @ObservedObject var session: PolkaRecordingSession
    let words: Words

    struct Words: Equatable {
        /// The bookmark's number and name, «2 дальше»; nil for a segment not kept.
        var mark: String?
        let detail: String
        let spoken: String

        /// `grown`: as far as a segment whose end is open has grown.
        init(_ segment: RecordingSegment, grown: Range<Int>?, mark: String?, text: UIText) {
            let from = PolkaWaveLabels.exact(segment.start, text)
            let drawn = segment.end.map { segment.start..<max(segment.start, $0) } ?? grown ?? segment.start..<segment.start
            detail = text.format("polkaRecording.segment.words", PolkaWaveLabels.exact(drawn.lowerBound, text), PolkaWaveLabels.exact(drawn.upperBound, text),
                                 PolkaWaveLabels.length(from: drawn.lowerBound, to: drawn.upperBound, text))
            guard let end = segment.end.map({ PolkaWaveLabels.exact($0, text) }) else {
                spoken = text.format("polkaRecording.open.spoken", from)
                return
            }
            self.mark = mark
            spoken = mark.map { text.format("polkaRecording.segment.named.spoken", $0, from, end) } ?? text.format("polkaRecording.segment.spoken", from, end)
        }
    }

    var body: some View {
        let text = session.text
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        HStack(spacing: 0) {
            let kept = words.mark != nil
            side(text[kept ? "polkaRecording.bookmark.remove" : "polkaRecording.bookmark.add"], kept ? .save1 : .save0,
                 PolkaRecordMeasure.iconStep, session.bookmarks.toggle)
                .polkaUnavailable(session.bookmarks.flagWaits)
                .accessibilityIdentifier("ml-region-flag")
            VStack(spacing: PolkaSpace.xxs) {
                if let mark = words.mark {
                    Text(mark).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil)
                    Text(words.detail).polkaText(PolkaType.tempoShare.sized(PolkaRecordMeasure.time)).foregroundStyle(PolkaColor.textMuted)
                } else {
                    Text(words.detail).polkaText(PolkaType.label.sized(PolkaRecordMeasure.regionTime)).foregroundStyle(PolkaColor.ink)
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(PolkaRecordMeasure.time / PolkaRecordMeasure.regionTime)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(words.spoken)
            .accessibilityIdentifier("ml-region")
            side(text["polkaRecording.segment.clear"], .x, PolkaRecordMeasure.iconLoop, session.clearSegment)
                .accessibilityIdentifier("ml-region-clear")
        }
        .frame(maxHeight: .infinity)
        .background(PolkaColor.band, in: shape)
        .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeEdge).allowsHitTesting(false) }
    }

    private func side(_ title: String, _ icon: PolkaIconName, _ size: CGFloat, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PolkaIcon(icon, size: size).frame(width: PolkaRecordMeasure.regionSide, height: PolkaRecordMeasure.button)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.xl))
        .accessibilityLabel(title)
        .help(title)
    }
}
