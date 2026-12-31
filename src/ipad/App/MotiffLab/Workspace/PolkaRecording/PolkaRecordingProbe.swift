#if DEBUG
extension ScreensProbe.Recording {
    /// The recording's screen for the UI tests' probe (`ScreensProbe.recording`): where the sound is and the segment in
    /// milliseconds, «Цикл», whether it plays, the speed, whether the wave is drawn, the milliseconds of a row
    /// and where the rows that show start, the sound as it is heard: the semitones, the cents and what is
    /// brought out, whether the keyboard shows, what is kept: the saved segments and the marks, counted, and the sounds: how many show,
    /// and the one chosen.
    @MainActor
    init(_ session: PolkaRecordingSession) {
        let player = session.player, work = session.settings.work, one = session.sounds.chosen
        let chosen = player.segment.map { held in "\(held.start)-\(held.end.map { String($0) } ?? "open")" } ?? "none"
        let state = " at=\(player.heard) length=\(player.length) sel=\(chosen) loop=\(player.cycle ? 1 : 0)"
            + " playing=\(player.state == .playing ? 1 : 0) tempo=\(player.tempo.percent) wave=\(session.wave == nil ? 0 : 1)"
            + " row=\(session.sheet.layout.rows.rowLength) from=\(Int(session.sheet.shown?.lowerBound ?? 0))"
            + " pitch=\(player.shaping.semitones)/\(player.shaping.cents)"
            + " eq=\(player.shaping.tone.value) bass=\(player.shaping.bassUp ? 1 : 0) keys=\(session.keys.shown ? 1 : 0)"
            + " kept=\(work?.segmentCount ?? 0)/\(work?.markCount ?? 0)"
            + " sounds=\(session.sounds.shown.all.count) one=\(one.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "none")"
        self.init(piece: session.piece.id, ready: session.sound == .ready, state: state)
    }
}
#endif
