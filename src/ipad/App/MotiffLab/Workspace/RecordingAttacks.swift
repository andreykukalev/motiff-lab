import Foundation

/// Where the sounds of a recording start, by the notes the iPad heard in it (`RecordingNotes`, a machine's hearing and never the truth;
/// canvas ZV-13, ZV-35, ZV-39): keys struck together are one start, as strong as they were struck. Which of them show depends on how
/// close the wave is drawn (`shown`): the strong ones first, a weak one too near a strong one goes into its sound. Pure arithmetic in
/// whole milliseconds of the recording.
struct RecordingAttacks: Equatable, Sendable {
    struct Attack: Equatable, Sendable {
        let at: Int
        let strength: Int
    }

    /// Starts nearer than this are one sound at any scale (instruction of 29 December, part 2).
    static let nearest = 100
    static let none = RecordingAttacks(notes: [], heard: [])

    /// In time order.
    let all: [Attack]
    /// The stretches of the recording that were heard: what lies between them is not known.
    let heard: [Range<Int>]
    /// The starts from the strongest on, of two alike the earlier first.
    private let strongest: [Attack]

    init(notes: [HeardNote], heard: [Range<Int>]) {
        var struck: [Attack] = []
        for note in notes.sorted(by: { $0.start < $1.start }) where heard.contains(where: { $0.contains(note.start) }) {
            let strength = note.velocity * note.velocity
            if let last = struck.last, note.start - last.at < Self.nearest {
                struck[struck.count - 1] = Attack(at: last.at, strength: last.strength + strength)
            } else {
                struck.append(Attack(at: note.start, strength: strength))
            }
        }
        all = struck
        self.heard = heard
        strongest = struck.sorted { ($1.strength, $0.at) < ($0.strength, $1.at) }
    }

    /// Of a recording `length` milliseconds long, by the windows heard of it.
    init(windows: [Int: [HeardSpan]], length: Int) {
        let step = HearingWindows.step
        var heard: [Range<Int>] = []
        for window in windows.keys.sorted() {
            let stretch = min(window * step, length)..<min((window + 1) * step, length)
            if let last = heard.last, last.upperBound == stretch.lowerBound {
                heard[heard.count - 1] = last.lowerBound..<stretch.upperBound
            } else {
                heard.append(stretch)
            }
        }
        self.init(notes: HearingWindows.joined(windows), heard: heard)
    }

    /// The sounds that show where two starts must stand `apart` milliseconds or more: from the strongest on, each that no stronger one
    /// already shown stands too near to.
    func shown(apart: Int) -> RecordingHumps {
        let apart = max(apart, Self.nearest)
        // At most one start shown falls in each stretch of `apart`, so only three are looked at.
        var taken: [Int: Int] = [:]
        for attack in strongest {
            let place = attack.at / apart
            if (place - 1...place + 1).allSatisfy({ taken[$0].map { abs($0 - attack.at) >= apart } ?? true }) { taken[place] = attack.at }
        }
        return RecordingHumps(starts: taken.values.sorted(), heard: heard)
    }
}

/// The sounds of a recording that show at a scale, one after another: each a hump of the wave from its start to the next start shown, or
/// as far as the recording was heard.
struct RecordingHumps: Equatable, Sendable {
    static let none = RecordingHumps(starts: [], heard: [])

    let all: [Range<Int>]

    init(starts: [Int], heard: [Range<Int>]) {
        all = heard.flatMap { stretch in
            let within = starts.filter(stretch.contains)
            return zip(within, within.dropFirst() + [stretch.upperBound]).map { $0..<$1 }
        }
    }

    /// The sound a moment is in; nil before the first start and where nothing was heard.
    func hump(at moment: Int) -> Range<Int>? {
        let after = firstStart(from: moment + 1)
        guard after > 0, all[after - 1].contains(moment) else { return nil }
        return all[after - 1]
    }

    /// The sound a moment is in, else the nearest that starts after it, else the last one.
    func nearest(to moment: Int) -> Range<Int>? {
        hump(at: moment) ?? next(after: moment) ?? all.last
    }

    /// The first sound that starts after a moment, and the last that starts before it.
    func next(after moment: Int) -> Range<Int>? {
        let index = firstStart(from: moment + 1)
        return index < all.count ? all[index] : nil
    }

    func previous(before moment: Int) -> Range<Int>? {
        let index = firstStart(from: moment)
        return index > 0 ? all[index - 1] : nil
    }

    /// The starts within a stretch.
    func starts(in stretch: Range<Int>) -> ArraySlice<Range<Int>> {
        all[firstStart(from: stretch.lowerBound)..<firstStart(from: stretch.upperBound)]
    }

    /// The start nearest a moment, no farther than `reach` milliseconds; nil with none.
    func start(near moment: Int, within reach: Int) -> Int? {
        [previous(before: moment + 1), next(after: moment)].compactMap { $0?.lowerBound }
            .filter { abs($0 - moment) <= reach }
            .min { abs($0 - moment) < abs($1 - moment) }
    }

    /// Which sound is the first to start at a moment or after it; their count when none does.
    private func firstStart(from moment: Int) -> Int {
        var low = 0, high = all.count
        while low < high {
            let middle = (low + high) / 2
            if all[middle].lowerBound < moment { low = middle + 1 } else { high = middle }
        }
        return low
    }
}
