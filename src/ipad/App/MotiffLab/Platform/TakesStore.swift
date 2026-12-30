import Foundation

/// A take: the musician's own playing of a place, recorded with the iPad's microphone (2.0 stage 3; brief 4.9.6; canvas
/// O-03, B-20). It belongs to the place it was played at, by that place's start and end in ticks, and is told apart by
/// when it was recorded and how long it is; nothing rates it.
struct Take: Codable, Equatable, Identifiable, Sendable {
    let id: String
    /// The place's start and end, in whole ticks.
    let onset: Int
    let end: Int
    let recorded: Date
    let milliseconds: Int
    /// The metronome the take was recorded with; nil for a take recorded without it (and for every take kept before
    /// this was).
    var click: TakeClick?
}

/// The metronome as it clicked when a take began (brief 4.9.6; canvas B-48), in plain values, so the click can be
/// heard again with the take: nothing of it is read from the take's sound. Kept with the take on this iPad only.
struct TakeClick: Codable, Equatable, Sendable {
    /// Beats a minute and beats to the bar.
    let bpm: Int
    let beats: Int
    /// The click pattern as the metronome keeps it for a piece (`ClickPattern.kept`).
    let pattern: String
    /// How far into the metronome's bars the take began, in milliseconds.
    let offset: Int
    /// «Слышать щелчок»: whether the click sounds when the take is heard again. Off until the musician turns it on.
    var heard = false
}

/// The takes kept on this iPad, by piece (brief 4.9.6: «только на устройстве»): never in the project file, never
/// online, never sent anywhere. One folder a piece in Application Support, `Takes/<environment>/<piece>/`: `index.json`
/// lists the takes and each take's sound is `<id>.m4a` beside it (not in Documents, so the Files app does not show them;
/// the layout of `OriginalSounds`). A take keeps the start and end of the stretch it was played at and is shown at that
/// stretch and at every place that holds it whole (`takes(of:within:)`), the newest first; a phrase boundary moved
/// later leaves a take its own stretch. Reads and writes files; called off the main thread by `PolkaTakes`.
struct TakesStore: Sendable {
    let root: URL

    /// This environment's own takes: each environment has its own library.
    static var standard: TakesStore { TakesStore(root: OriginalSounds.kept("Takes")) }

    /// The key of the takes made over the PDF of `piece` while it had no notes.
    static func pdf(_ piece: String) -> String { piece + ".pdf" }

    func folder(of piece: String) -> URL {
        root.appendingPathComponent(OriginalSounds.safe(piece), isDirectory: true)
    }

    /// Where a take's sound is kept.
    func sound(of take: Take, in piece: String) -> URL {
        folder(of: piece).appendingPathComponent(take.id).appendingPathExtension("m4a")
    }

    /// Every take of the piece, the newest first; none when there are none or the list cannot be read.
    func takes(of piece: String) -> [Take] {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: index(of: piece)),
              let takes = try? decoder.decode([Take].self, from: data) else { return [] }
        return takes.sorted { $0.recorded > $1.recorded }
    }

    /// The piece's takes of the stretch `place` and of every stretch that lies whole inside it, the newest first
    /// (Andrei's answer 1 of 22.12; kit rules 108, «Записи себя»).
    func takes(of piece: String, within place: Range<Int>) -> [Take] {
        takes(of: piece).filter { place.lowerBound <= $0.onset && $0.end <= place.upperBound }
    }

    /// Keeps a new take: the sound recorded at `file` moves into the piece's folder and the take joins the list. Nil
    /// when the sound could not be moved or the list written; the sound is then left nowhere here.
    func add(_ file: URL, to piece: String, place: Range<Int>, milliseconds: Int, recorded: Date = Date(), click: TakeClick? = nil) -> Take? {
        // The list keeps a take's time in whole seconds (ISO 8601): the take given back is the one read later.
        let second = Date(timeIntervalSince1970: recorded.timeIntervalSince1970.rounded(.down))
        let take = Take(id: UUID().uuidString, onset: place.lowerBound, end: place.upperBound, recorded: second,
                        milliseconds: milliseconds, click: click)
        let target = sound(of: take, in: piece)
        do {
            try FileManager.default.createDirectory(at: folder(of: piece), withIntermediateDirectories: true)
            try FileManager.default.moveItem(at: file, to: target)
            try write(takes(of: piece) + [take], of: piece)
            return take
        } catch {
            try? FileManager.default.removeItem(at: target)
            return nil
        }
    }

    /// Deletes a take: its sound and its line of the list.
    func remove(_ take: Take, from piece: String) {
        try? FileManager.default.removeItem(at: sound(of: take, in: piece))
        try? write(takes(of: piece).filter { $0.id != take.id }, of: piece)
    }

    /// «Слышать щелчок» of a take recorded with the metronome, turned on or off. Writes the piece's list of takes.
    func hearClick(_ heard: Bool, of take: Take, in piece: String) {
        let takes = takes(of: piece).map { kept in
            var kept = kept
            if kept.id == take.id { kept.click?.heard = heard }
            return kept
        }
        try? write(takes, of: piece)
    }

    /// Every take of a piece that was deleted goes with it, those over its PDF too.
    func removeAll(of piece: String) {
        for kept in [piece, Self.pdf(piece)] { try? FileManager.default.removeItem(at: folder(of: kept)) }
    }

    private func index(of piece: String) -> URL {
        folder(of: piece).appendingPathComponent("index.json")
    }

    private func write(_ takes: [Take], of piece: String) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(takes).write(to: index(of: piece), options: [.atomic, .completeFileProtection])
    }
}
