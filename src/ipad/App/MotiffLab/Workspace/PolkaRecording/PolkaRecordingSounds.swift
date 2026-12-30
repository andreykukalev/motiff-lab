import Combine
import UIKit

/// Listening by one sound (kit rules, «Запись: подбор на слух»; canvas ZV-13, ZV-15, ZV-35, ZV-39): the sounds of the recording that show
/// at the scale it is drawn at, each a hump of the wave with a dot at its start, and the one chosen while the plate «Один звук» is open,
/// which comes again after two seconds of silence. The starts are a machine's hearing (`RecordingNotes`) and show as they are heard, those
/// on the screen first; which of them show is `RecordingAttacks`' rule, how one sounds `RecordingOneSound`'s. It asks for the notes while
/// the screen is there and lets go when it is not.
@MainActor
final class PolkaRecordingSounds: ObservableObject {
    /// The sounds that show, in the order of the recording.
    @Published private(set) var shown = RecordingHumps.none
    /// The wave with each of them one hump; nil until the levels are read.
    @Published private(set) var wave: RecordingWave?
    /// The sound comes again by itself.
    @Published private(set) var again = true
    /// The start of the sound the musician chose; nil with the plate closed. Farther away, where that start does not show, the sound it
    /// went into is the chosen one, and closer it is itself again.
    @Published private var anchor: Int?
    private var levels: RecordingWave?
    private var attacks = RecordingAttacks.none
    private var notes: RecordingNotes?
    private var hearing: AnyCancellable?
    private var taking: Task<Void, Never>?
    /// The app is away, or the screen has gone.
    private var away = false
    private var following: Set<AnyCancellable> = []
    private let player: RecordingPlayer
    private let sheet: PolkaRecordingSheet
    private let text: UIText

    /// How often the wave moved is told to the hearing, in milliseconds: it goes on by windows of seconds.
    private static let looks = DispatchQueue.SchedulerTimeType.Stride.seconds(RecordingWaveRows.followEvery)

    init(player: RecordingPlayer, sheet: PolkaRecordingSheet, text: UIText) {
        self.player = player
        self.sheet = sheet
        self.text = text
        sheet.$layout.sink { [weak self] in self?.lay($0.rows) }.store(in: &following)
        sheet.objectWillChange.merge(with: sheet.scrolling.objectWillChange)
            .throttle(for: Self.looks, scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] in self?.look() }.store(in: &following)
        // Another segment, or none: the plate over the one before goes.
        player.$segment.dropFirst().sink { [weak self] _ in self?.close() }.store(in: &following)
    }

    // MARK: - What was heard

    /// The recording's sound has opened.
    func take(_ heard: RecordingNotes) {
        notes?.rest(.sounds)
        notes = heard
        hearing = heard.$windows.sink { [weak self] in self?.take($0) }
        look()
    }

    /// The recording's levels are read.
    func take(_ read: RecordingWave?) {
        levels = read
        wave = read?.humped(shown)
    }

    func rest() {
        away = true
        notes?.rest(.sounds)
    }

    func wake() {
        away = false
        look()
    }

    private func look() {
        guard !away, let view = sheet.shown else { return }
        notes?.look(at: Int(view.lowerBound)..<Int(view.upperBound), for: .sounds)
    }

    /// The starts of the windows heard so far, found off the main thread.
    private func take(_ windows: [Int: RecordingNotesStore.Window]) {
        taking?.cancel()
        guard !windows.isEmpty else { return }
        let length = player.length
        taking = Task { [weak self] in
            let found = await Task.detached(priority: .userInitiated) { RecordingAttacks(windows: windows.mapValues(\.spans), length: length) }.value
            guard !Task.isCancelled, let self else { return }
            attacks = found
            lay(sheet.layout.rows)
        }
    }

    /// The sounds that show on these rows. The one chosen may have grown or shrunk: its band and label change at once, what is heard after
    /// the round under way.
    private func lay(_ rows: RecordingWaveRows) {
        guard rows.length > 0 else { return }
        let now = attacks.shown(apart: rows.stretch(of: Double(PolkaBehavior.humpMin)))
        guard now != shown else { return }
        let was = chosen
        shown = now
        wave = levels?.humped(now)
        if let chosen, chosen != was { player.change(one: chosen) }
    }

    // MARK: - The plate

    var open: Bool { anchor != nil }

    /// The sound chosen, while the plate is open.
    var chosen: Range<Int>? { anchor.flatMap(shown.nearest) }

    /// The moment by which every key of the sound chosen was struck, for the keyboard: the cursor stands before the last of a chord's.
    var struck: Int? { chosen.map { min($0.lowerBound + RecordingAttacks.nearest, $0.upperBound) - 1 } }

    /// Whether a sound starts in the segment, so that it can be listened to by one.
    func start(in segment: Range<Int>) -> Bool { !shown.starts(in: segment).isEmpty }

    /// «Слушать по одному звуку»: the plate opens and the sound under the cursor comes again and again.
    func show() {
        guard let sound = shown.nearest(to: player.heard) else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        again = true
        choose(sound)
    }

    /// The cross, and anything that is about another place: no plate, silence, the cursor where it is.
    func close() {
        guard open else { return }
        player.leaveOne()
        anchor = nil
    }

    /// A touch of the wave with the plate open: the sound under it, also the same one, is heard at once. False where nothing starts
    /// before it, and the plate is closed.
    func take(at moment: Int) -> Bool {
        guard open else { return false }
        guard let sound = shown.hump(at: moment) else {
            close()
            return false
        }
        choose(sound)
        return true
    }

    func neighbour(later: Bool) -> Range<Int>? {
        chosen.flatMap { later ? shown.next(after: $0.lowerBound) : shown.previous(before: $0.lowerBound) }
    }

    /// The plate's arrows: the sound after or before, also past the segment's edges; nothing where there is none.
    func step(later: Bool) {
        guard let sound = neighbour(later: later) else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        choose(sound)
    }

    /// Play and pause of the bar: the sound with its silences stops, or is heard from its start.
    func press() {
        guard let chosen else { return }
        if player.state == .playing { player.leaveOne() } else { player.hear(one: chosen, again: again) }
    }

    /// «Повторять звук»: turned on while nothing sounds, it is heard at once; off, what sounds plays to its end.
    func toggleAgain() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        again.toggle()
        if again, player.state == .stopped { press() } else { player.comes(again: again) }
    }

    /// The sound is chosen and heard, the cursor at its start, the wave where it shows. Changes the player's place and transport.
    private func choose(_ sound: Range<Int>) {
        anchor = sound.lowerBound
        player.hear(one: sound, again: again)
        sheet.show(sound.lowerBound)
        UIAccessibility.post(notification: .announcement, argument: words(of: sound))
    }

    /// The sound for VoiceOver: where it starts and how long it is.
    func words(of sound: Range<Int>) -> String {
        text.format("polkaRecording.sound.spoken", PolkaWaveLabels.exact(sound.lowerBound, text),
                    PolkaWaveLabels.length(from: sound.lowerBound, to: sound.upperBound, text))
    }

    // MARK: - The segment's edges

    /// Where an edge led to a moment stands: at a sound's start no farther than `onset-snap-drag`, else there.
    func snapped(_ moment: Int) -> Int {
        shown.start(near: moment, within: sheet.layout.rows.stretch(of: Double(PolkaBehavior.onsetSnapDrag))) ?? moment
    }

    /// The start of the sound beside an edge, after it or before it; nil where there is none.
    func start(beside edge: Int, later: Bool) -> Int? {
        (later ? shown.next(after: edge) : shown.previous(before: edge))?.lowerBound
    }
}
