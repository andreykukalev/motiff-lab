import SwiftUI

/// «Звук из видео» (canvas B-152; brief 4.1.13, 7.21; Andrei's answer 4): the video the musician picked, as its
/// sound alone. Its name and length, the sound's wave in one row with the stretch tinted between two brass handles
/// and the sound's line, Play to listen, «Начало здесь» and «Конец здесь» to mark the stretch without dragging,
/// «Взять всё», and «Куда»: a piece of the library or a new piece. The main button writes only that stretch's
/// sound on this iPad and adds it as an ordinary recording. The app shows and keeps no video. All its state is its
/// session's (VideoSoundSession) but the place chosen and the pieces' list open.
struct PolkaVideoSoundDialog: View {
    @ObservedObject var session: VideoSoundSession
    @ObservedObject var intake: PolkaIntake
    @ObservedObject var library: LibraryModel
    let text: UIText
    @State private var chosen: PolkaIntake.Target?
    @State private var picking = false

    var body: some View {
        let place = PolkaIntakeWhere(library: library, chosen: chosen)
        PolkaLibraryDialog(title: text[picking ? "polkaIntake.piece.choose" : "polkaIntake.video.title"], width: PolkaMeasure.videoDialogWidth,
                           close: intake.dismiss) {
            EmptyView()
        } content: {
            if picking {
                PolkaIntakePieceList(place: place, text: text, offersNew: true) { target in
                    chosen = target
                    picking = false
                }
            } else {
                inside(place)
            }
        } footer: {
            PolkaLibraryDialogButtons {
                if picking {
                    Button(text["polkaIntake.piece.back"]) { picking = false }.buttonStyle(.polka(.normal))
                } else {
                    PolkaIntakeButtons(target: place.target, busy: intake.busy, text: text,
                                       action: text[session.isWhole ? "polkaIntake.video.addAll" : "polkaIntake.video.add"],
                                       unavailable: session.state == .ready ? nil : text["polkaIntake.video.reading"],
                                       cancel: intake.dismiss) {
                        Task { await intake.takeSound(of: session, named: soundName, to: place.target, in: library) }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-video-sound")
        .task { await session.appeared() }
        .onDisappear { session.close() }
        .onChange(of: session.state) { _, state in
            // A video whose sound cannot be taken is said plainly, as a protected track is (B-150).
            if case .refused(let refusal) = state { intake.refuse(video: session, refusal) }
        }
    }

    private func inside(_ place: PolkaIntakeWhere) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            PolkaIntakeCard(name: name, detail: detail)
            Text(text["polkaIntake.video.how"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            PolkaVideoSoundWave(session: session, text: text)
            PolkaVideoSoundControls(session: session, text: text)
            HStack(spacing: PolkaSpace.md) {
                Text(text["polkaIntake.where"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                PolkaIntakePieceField(title: place.piece?.title ?? text["polkaIntake.newPiece"], detail: place.piece?.composer,
                                      text: text) { picking = true }
            }
        }
    }

    /// «Видео из «Фото», 15 декабря», or the file's name for a video that came as a file.
    private var name: String {
        guard session.origin == .photos else { return session.video.lastPathComponent }
        guard let made = session.facts?.made else { return text["polkaIntake.video.fromPhotos.undated"] }
        return text.format("polkaIntake.video.fromPhotos", VideoSoundSession.day(made, language: text.language))
    }

    /// «6:40 · видео в «Фото» не меняется, в приложении его не будет»; the length once it is known.
    private var detail: String {
        let stays = text[session.origin == .photos ? "polkaIntake.video.photosStays" : "polkaIntake.video.fileStays"]
        return session.length > 0 ? SourceLayers.duration(session.length) + " · " + stays : stays
    }

    /// The recording's name: the video's file's, or «Звук из видео, 15 декабря» for one picked in «Фото», whose
    /// file's name says nothing to the musician.
    private var soundName: String {
        guard session.origin == .photos else { return session.video.deletingPathExtension().lastPathComponent }
        guard let made = session.facts?.made else { return text["polkaIntake.video.title"] }
        return text.format("polkaIntake.video.soundName", VideoSoundSession.day(made, language: text.language))
    }
}

/// The wave of a video's sound (canvas B-152): the whole sound in one row, its bars `control-border` and those heard
/// `ink`; the stretch tinted `band` between its `edge` lines, a brass handle at the foot of each to drag; the sound's
/// line with its time over it; the time written under the row. A touch puts the sound there. For VoiceOver the row
/// is one element that says the stretch and moves the sound by a swipe up or down, and each edge is one that the
/// same swipe moves by a second.
struct PolkaVideoSoundWave: View {
    @ObservedObject var session: VideoSoundSession
    let text: UIText

    private let look = PolkaRecordingRow.Look.rows
    private var tintHeight: CGFloat { look.height + PolkaSpace.md * 2 }
    private var lineHeight: CGFloat { look.height + PolkaSpace.lg * 2 }

    var body: some View {
        GeometryReader { proxy in
            let rows = RecordingWaveRows(length: session.length, width: proxy.size.width, stretch: max(1, session.length), from: 0)
            VStack(alignment: .leading, spacing: PolkaSpace.sm + PolkaMeasure.placeKnob) {
                row(rows)
                labels(rows)
            }
            .padding(.top, PolkaMeasure.waveFlagHeight + PolkaSpace.lg)
        }
        .frame(height: PolkaMeasure.waveFlagHeight + PolkaSpace.lg + look.height + PolkaSpace.sm + PolkaMeasure.placeKnob + PolkaSize.touchMin / 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-video-wave")
    }

    private func row(_ rows: RecordingWaveRows) -> some View {
        let whole = session.chosen
        return ZStack(alignment: .leading) {
            if session.state == .ready, let span = rows.span(of: whole, in: 0) {
                RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(PolkaColor.band)
                    .frame(width: span.upperBound - span.lowerBound, height: tintHeight)
                    .offset(x: span.lowerBound)
                edge(at: span.lowerBound)
                edge(at: span.upperBound)
            }
            Rectangle().fill(PolkaColor.controlBorder).frame(height: PolkaSize.lineWidth)
            if let wave = session.wave {
                PolkaRecordingBars(wave: wave, rows: rows, row: 0, heard: false, look: look).equatable()
                PolkaRecordingBars(wave: wave, rows: rows, row: 0, heard: true, look: look).equatable()
                    .mask(alignment: .leading) { Rectangle().frame(width: rows.x(of: session.heard, in: 0)) }
            } else if session.state == .reading {
                Text(text["polkaIntake.video.reading"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                    .frame(maxWidth: .infinity)
            }
            if session.state == .ready { sound(at: rows.x(of: session.heard, in: 0)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: look.height)
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { touch in session.place(at: rows.moment(at: touch.location.x, in: 0)) })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaIntake.video.wave.spoken", SourceLayers.duration(session.length),
                                        SourceLayers.duration(whole.lowerBound), SourceLayers.duration(whole.upperBound)))
        .accessibilityValue(text.format("polkaRecording.position", SourceLayers.duration(session.heard), SourceLayers.duration(session.length)))
        .accessibilityAdjustableAction { direction in
            session.place(at: session.heard + (direction == .increment ? RecordingWave.step : -RecordingWave.step))
        }
        // Over the row, not in it: the row is one element for VoiceOver, and each handle is its own.
        .overlay(alignment: .leading) {
            if session.state == .ready {
                PolkaVideoSoundHandle(session: session, rows: rows, edge: .start, height: tintHeight, text: text)
                PolkaVideoSoundHandle(session: session, rows: rows, edge: .end, height: tintHeight, text: text)
            }
        }
    }

    private func edge(at x: Double) -> some View {
        Rectangle().fill(PolkaColor.edge)
            .frame(width: PolkaMeasure.placeEdge, height: tintHeight)
            .offset(x: x - PolkaMeasure.placeEdge / 2)
    }

    /// The sound's line and its time over it, as a recording's row draws them.
    @ViewBuilder
    private func sound(at x: Double) -> some View {
        Rectangle().fill(PolkaColor.ink)
            .frame(width: PolkaMeasure.soundLine, height: lineHeight)
            .offset(x: x - PolkaMeasure.soundLine / 2)
        Text(SourceLayers.duration(session.heard))
            .polkaText(PolkaType.appLabel).monospacedDigit()
            .foregroundStyle(PolkaColor.paper)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minWidth: PolkaMeasure.waveFlagWidth, minHeight: PolkaMeasure.waveFlagHeight)
            .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
            .fixedSize()
            .frame(width: 0)
            .offset(x: x, y: -(lineHeight + PolkaMeasure.waveFlagHeight) / 2)
    }

    private func labels(_ rows: RecordingWaveRows) -> some View {
        ZStack(alignment: .leading) {
            ForEach(VideoSoundSession.labels(length: session.length, width: rows.width, gap: RecordingWaveRows.labelGap), id: \.self) { moment in
                Text(SourceLayers.duration(moment))
                    .polkaText(PolkaType.caption).monospacedDigit()
                    .foregroundStyle(PolkaColor.textMuted)
                    .fixedSize()
                    .frame(width: 0, alignment: .leading)
                    .offset(x: rows.x(of: moment, in: 0))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }
}

/// A handle of the stretch (canvas B-152: a brass knob at the foot of the edge, in a target 44 wide as tall as the
/// tint): a drag moves the edge with the finger, as far as an edge may go. VoiceOver has it as «Начало участка» or
/// «Конец участка» with its time, moved a second by a swipe up or down; without a drag, «Начало здесь» and «Конец
/// здесь» put the edge where the sound is.
struct PolkaVideoSoundHandle: View {
    @ObservedObject var session: VideoSoundSession
    let rows: RecordingWaveRows
    let edge: RecordingSegment.Edge
    let height: CGFloat
    let text: UIText

    var body: some View {
        let moment = session.moment(of: edge)
        PolkaEdgeKnob(height: height, moment: moment, stretch: rows.stretch(of:)) { session.moveEdge(edge, to: $0) }
            .offset(x: rows.x(of: moment, in: 0) - PolkaSize.touchMin / 2, y: PolkaMeasure.placeKnob / 2)
            .accessibilityElement()
            .accessibilityLabel(text[edge == .start ? "polkaIntake.video.start" : "polkaIntake.video.end"])
            .accessibilityValue(SourceLayers.duration(moment))
            .accessibilityHint(text["polkaIntake.video.edge.hint"])
            .accessibilityAdjustableAction { direction in
                session.moveEdge(edge, to: moment + (direction == .increment ? VideoSoundSession.edgeStep : -VideoSoundSession.edgeStep))
            }
    }
}

/// A brass knob at the foot of an edge (kit rules, «Выбранное место»), in a touch target 44 wide as tall as the tint:
/// a drag hands over where the edge would stand, counted from where it stood as the drag began. The recording's own
/// handle (PolkaRecordingHandle) draws the same knob and is to use this one (track note claude-v20-s2-intake).
struct PolkaEdgeKnob: View {
    let height: CGFloat
    /// Where the edge stands, in milliseconds.
    let moment: Int
    /// The milliseconds a drag of that many points is.
    let stretch: (Double) -> Int
    let move: (Int) -> Void
    @State private var dragFrom: Int?

    var body: some View {
        let drag = DragGesture()
            .onChanged { drag in
                let from = dragFrom ?? moment
                dragFrom = from
                move(from + stretch(drag.translation.width))
            }
            .onEnded { _ in dragFrom = nil }
        Circle().fill(PolkaColor.brass)
            .overlay { Circle().strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeKnobBorder) }
            .frame(width: PolkaMeasure.placeKnob, height: PolkaMeasure.placeKnob)
            .frame(width: PolkaSize.touchMin, height: height + PolkaMeasure.placeKnob, alignment: .bottom)
            .contentShape(Rectangle())
            .gesture(drag)
    }
}

/// Under the wave (canvas B-152): Play with the sound's time and «слушаете участок» while the stretch plays,
/// «Начало здесь» and «Конец здесь», then the stretch in words, «2:10–3:05 · 55 с», and «Взять всё». In one line
/// where it fits, else in two.
struct PolkaVideoSoundControls: View {
    @ObservedObject var session: VideoSoundSession
    let text: UIText

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.md) {
                listening
                Spacer(minLength: PolkaSpace.md)
                stretch
            }
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                listening
                stretch
            }
        }
    }

    private var waits: String? {
        session.state == .ready ? nil : text["polkaIntake.video.reading"]
    }

    private var listening: some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaPlayButton(playing: session.playing, title: text[session.playing ? "polkaPiece.pause" : "polkaIntake.video.listen"],
                            unavailable: waits, action: session.play)
                .accessibilityIdentifier("ml-video-play")
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(SourceLayers.duration(session.heard)).polkaText(PolkaType.label).monospacedDigit().foregroundStyle(PolkaColor.ink)
                if session.hearsStretch {
                    Text(text["polkaIntake.video.hearsStretch"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                }
            }
            .accessibilityElement(children: .combine)
            Button(text["polkaIntake.video.startHere"]) { session.markEdge(.start) }
                .buttonStyle(.polka(.normal))
                .polkaUnavailable(waits)
                .accessibilityLabel(text["polkaIntake.video.startHere.spoken"])
                .accessibilityInputLabels([text["polkaIntake.video.startHere"]])
                .accessibilityIdentifier("ml-video-start-here")
            Button(text["polkaIntake.video.endHere"]) { session.markEdge(.end) }
                .buttonStyle(.polka(.normal))
                .polkaUnavailable(waits)
                .accessibilityLabel(text["polkaIntake.video.endHere.spoken"])
                .accessibilityInputLabels([text["polkaIntake.video.endHere"]])
                .accessibilityIdentifier("ml-video-end-here")
        }
    }

    private var stretch: some View {
        HStack(spacing: PolkaSpace.md) {
            HStack(spacing: PolkaSpace.sm) {
                Text(text["polkaIntake.video.stretch"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                Text(span).polkaText(PolkaType.label).monospacedDigit().foregroundStyle(PolkaColor.ink)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ml-video-stretch")
            Button(text["polkaIntake.video.all"], action: session.takeAll)
                .buttonStyle(.polka(.normal))
                .polkaUnavailable(waits ?? (session.isWhole ? text["polkaIntake.video.all.isAll"] : nil))
                .accessibilityIdentifier("ml-video-all")
        }
    }

    /// «2:10–3:05 · 55 с»; a stretch of a minute or more says its length as a time.
    private var span: String {
        let chosen = session.chosen
        let ends = text.format("polkaRecording.span", SourceLayers.duration(chosen.lowerBound), SourceLayers.duration(chosen.upperBound))
        let length = session.chosenSeconds.map { text.format("polkaIntake.video.seconds", String($0)) } ?? SourceLayers.duration(chosen.count)
        return ends + " · " + length
    }
}
