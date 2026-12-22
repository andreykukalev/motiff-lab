import SwiftUI

/// «Записать себя» (canvas O-03, B-20; brief 4.9.6; kit rules, «Самозапись (O-03)»): the record button for the chosen
/// place, then that place's takes, the newest first, each with its Play, when it was recorded, how long it is, its wave
/// and «Ещё» (compare with the notes' sound, delete); with two takes or more of the place's own stretch, «Новый и
/// прежний подряд» above them. At its foot the lock, a button that shows where the takes are kept («у фразы 2» at an
/// own phrase) and that the app does not rate or compare them. No score, no count, no praise (rule 19). With no place
/// the panel says so with the way to choose one (PolkaNoPlaceLine) in the record card's place. While a take is
/// recorded the button stops it and the card shows the time; a microphone that is not allowed says so with the way
/// to Settings right there.
struct PolkaTakesPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    @ObservedObject var takes: PolkaTakes
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    @Environment(\.openURL) private var openURL
    @State private var keptShown = false

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        takes = session.tools.takes
        self.layout = layout
        self.close = close
        self.resize = resize
    }

    private var text: UIText { session.text }

    /// The place as VoiceOver's name of the record button says it: «фраза 2», else its bars in words, «такты 5–8».
    private var placeWords: String? {
        selection.selection.map { chosen in
            session.placeName(chosen)?.lowercased(with: Locale(identifier: text.language))
                ?? session.placeWords.spoken(chosen.firstBar, chosen.lastBar)
        }
    }

    /// The card's words (O-03): «Сыграть фразу 2», «Сыграть часть 2б», else its bars as the screen writes them,
    /// «Сыграть 5–8».
    private var playWords: String {
        guard let chosen = selection.selection else { return "" }
        return ownWords("polkaPiece.takes.play") ?? text.format("polkaPiece.takes.play", session.placeWords.bars(chosen.firstBar, chosen.lastBar))
    }

    /// The words of `key` for a place that is the musician's own phrase or part, by its number («Сыграть фразу 2»,
    /// «…у части 2б…»: the key's `.phrase` or `.part`); nil for any other place.
    private func ownWords(_ key: String) -> String? {
        guard let own = PolkaHiddenNotes.ownName(of: selection.selection, in: selection.phrases) else { return nil }
        return text.format(key + (own.contains(where: \.isLetter) ? ".part" : ".phrase"), own)
    }

    /// Why no take can be recorded: a piece shown over another, which keeps none.
    private var waits: String? {
        takes.piece == nil ? text["polkaPiece.takes.shownOnly"] : nil
    }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.takes"], icon: .mic,
                            place: selection.selection.map { session.panelPlace($0) }, text: text,
                            close: close, resize: resize) {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                // With no place there is nothing to record: the way to choose one stands where the card does (E-rule19-2).
                if selection.selection == nil, waits == nil { PolkaNoPlaceLine(session: session) } else { recordCard }
                if let problem = takes.problem { problemLine(problem) }
                if !takes.takes.isEmpty { list }
                footnote
            }
            .accessibilityIdentifier("ml-takes-panel")
        }
    }

    // MARK: - Recording

    private var recordCard: some View {
        let name = takes.recording ? text["polkaPiece.takes.stop"]
            : text.format("polkaPiece.takes.record", placeWords ?? "")
        return HStack(spacing: PolkaSpace.lg) {
            Button(action: takes.toggleRecording) {
                ZStack {
                    Circle().strokeBorder(waits == nil ? PolkaColor.ink : PolkaColor.nodata, lineWidth: PolkaMeasure.takeRecordRing)
                    if takes.recording {
                        RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(PolkaColor.danger)
                            .frame(width: PolkaSpace.xl, height: PolkaSpace.xl)
                    } else {
                        Circle().fill(waits == nil ? PolkaColor.danger : PolkaColor.nodata)
                            .frame(width: PolkaMeasure.takeRecordDot, height: PolkaMeasure.takeRecordDot)
                    }
                }
                .frame(width: PolkaMeasure.takeRecordButton, height: PolkaMeasure.takeRecordButton)
                .background(PolkaColor.paper, in: Circle())
                .contentShape(Circle())
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaMeasure.takeRecordButton / 2))
            .polkaUnavailable(waits)
            .accessibilityLabel(name)
            .help(name)
            .accessibilityIdentifier("ml-takes-record")
            recordWords
        }
        .padding(.vertical, PolkaSpace.sm)
        .padding(.horizontal, PolkaSpace.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(PolkaTakeCard())
    }

    /// Beside the button: «Сыграть фразу 2»; while a take is recorded, «Идёт запись» and the time; in a piece shown
    /// over another, why no take is made here.
    @ViewBuilder private var recordWords: some View {
        if let since = takes.recordingSince {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(text["polkaPiece.takes.recording"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                TimelineView(.periodic(from: since, by: 1)) { moment in
                    Text(SourceLayers.duration(Int(moment.date.timeIntervalSince(since)) * RecordingWaveRows.second))
                        .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
                }
                .accessibilityHidden(true)
            }
        } else {
            Text(waits ?? playWords)
                .polkaText(PolkaType.label).foregroundStyle(waits == nil ? PolkaColor.ink : PolkaColor.textMuted)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(waits == nil)
        }
    }

    /// What went wrong, in a line under the card, with the way on right there: «Открыть Настройки» for a microphone
    /// that is not allowed.
    private func problemLine(_ problem: PolkaTakes.Problem) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text["polkaPiece.takes.problem.\(problem.words)"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                Button(text["polkaPiece.takes.openSettings"]) { openURL(settings) }
                    .buttonStyle(.polka(.normal, place: .panel))
            }
        }
        .padding(.horizontal, PolkaSpace.xs)
        .accessibilityIdentifier("ml-takes-problem")
    }

    // MARK: - The takes

    @ViewBuilder private var list: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(selection.selection.flatMap { session.placeName($0) } ?? text["polkaPiece.takes.heading"])
                .polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted).lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            PolkaRule()
        }
        .padding(.top, PolkaSpace.xs)
        if takes.newAndPrevious != nil {
            PolkaMoreItem(title: text["polkaPiece.takes.both"], sign: .icon(.swap), close: {}, action: takes.playNewAndPrevious)
                .polkaUnavailable(takes.recording ? text["polkaPiece.takes.recording"] : nil)
                .modifier(PolkaTakeCard())
                .accessibilityIdentifier("ml-takes-both")
        }
        ForEach(takes.takes) { take in
            PolkaTakeRow(take: take, wave: takes.waves[take.id], playing: takes.playing == take.id,
                         waits: takes.recording ? text["polkaPiece.takes.recording"] : nil, text: text,
                         play: { takes.play(take) }, compare: { takes.compare(take) }, remove: { takes.remove(take) },
                         hearClick: { takes.hearClick($0, of: take) })
        }
    }

    /// The lock at the panel's foot (O-03): a touch shows where the takes are kept, at an own phrase or part by its
    /// number («у фразы 2»), and that the app does not rate them; VoiceOver reads the words on the lock.
    private var footnote: some View {
        let words = ownWords("polkaPiece.takes.note") ?? text["polkaPiece.takes.note"]
        return VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            PolkaInfoButton(detail: words, shown: $keptShown, icon: .lock)
            if keptShown { PolkaInfoText(detail: words).padding(.horizontal, PolkaSpace.xs) }
        }
        .padding(.top, PolkaSpace.md)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words)
        .accessibilityIdentifier("ml-takes-kept")
    }
}

private extension PolkaTakes.Problem {
    /// The end of the problem's key in the words.
    var words: String {
        switch self {
        case .denied: "denied"
        case .failed: "failed"
        case .notKept: "notKept"
        case .unreadable: "unreadable"
        }
    }
}

/// The ground of a row of the takes' panel (O-03): `paper` in a `line` frame, corners `radius.lg`.
private struct PolkaTakeCard: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        content
            .background(PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth).allowsHitTesting(false) }
    }
}

/// A take's row (O-03): Play in a ring of 44, when it was recorded over how long it is (and «с метрономом» for a take
/// recorded with it, B-48), its wave, and «Ещё».
private struct PolkaTakeRow: View {
    let take: Take
    let wave: RecordingWave?
    let playing: Bool
    /// Why the take cannot be heard now (a take is being recorded).
    let waits: String?
    let text: UIText
    let play: () -> Void
    let compare: () -> Void
    let remove: () -> Void
    /// «Слышать щелчок» turned on or off, for a take recorded with the metronome.
    let hearClick: (Bool) -> Void
    @State private var moreOpen = false

    var body: some View {
        let when = PolkaTakes.when(take.recorded, text)
        let time = SourceLayers.duration(take.milliseconds)
        let length = take.click == nil ? time : text.format("polkaPiece.takes.withMetronome", time)
        HStack(spacing: PolkaSpace.sm) {
            Button(action: play) {
                PolkaIcon(playing ? .pause : .play, size: PolkaMeasure.iconLarge)
                    .foregroundStyle(waits == nil ? PolkaColor.ink : PolkaColor.nodata)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                    .overlay { Circle().strokeBorder(waits == nil ? PolkaColor.ink : PolkaColor.nodata, lineWidth: 2) }
                    .contentShape(Circle())
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.touchMin / 2))
            .polkaUnavailable(waits)
            .accessibilityLabel(text.format(playing ? "polkaPiece.takes.pause" : "polkaPiece.takes.listen", when))
            .accessibilityValue(length)
            .help(text.format(playing ? "polkaPiece.takes.pause" : "polkaPiece.takes.listen", when))
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(when).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(length).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
            .frame(minWidth: PolkaMeasure.takeNameColumn, alignment: .leading)
            .accessibilityHidden(true)
            if let wave {
                PolkaRecordingBarsShape(heights: wave.columns(Int(PolkaMeasure.takeWaveWidth / PolkaMeasure.waveBarStep)), look: Self.look)
                    .fill(PolkaColor.ink)
                    .frame(width: PolkaMeasure.takeWaveWidth, height: PolkaMeasure.takeWaveHeight)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            more(when)
        }
        .padding(.leading, PolkaSpace.sm)
        .padding(.trailing, PolkaSpace.xs)
        .frame(minHeight: PolkaMeasure.takeRow)
        .modifier(PolkaTakeCard())
        .accessibilityIdentifier("ml-take")
    }

    /// The wave of a take's row: 34 high, the recording wave's bars.
    private static let look = PolkaRecordingRow.Look(height: PolkaMeasure.takeWaveHeight, barStep: PolkaMeasure.waveBarStep,
                                                     barWidth: PolkaMeasure.waveBarWidth)

    /// «Ещё о записи»: compare with the notes' sound, «Слышать щелчок» for a take recorded with the metronome, delete.
    private func more(_ when: String) -> some View {
        let name = text.format("polkaPiece.takes.more", when)
        return Button { moreOpen = true } label: {
            PolkaIcon(.more, size: PolkaMeasure.iconMedium).foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle())
        .accessibilityLabel(name)
        .help(name)
        .polkaPopover(isPresented: $moreOpen) {
            VStack(alignment: .leading, spacing: 0) {
                PolkaMoreItem(title: text["polkaPiece.takes.compare"], sign: .icon(.swap), close: { moreOpen = false }, action: compare)
                    .polkaUnavailable(waits)
                PolkaRule(colour: PolkaColor.hair)
                if let click = take.click {
                    clickRow(click)
                    PolkaRule(colour: PolkaColor.hair)
                }
                PolkaMoreItem(title: text["polkaPiece.takes.delete"], sign: .icon(.trash), close: { moreOpen = false }, action: remove)
            }
            .frame(width: PolkaSize.panelWidth - PolkaSpace.xxl * 2)
        }
    }

    /// «Слышать щелчок» (brief 4.9.6; B-48; the plan's question 2): a switch, only for a take recorded with the
    /// metronome; the menu stays open, so the switch is seen to turn.
    private func clickRow(_ click: TakeClick) -> some View {
        let title = text["polkaPiece.takes.click"]
        return HStack(spacing: PolkaSpace.md) {
            PolkaIcon(.metro, size: PolkaMeasure.moreIcon).foregroundStyle(PolkaColor.ink)
                .frame(width: PolkaMeasure.moreIconTile, height: PolkaMeasure.moreIconTile)
                .background(PolkaColor.surface3, in: Circle())
                .accessibilityHidden(true)
            Text(title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).multilineTextAlignment(.leading)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            PolkaSwitch(isOn: Binding(get: { click.heard }, set: hearClick), name: title, hint: nil)
                .fixedSize()
                .polkaSwitchFrame()
        }
        .frame(maxWidth: .infinity, minHeight: PolkaSize.control, alignment: .leading)
        .padding(.horizontal, PolkaSpace.sm)
        .accessibilityIdentifier("ml-take-click")
    }
}
