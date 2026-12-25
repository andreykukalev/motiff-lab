import SwiftUI

/// «Записать себя» (canvas O-03, B-48; brief 4.9.6; kit rules, «Самозапись (O-03)»): under «Новая запись» the record
/// button for the chosen place, with the metronome's tempo beside it while it clicks, and «Отсчёт» (PolkaCountInCard);
/// then that place's takes, the newest first, each with its Play, when it was recorded, how long it is, its wave and
/// «Ещё» (compare with the notes' sound, delete); with two takes or more of the place's own stretch, «Новый и прежний
/// подряд» above them; under «Внутри фразы 2» the takes of the stretches that lie whole inside the place, the newest
/// first, each captioned with its stretch («Часть 2а», «5–6»; Andrei's answer 1 of 22.12, kit rules 108). At its foot
/// the lock, a button that shows where the takes are kept («у фразы 2» at an own phrase) and that the app does not rate
/// or compare them. No score, no count, no praise (rule 19). With no place the panel says so with the way to choose one
/// (PolkaNoPlaceLine) in the record card's place. While a take is counted the button lets it go, while it is recorded
/// the button stops it and the card shows the time, also when its place is cleared or another is chosen; a microphone
/// that is not allowed says so with the way to Settings right there.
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
                ?? session.address(of: chosen).words(text)
        }
    }

    /// The card's words (O-03): «Записать фразу 2», «Записать часть 2б», else its bars as the screen writes them,
    /// «Записать 5–8».
    private var recordTitle: String {
        guard let chosen = selection.selection else { return "" }
        return ownWords("polkaPiece.takes.recordCard") ?? text.format("polkaPiece.takes.recordCard", session.address(of: chosen).text)
    }

    /// The words of `key` for a place that is the musician's own phrase or part, by its number («Записать фразу 2»,
    /// «…у части 2б…»: the key's `.phrase` or `.part`); nil for any other place.
    private func ownWords(_ key: String) -> String? {
        guard let own = PolkaHiddenNotes.ownName(of: selection.selection, in: selection.phrases) else { return nil }
        return text.format(key + (own.contains(where: \.isLetter) ? ".part" : ".phrase"), own)
    }

    /// Why a take cannot be heard now: another is counted or recorded.
    private var busy: String? {
        takes.recording ? text["polkaPiece.takes.recording"] : takes.counting ? text["polkaPiece.takes.counting"] : nil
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
                if PolkaTakes.saysNoPlace(chosen: selection.selection, recording: takes.recording, keepsTakes: waits == nil) {
                    PolkaNoPlaceLine(session: session)
                } else {
                    PolkaPanelHeading(title: text["polkaPiece.takes.new"])
                    recordCard
                    if waits == nil { PolkaCountInCard(tempo: session.player.tempo, text: text) }
                }
                if let problem = takes.problem { problemLine(problem) }
                if !takes.takes.isEmpty { list }
                footnote
            }
            // A container of its own, else its id takes the place of the rows' (as PolkaToolsPanel).
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ml-takes-panel")
        }
    }

    // MARK: - Recording

    private var recordCard: some View {
        let name = takes.counting ? text["polkaPiece.countIn.cancel"] : takes.recording ? text["polkaPiece.takes.stop"]
            : text.format("polkaPiece.takes.record", placeWords ?? "")
        return HStack(spacing: PolkaSpace.lg) {
            Button(action: takes.toggleRecording) {
                ZStack {
                    Circle().strokeBorder(waits == nil ? PolkaColor.ink : PolkaColor.nodata, lineWidth: PolkaMeasure.takeRecordRing)
                    if takes.recording || takes.counting {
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

    /// Beside the button: what it records (PolkaTakeInvitation); while a take is counted, «Идёт отсчёт», while it is recorded, «Идёт запись» and the time; in a piece shown
    /// over another, why no take is made here.
    @ViewBuilder private var recordWords: some View {
        if let since = takes.recordingSince {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(text["polkaPiece.takes.recording"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                TimelineView(.periodic(from: since, by: 1)) { moment in
                    PolkaTakeTime(since: since, now: moment.date).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
                .accessibilityHidden(true)
            }
        } else if let waits {
            Text(waits)
                .polkaText(PolkaType.label).foregroundStyle(PolkaColor.textMuted)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        } else if takes.counting {
            PolkaTitleAndDetail(title: text["polkaPiece.takes.counting"], detail: text["polkaPiece.takes.counting.detail"])
                .fixedSize(horizontal: false, vertical: true)
        } else {
            PolkaTakeInvitation(title: recordTitle, tempo: session.player.tempo, text: text)
        }
    }

    /// What went wrong, in a line under the card, with the way on right there: «Открыть Настройки» for a microphone
    /// that is not allowed.
    private func problemLine(_ problem: PolkaTakes.Problem) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(problem.said(text)).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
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
        let groups = takes.groups
        if !groups.own.isEmpty {
            let named = selection.selection.flatMap { session.placeName($0) }
            PolkaPanelHeading(title: named ?? text["polkaPiece.takes.heading"], count: named == nil ? groups.own.count : nil)
                .padding(.top, PolkaSpace.xs)
        }
        if takes.newAndPrevious != nil {
            PolkaMoreItem(title: text["polkaPiece.takes.both"], sign: .icon(.swap), close: {}, action: takes.playNewAndPrevious)
                .polkaUnavailable(busy)
                .modifier(PolkaTakeCard())
                .accessibilityIdentifier("ml-takes-both")
        }
        ForEach(groups.own) { row($0, stretch: nil) }
        if !groups.inside.isEmpty, let chosen = selection.selection {
            PolkaPanelHeading(title: ownWords("polkaPiece.takes.inside") ?? text.format("polkaPiece.takes.inside", session.address(of: chosen).text),
                    spoken: ownWords("polkaPiece.takes.inside") == nil
                        ? text.format("polkaPiece.takes.inside.spoken", session.address(of: chosen).words(text)) : nil)
                .padding(.top, PolkaSpace.xs)
                .accessibilityIdentifier("ml-takes-inside")
            ForEach(groups.inside) { take in
                row(take, stretch: PolkaTakes.stretch(of: take, phrases: selection.phrases, beats: session.player.barBeats, text))
            }
        }
    }

    private func row(_ take: Take, stretch: (shown: String, spoken: String)?) -> some View {
        PolkaTakeRow(take: take, stretch: stretch, wave: takes.waves[take.id], playing: takes.playing == take.id,
                     waits: busy, text: text,
                     play: { takes.play(take) }, compare: { takes.compare(take) }, remove: { takes.remove(take) },
                     hearClick: { takes.hearClick($0, of: take) })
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

/// What the record card invites to: «Записать фразу 2», or while the metronome clicks «Сыграйте место под метроном» with
/// what comes first and the tempo of the click (B-48), its own though the notes play now: they stop for the take. For the eye: the button has its own words for VoiceOver, but not
/// the click's tempo, which it reads here.
private struct PolkaTakeInvitation: View {
    let title: String
    @ObservedObject var tempo: TempoSetting
    let text: UIText
    @ObservedObject private var metronome = Metronome.shared
    @ObservedObject private var countIn = CountInSwitch.shared

    var body: some View {
        let mark = TempoReading.mark(metronome.note.sign, String(metronome.byItself))
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(metronome.running ? text["polkaPiece.takes.withClick"] : title).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
            if metronome.running {
                Text(PolkaTempoMark.line([first, text.format("polkaPiece.takes.clickAt", mark)].compactMap { $0 }.joined(separator: " "),
                                         PolkaType.caption))
                    .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([first, text.format("polkaPiece.takes.clickAt", text.perMinute(metronome.byItself, metronome.note))]
            .compactMap { $0 }.joined(separator: " "))
        .accessibilityHidden(!metronome.running)
    }

    /// «Сначала отсчёт, потом запись.»
    private var first: String? {
        countIn.on && PolkaCountIn.unavailable(tempo.reading, text) == nil ? text["polkaPiece.takes.countFirst"] : nil
    }
}

extension PolkaTakes.Problem {
    /// What the musician is told of it.
    func said(_ text: UIText) -> String { text["polkaPiece.takes.problem.\(words)"] }

    /// The end of the problem's key in the words.
    private var words: String {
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
/// recorded with it, B-48), its wave, and «Ещё». A take listed under «Внутри фразы 2» says its own stretch after its
/// length («0:06 · 5–6», «0:06 · с метрономом · Часть 2а»). More lines make the row higher, with the kit's `sm` over and
/// under them.
struct PolkaTakeRow: View {
    let take: Take
    /// The take's stretch where it is not the chosen place's: on the screen and for VoiceOver.
    let stretch: (shown: String, spoken: String)?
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
            .accessibilityValue([stretch?.spoken, length].compactMap { $0 }.joined(separator: ", "))
            .help(text.format(playing ? "polkaPiece.takes.pause" : "polkaPiece.takes.listen", when))
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(when).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                (Text(stretch == nil ? length : length + " · ").foregroundStyle(PolkaColor.textMuted)
                    + Text(stretch?.shown ?? "").foregroundStyle(PolkaColor.ink))
                    .polkaText(PolkaType.caption)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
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
        .padding([.leading, .vertical], PolkaSpace.sm)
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
