import AVFoundation
import Foundation
import os

/// One video whose sound is being taken (2.0 stage 2; brief 4.1.13; canvas B-152): what the iPad knows of its sound,
/// the wave as it is read, the stretch the musician marks (all of it until they mark one), where the sound is while
/// they listen, and the stretch written as a sound's file at the end. «Звук из видео» (PolkaVideoSoundDialog) only
/// draws this and hands the musician's actions in. The video is only read: it is never shown, and a copy the system
/// made of it for the app (a video picked in «Фото», or shared by another app into the app's Inbox) is removed as
/// PolkaIntake leaves it (`close`). Here, outside the «Полка» folders, because it counts time.
@MainActor
final class VideoSoundSession: ObservableObject {
    enum State: Equatable {
        /// The video's sound is being looked at: the dialog is drawn and waits.
        case reading
        case ready
        case refused(RecordingIntake.Refusal)
    }

    /// Where the video came from: «Фото» (the system's picker), or a file another app shared or «Файлы» opened.
    enum Origin: Equatable, Sendable {
        case photos, file
    }

    let video: URL
    let origin: Origin
    /// The copy the system made for the app (the folder of a video picked in «Фото», the Inbox copy of one another app
    /// shared), removed as the session closes; nil for the musician's own file.
    private let temporary: URL?
    @Published private(set) var state = State.reading
    @Published private(set) var facts: VideoSound.Facts?
    /// How loud the sound is along the video; nil until the first of it is read, growing as the rest is.
    @Published private(set) var wave: RecordingWave?
    /// The stretch to take, with both its ends; the whole video until the musician marks one.
    @Published private(set) var stretch = RecordingSegment(start: 0, end: 0)
    @Published private(set) var playing = false
    /// Where the sound is, in milliseconds.
    @Published private(set) var heard = 0
    /// The stretch is being written.
    @Published private(set) var taking = false

    private var player: AVPlayer?
    private var watching: Any?
    private var keeper: EngineKeeper?
    /// The speed mark of the first wave, while it runs.
    private var firstWave: OSSignpostIntervalState?
    /// The musician's own file is lent to the app while the session reads and plays it, until `close`.
    private var lent: Bool
    private var closed = false
    /// The sound began inside the stretch, so it stops at the stretch's end; else at the video's.
    private var listensToStretch = false
    private var asked = false

    /// How often the sound's place is read while it plays, in seconds.
    static let lookEvery = 0.05
    /// A second, in milliseconds.
    static let second = 1000

    init(video: URL, origin: Origin, temporary: URL? = nil) {
        self.video = video
        self.origin = origin
        self.temporary = temporary
        lent = video.startAccessingSecurityScopedResource()
    }

    var length: Int { facts?.milliseconds ?? 0 }

    /// The stretch as a range of milliseconds.
    var chosen: Range<Int> {
        stretch.start..<max(stretch.start, stretch.end ?? length)
    }

    /// Whether the stretch is the whole video.
    var isWhole: Bool {
        chosen == 0..<length
    }

    /// Whether the sound that plays is the stretch's (B-152: «слушаете участок»).
    var hearsStretch: Bool {
        playing && listensToStretch
    }

    // MARK: - Reading

    /// The dialog appeared: what the video's sound is, then its wave, the first of it as soon as it is read (the speed
    /// mark `video.first-wave` ends there, or where it is known that there is no sound to draw). Once.
    func appeared() async {
        guard !asked else { return }
        asked = true
        firstWave = PolkaSpeed.begin(PolkaSpeed.videoFirstWave)
        switch await VideoSound.facts(of: video) {
        case .failure(let refusal):
            state = .refused(refusal)
            return endFirstWave()
        case .success(let facts):
            self.facts = facts
            stretch = RecordingSegment(start: 0, end: facts.milliseconds)
        }
        let length = length
        let levels = await VideoSound.levels(of: video, length: length) { [weak self] part in
            Task { @MainActor in
                guard let self, self.state == .reading else { return }
                self.wave = RecordingWave(levels: part, window: VideoSound.window)
                self.endFirstWave()
            }
        }
        endFirstWave()
        guard let levels else {
            state = .refused(.unreadable)
            return
        }
        wave = RecordingWave(levels: levels, window: VideoSound.window)
        state = .ready
        await preparePlayer()
    }

    private func endFirstWave() {
        guard let mark = firstWave else { return }
        firstWave = nil
        PolkaSpeed.end(PolkaSpeed.videoFirstWave, mark)
    }

    /// The video's sound alone made ready to be heard (`VideoSound.soundOnly`: the player is given no picture); not
    /// once the session is closed.
    private func preparePlayer() async {
        guard let sound = await VideoSound.soundOnly(of: video), !closed else { return }
        let player = AVPlayer(playerItem: AVPlayerItem(asset: sound))
        if EngineKeeper.silent { player.volume = 0 }
        let every = CMTime(seconds: Self.lookEvery, preferredTimescale: CMTimeScale(Self.second))
        watching = player.addPeriodicTimeObserver(forInterval: every, queue: .main) { [weak self] time in
            MainActor.assumeIsolated { self?.looked(at: time) }
        }
        // A call, the app gone to the background, the headphones gone: the sound waits where it was (brief 6.6).
        keeper = EngineKeeper(nil) { [weak self] in self?.pause() }
        self.player = player
    }

    // MARK: - Listening

    /// Play or pause. The sound goes on from where it is: inside the stretch it plays to the stretch's end, outside it
    /// to the video's; at the end of either it stops and stands at the stretch's start again.
    func play() {
        guard state == .ready, let player else { return }
        if playing { return pause() }
        listensToStretch = chosen.contains(heard)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        player.play()
        playing = true
    }

    func pause() {
        player?.pause()
        playing = false
    }

    /// A touch of the wave, or VoiceOver's step: the sound goes to the moment, and plays on from there when it plays.
    func place(at moment: Int) {
        guard state == .ready else { return }
        seek(to: min(max(0, moment), length))
        listensToStretch = chosen.contains(heard)
    }

    private func seek(to moment: Int) {
        heard = moment
        player?.seek(to: VideoSound.time(moment), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    /// The player's look at where the sound is: the place is published, and the sound stops at the end of what it plays.
    private func looked(at time: CMTime) {
        guard playing, time.isNumeric else { return }
        heard = min(length, max(0, Int((time.seconds * Double(Self.second)).rounded())))
        let end = listensToStretch ? chosen.upperBound : length
        if heard >= end {
            pause()
            seek(to: chosen.lowerBound)
        }
    }

    // MARK: - The stretch

    /// Where an edge of the stretch stands.
    func moment(of edge: RecordingSegment.Edge) -> Int {
        edge == .start ? chosen.lowerBound : chosen.upperBound
    }

    /// An edge of the stretch moved to a moment (a handle dragged, VoiceOver's step), as far as an edge may go
    /// (`RecordingSegment.moved`: the video's ends, the least stretch from the other edge).
    func moveEdge(_ edge: RecordingSegment.Edge, to moment: Int) {
        guard state == .ready else { return }
        stretch = stretch.moved(edge, by: moment - self.moment(of: edge), length: length)
        if playing { listensToStretch = chosen.contains(heard) }
    }

    /// «Начало здесь» or «Конец здесь»: the edge goes where the sound is, the way to mark a stretch without dragging
    /// (brief 8: every gesture has a button). An edge put past the other one starts the stretch anew from there: its
    /// other edge goes to the video's end, or start.
    func markEdge(_ edge: RecordingSegment.Edge) {
        guard state == .ready else { return }
        switch edge {
        case .start: stretch = .between(heard, heard < chosen.upperBound ? chosen.upperBound : length, length: length)
        case .end: stretch = .between(heard > chosen.lowerBound ? chosen.lowerBound : 0, heard, length: length)
        }
        if playing { listensToStretch = chosen.contains(heard) }
    }

    /// «Взять всё»: the stretch is the whole video again.
    func takeAll() {
        stretch = RecordingSegment(start: 0, end: length)
        if playing { listensToStretch = true }
    }

    // MARK: - What is written of it

    /// The steps the time is written under the wave at, in milliseconds: the smallest that leaves `gap` points from
    /// one time to the next, whatever the video's length (a minute's clip or a two hours' concert in one row).
    static let labelSteps = [1000, 5000, 10_000, 30_000, 60_000, 300_000, 600_000, 1_800_000, 3_600_000]
    /// VoiceOver's step for an edge of the stretch, in milliseconds.
    static let edgeStep = 1000

    /// The moments written under a wave `width` points wide: the round ones, the smallest step apart that keeps
    /// `gap` points between two (B-152 writes every minute of 6:40 on 856 points).
    static func labels(length: Int, width: Double, gap: Double) -> [Int] {
        guard length > 0, width > 0 else { return [] }
        let step = labelSteps.first { Double($0) / Double(length) * width >= gap } ?? labelSteps[labelSteps.count - 1]
        return Array(stride(from: 0, through: length, by: step))
    }

    /// The stretch's length in words' numbers: whole seconds under a minute (B-152: «55 с»), else nil and it is
    /// written as a time.
    var chosenSeconds: Int? {
        chosen.count < 60 * Self.second ? (chosen.count + Self.second / 2) / Self.second : nil
    }

    /// A day as the dialog names a video's («15 декабря»), in the interface's language.
    static func day(_ date: Date, language: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language)
        formatter.setLocalizedDateFormatFromTemplate("dMMMM")
        return formatter.string(from: date)
    }

    // MARK: - Taking the sound

    /// The stretch's sound written as `<name>.m4a` in a folder of its own under the temporary folder (the caller removes
    /// it once a piece has its copy), or why there is none. The sound stops first.
    func take(named name: String) async -> Result<URL, RecordingIntake.Refusal> {
        guard state == .ready, !taking else { return .failure(.unreadable) }
        pause()
        taking = true
        defer { taking = false }
        return await VideoSound.extract(video, from: chosen.lowerBound, to: chosen.upperBound, name: name)
    }

    /// The session is left (PolkaIntake, as its step goes): the sound stops, the file lent is given back, and the copy
    /// the system made of the video is removed; the musician's own video stays as it is. Once; later calls do nothing.
    func close() {
        guard !closed else { return }
        closed = true
        pause()
        if let watching { player?.removeTimeObserver(watching) }
        watching = nil
        player = nil
        keeper = nil
        if lent { video.stopAccessingSecurityScopedResource() }
        lent = false
        if let temporary { try? FileManager.default.removeItem(at: temporary) }
    }
}
