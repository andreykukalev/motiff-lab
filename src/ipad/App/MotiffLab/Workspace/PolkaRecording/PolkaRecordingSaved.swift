import SwiftUI

/// What the recording's session does with the saved segments and marks (version 2.0, stage 2; brief 4.13.10; canvas
/// B-148; Andrei's answer 1 of 16 December; decision record 0042) and with a segment drawn by a finger. The list is
/// music-core's, read and written by the keeper alone (`RecordingWorkKeeper`); the segment in the loop is the player's.
/// Here only the musician's actions and their words: a touch of an entry, «Сохранить выделенное как отрезок»,
/// «Метка», a name given, a removal with its way back, and the finger's segment by the player's own rules.
extension PolkaRecordingSession {
    typealias Entry = RecordingWorkAnswer.Segment

    /// What a name is asked for.
    enum Naming: Equatable {
        /// «Сохранить выделенное как отрезок»: the stretch to save, its name asked at once.
        case saving(Range<Int>)
        /// A saved segment or a mark named, or named anew.
        case entry(Entry)
    }

    /// A segment being drawn by a finger: the moment the finger was held at, the segment before it, whether the sound
    /// was playing (it waits while the finger draws) and whether the finger has moved yet.
    struct Drawing: Equatable {
        let anchor: Int
        let before: RecordingSegment?
        var resumes = false
        var drew = false
    }

    // MARK: - The list

    /// The saved segments and marks in the order of the recording; none until they are read.
    var entries: [Entry] {
        settings.work?.segments ?? []
    }

    /// The saved segment that is in the loop now; nil for a segment not saved.
    var current: Entry? {
        settings.work?.saved(as: player.segment, length: player.length)
    }

    /// Why no segment or mark can be saved, named or removed: the piece was opened to read (a later version's file),
    /// or what it keeps of the recording could not be read. Nil when they can.
    var keepsNothing: String? {
        if settings.readOnly { return text["polkaRecording.saved.readOnly"] }
        return settings.work == nil ? text["polkaRecording.saved.unread"] : nil
    }

    /// Why «Сохранить выделенное как отрезок» cannot act: the sound, the piece, no segment with both ends, or the
    /// segment in the loop is a saved one already.
    var cannotSave: String? {
        if let waits = soundWaits ?? keepsNothing { return waits }
        if wholeSegment == nil { return text["polkaRecording.repeat.needsSegment"] }
        return current == nil ? nil : text["polkaRecording.saved.isSaved"]
    }

    // MARK: - A touch of an entry

    /// A touch of a saved segment in «Отрезки» or of its flag on the wave: it is the segment in the loop, «Повтор» is
    /// on and it sounds from its start at the speed set (B-148), the press marked as Play's (`play.sound`). A touch of
    /// a mark: the sound goes to its point, and plays on from there when it plays (Andrei's answer 1).
    func open(_ entry: Entry) {
        guard sound == .ready else { return }
        guard let segment = entry.segment else { return place(at: entry.startMs) }
        let before = player.segment
        player.hold(segment: segment)
        player.turnRepeatOn()
        if let start = player.segment?.start { place(at: start) }
        tellTaken(before)
        if player.state == .stopped { play() }
    }

    // MARK: - Saving and naming

    /// «Сохранить выделенное как отрезок»: the name is asked at once, and may be left for later.
    func askToSave() {
        guard cannotSave == nil, let whole = wholeSegment else { return }
        naming = .saving(whole)
    }

    /// The name's dialog answered: the stretch is saved under the name, or the entry has the name now; an empty name
    /// is none.
    func name(_ asked: Naming, _ typed: String) {
        let name = typed.isEmpty ? nil : typed
        Task { await keep(asked, as: name) }
    }

    /// Keeps what a name was asked for. A stretch saved is the segment in the loop as music-core holds it, so «Отрезки»
    /// shows it as the one open.
    func keep(_ asked: Naming, as name: String?) async {
        switch asked {
        case .saving(let stretch):
            guard let made = await settings.add(start: stretch.lowerBound, end: stretch.upperBound, name: name) else { return tellNotKept() }
            if wholeSegment == stretch { player.hold(segment: made.segment) }
            show(PolkaPieceSession.Notice(text: text.format("polkaRecording.saved.told.saved", described(made))))
        case .entry(let entry):
            guard name != entry.name else { return }
            if offered?.mark.id == entry.id { offered = nil }
            if await settings.rename(entry, to: name) == nil { tellNotKept() }
        }
    }

    /// «Метка»: a mark where the sound is at this instant, at once and without stopping the sound; its name is offered
    /// by the notice and can be given later in «Отрезки» (Andrei's answer 1). A press that follows another at once is
    /// dropped.
    func addMark() {
        guard sound == .ready, keepsNothing == nil, markPresses.counts(at: ProcessInfo.processInfo.systemUptime) else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        let heard = player.heard
        Task { await mark(at: heard) }
    }

    /// Keeps a mark at a moment and tells of it, with the offer of a name.
    func mark(at moment: Int) async {
        guard let made = await settings.add(start: moment, end: nil, name: nil) else { return tellNotKept() }
        let told = PolkaPieceSession.Notice(text: text.format("polkaRecording.saved.told.marked", SourceLayers.duration(made.startMs)))
        offered = (told.id, made)
        show(told)
    }

    // MARK: - Removing, with the way back

    /// A saved segment or a mark removed from «Отрезки»: told with «Вернуть прежнее» (kit rules, «Уведомление»), so
    /// nothing is asked first. A removed segment that is in the loop stays the segment there.
    func remove(_ entry: Entry) {
        Task { await drop(entry) }
    }

    func drop(_ entry: Entry) async {
        guard let gone = await settings.remove(entry)?.removed else { return tellNotKept() }
        removed = gone
        taken = nil
        let key = gone.isMark ? "polkaRecording.saved.told.removed.mark" : "polkaRecording.saved.told.removed.segment"
        show(PolkaPieceSession.Notice(text: text.format(key, described(gone)), bringsBack: true))
    }

    /// The removed entry back as it was, under its id (`restoreRecordingSegment`).
    func restore(_ entry: Entry) {
        Task { [weak self, settings] in
            if await settings.restore(entry) == nil { self?.tellNotKept() }
        }
    }

    /// What the notice shown offers beside its words when it has no way back: a name for the mark it tells of.
    var offer: PolkaAction? {
        guard let offered, offered.by == notice?.id else { return nil }
        return PolkaAction(title: text["polkaRecording.saved.name.mark"]) { [weak self] in self?.naming = .entry(offered.mark) }
    }

    /// music-core kept nothing of what was asked: said, with what to do.
    private func tellNotKept() {
        show(PolkaPieceSession.Notice(text: keepsNothing ?? text["polkaRecording.saved.told.failed"]))
    }

    // MARK: - A segment drawn by a finger

    /// A finger was held on the wave at a moment (brief 4.13.10: «выделить отрезок на волне пальцем»; kit rules,
    /// «Удержание и ведение»): a segment may follow. Nothing changes until the finger moves. A drawing whose gesture
    /// never told its end is taken back first, as one the system took away (E-recsaved-9): the segment it replaced is
    /// the segment again and a sound it made wait plays on.
    func beginDraw(at moment: Int) {
        endDraw(cancelled: true)
        guard sound == .ready else { return }
        drawing = Drawing(anchor: moment, before: player.segment)
    }

    /// The held finger moved to a moment: the segment lies between where it was held and where it is, in either
    /// order, by the player's rules of the least length and the recording's ends (`RecordingSegment.between`, the
    /// rules of «Отсюда» and «Досюда»). The playing sound waits while the finger draws (E-recsaved-7).
    func draw(to moment: Int) {
        guard var drawn = drawing, drawn.drew || moment != drawn.anchor else { return }
        if !drawn.drew, player.state == .playing {
            player.apply(.press)
            drawn.resumes = true
        }
        drawn.drew = true
        drawing = drawn
        player.draw(drawn.anchor, moment)
    }

    /// The finger lifted: the segment drawn is the segment, «Повтор» comes on as with «Досюда», a sound that waited
    /// goes round it from its start, VoiceOver hears it and a whole segment it replaced has its way back. A gesture the
    /// system took away (`cancelled`) leaves the segment as it was before the finger.
    func endDraw(cancelled: Bool = false) {
        guard let drawn = drawing else { return }
        drawing = nil
        guard drawn.drew else { return }
        if cancelled {
            player.hold(segment: drawn.before)
        } else {
            player.turnRepeatOn()
            if drawn.resumes, let start = player.segment?.start { place(at: start) }
            announceSegment()
            tellTaken(drawn.before)
        }
        if drawn.resumes { play() }
    }

    // MARK: - The words of an entry

    /// An entry's name as the list writes it: the musician's, else what it is, «Отрезок» or «Метка».
    func title(of entry: Entry) -> String {
        entry.name ?? text[entry.isMark ? "polkaRecording.mark" : "polkaRecording.saved.segment"]
    }

    /// Where an entry stands: a segment's ends, «0:12–0:26», a mark's point, «0:42».
    func time(of entry: Entry) -> String {
        guard let end = entry.endMs else { return SourceLayers.duration(entry.startMs) }
        return text.format("polkaRecording.span", SourceLayers.duration(entry.startMs), SourceLayers.duration(end))
    }

    /// An entry as a sentence calls it: its name in quotes, or with no name where it stands.
    func called(_ entry: Entry) -> String {
        entry.name.map { text.format("polkaRecording.saved.quoted", $0) } ?? time(of: entry)
    }

    /// An entry by its name and where it stands, «тема», 0:12–0:26; with no name where it stands alone.
    func described(_ entry: Entry) -> String {
        entry.name == nil ? time(of: entry) : text.format("polkaRecording.saved.described", called(entry), time(of: entry))
    }

    /// What a touch of an entry does, in VoiceOver's words (B-148: «Открыть отрезок «вступление», 0:00–0:12»).
    func touchWords(of entry: Entry) -> String {
        text.format(entry.isMark ? "polkaRecording.saved.goto" : "polkaRecording.saved.open", described(entry))
    }
}
