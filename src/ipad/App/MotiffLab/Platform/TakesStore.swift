import Foundation

/// A take: the musician's own playing, recorded with the iPad's microphone (2.0 stage 3; brief 4.9.6; canvas O-03, TL-02). It belongs to
/// the place it was played at, by that place's start and end in ticks; one recorded with no place chosen goes from the cursor to «Стоп» and
/// has a start alone; one over a PDF belongs to the page that was open. It goes by its number in the piece; nothing rates it.
struct Take: Codable, Equatable, Identifiable, Sendable {
    let id: String
    /// The place's start and end, in whole ticks; the same tick for one that has no end.
    var onset: Int
    var end: Int
    let recorded: Date
    var milliseconds: Int
    /// The metronome the take was recorded with; nil for a take recorded without it (and for every take kept before
    /// this was).
    var click: TakeClick?
    /// Its number in the piece, «Дубль 3», which stays its own when others are deleted. Nil only in a list kept before takes had one:
    /// read, it has one by when it was recorded (`TakesStore.numbered`).
    var number: Int?
    /// The PDF's page it was played over, from 1, 0 where that was not kept; nil for a take of the notes.
    var page: Int?
    /// The segment of a recording it was played after, in milliseconds of that recording; nil for a take of the notes or a PDF.
    var moments: Range<Int>?

    /// Whether it lies whole inside `place` (Andrei's answer 1 of 22.12; kit rules 108, «Записи себя»): never one with no end, of which
    /// nobody knows how far it goes.
    func lies(within place: Range<Int>) -> Bool {
        page == nil && moments == nil && end > onset && place.lowerBound <= onset && end <= place.upperBound
    }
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
/// the layout of `OriginalSounds`). A take keeps the start and end of the stretch it was played at; a phrase boundary moved
/// later leaves a take its own stretch.
/// While a take is recorded its sound goes sample by sample to `<id>.pcm` (`heard(_:in:)`), with what it is in `<id>.json` (`begin`); its end makes
/// the `.m4a` of it and lists it, and only then the two go (`finish`). So a take cut off by anything is still there, and is listed as the
/// piece is opened again (`tidy`). Reads and writes files, one after another and off the main thread (`TakesDesk`).
struct TakesStore: Sendable {
    let root: URL

    /// This environment's own takes: each environment has its own library.
    static var standard: TakesStore { TakesStore(root: OriginalSounds.kept("Takes")) }

    /// Where the takes made over the PDF of `piece` were kept apart until 1.34; they join the piece's as it is opened (`tidy`).
    static func pdf(_ piece: String) -> String { piece + ".pdf" }

    /// Where the takes made beside one recording of `piece` are kept: a list of their own, which the notes' takes do not hold.
    static func recording(_ original: String, of piece: String) -> String { piece + recordings + original }
    private static let recordings = ".recording."

    func folder(of piece: String) -> URL {
        root.appendingPathComponent(OriginalSounds.safe(piece), isDirectory: true)
    }

    /// Where a take's sound is kept.
    func sound(of take: Take, in piece: String) -> URL { file(take.id, "m4a", in: piece) }

    /// Where the sound of the take `id` goes while it is recorded.
    func heard(_ id: String, in piece: String) -> URL { file(id, "pcm", in: piece) }

    private func file(_ id: String, _ kind: String, in piece: String) -> URL {
        folder(of: piece).appendingPathComponent(id).appendingPathExtension(kind)
    }

    /// Every take of the piece, the newest first; none when there are none or the list cannot be read.
    func takes(of piece: String) -> [Take] { (try? read(piece)) ?? [] }

    /// `takes`, the newest first, each with a number: those without one take the numbers after the others', the earliest first.
    static func numbered(_ takes: [Take]) -> [Take] {
        var last = takes.compactMap(\.number).max() ?? 0
        return takes.sorted { $0.recorded < $1.recorded }.map { take in
            guard take.number == nil else { return take }
            last += 1
            var take = take
            take.number = last
            return take
        }
        .sorted { ($0.recorded, $0.number ?? 0) > ($1.recorded, $1.number ?? 0) }
    }

    // MARK: - A take recorded

    /// A take begins: what it is, for `tidy` to know should the app end before the take does.
    func begin(_ take: Take, in piece: String) throws {
        try makeFolder(of: piece)
        try Self.encoder.encode(take).write(to: file(take.id, "json", in: piece), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// A take ends: its sound is made of what the microphone heard and it joins the list. Nil where it could not be kept (no room): what was
    /// heard stays, and is tried again as the piece is opened; nil and nothing left where nothing was heard. A take listed already is as it is.
    func finish(_ take: Take, in piece: String) -> Take? {
        let heard = heard(take.id, in: piece), sound = sound(of: take, in: piece)
        guard FileManager.default.fileExists(atPath: heard.path) else { return takes(of: piece).first { $0.id == take.id } }
        do {
            var take = take
            let milliseconds = try TakeSound.encode(heard, to: sound)
            if milliseconds > 0 {
                take.milliseconds = milliseconds
                take = try join(take, to: piece)
            }
            for left in [heard, file(take.id, "json", in: piece)] { try? FileManager.default.removeItem(at: left) }
            return milliseconds > 0 ? take : nil
        } catch {
            try? begin(take, in: piece)
            return nil
        }
    }

    /// Keeps a sound recorded already: the file moves into the piece's folder and the take joins the list. Nil
    /// when the sound could not be moved or the list written; the sound is then left nowhere here.
    func add(_ file: URL, to piece: String, place: Range<Int>, milliseconds: Int, recorded: Date = Date(), click: TakeClick? = nil) -> Take? {
        let take = Take(id: UUID().uuidString, onset: place.lowerBound, end: place.upperBound, recorded: recorded,
                        milliseconds: milliseconds, click: click)
        let target = sound(of: take, in: piece)
        do {
            try makeFolder(of: piece)
            try FileManager.default.moveItem(at: file, to: target)
            return try join(take, to: piece)
        } catch {
            try? FileManager.default.removeItem(at: target)
            return nil
        }
    }

    /// The take in the list, under a number no other there has.
    private func join(_ take: Take, to piece: String) throws -> Take {
        let kept = try read(piece)
        if let there = kept.first(where: { $0.id == take.id }) { return there }
        var take = take
        if kept.contains(where: { $0.number == take.number }) { take.number = nil }
        let all = Self.numbered(kept + [take])
        try write(all, of: piece)
        // The list keeps a take's time in whole seconds (ISO 8601): the take given back is the one read later.
        return try read(piece).first { $0.id == take.id } ?? take
    }

    // MARK: - What the musician does with one

    /// Deletes a take: its line of the list. Its sound stays for «Вернуть» until the piece is opened again (`tidy`).
    func remove(_ take: Take, from piece: String) {
        guard let kept = try? read(piece) else { return }
        try? write(kept.filter { $0.id != take.id }, of: piece)
    }

    /// A take just deleted is in the list again.
    func putBack(_ take: Take, in piece: String) {
        guard FileManager.default.fileExists(atPath: sound(of: take, in: piece).path) else { return }
        _ = try? join(take, to: piece)
    }

    /// «Слышать щелчок» of a take recorded with the metronome, turned on or off. Writes the piece's list of takes.
    func hearClick(_ heard: Bool, of take: Take, in piece: String) {
        guard var kept = try? read(piece), let index = kept.firstIndex(where: { $0.id == take.id }) else { return }
        kept[index].click?.heard = heard
        try? write(kept, of: piece)
    }

    /// Every take of a piece that was deleted goes with it, those made beside its recordings too.
    func removeAll(of piece: String) {
        let beside = OriginalSounds.safe(piece + Self.recordings)
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        for folder in [folder(of: piece), folder(of: Self.pdf(piece))] + folders.filter({ $0.lastPathComponent.hasPrefix(beside) }) {
            try? FileManager.default.removeItem(at: folder)
        }
    }

    // MARK: - As the piece is opened

    /// The takes made over the piece's PDF join the others, a take that was cut off is finished, and the sounds of deleted ones go. Called
    /// before any take of the piece begins there; one another screen of the piece still records (`recorded`, by its id) is left alone.
    func tidy(_ piece: String, recorded: (String) -> Bool = { _ in false }) {
        let joined = (try? joinPdf(piece)) != nil
        let files = (try? FileManager.default.contentsOfDirectory(at: folder(of: piece), includingPropertiesForKeys: nil)) ?? []
        for heard in files where heard.pathExtension == "pcm" && !recorded(Self.id(heard)) {
            let told = file(Self.id(heard), "json", in: piece)
            if let data = try? Data(contentsOf: told), let take = try? Self.decoder.decode(Take.self, from: data) {
                _ = finish(take, in: piece)
            } else if !FileManager.default.fileExists(atPath: told.path) {
                // Only counted: nothing of it was a take yet.
                try? FileManager.default.removeItem(at: heard)
            }
        }
        for told in files where told.pathExtension == "json" && Self.id(told) != "index" && !recorded(Self.id(told))
            && !FileManager.default.fileExists(atPath: heard(Self.id(told), in: piece).path) {
            try? FileManager.default.removeItem(at: told)
        }
        // With no list, or one that cannot be read now, or with sounds moved here that are in none yet, nobody knows which are nobody's.
        guard joined, FileManager.default.fileExists(atPath: index(of: piece).path), let kept = try? read(piece) else { return }
        let ids = Set(kept.map(\.id))
        for sound in files where sound.pathExtension == "m4a" && !ids.contains(Self.id(sound))
            && !FileManager.default.fileExists(atPath: heard(Self.id(sound), in: piece).path) {
            try? FileManager.default.removeItem(at: sound)
        }
    }

    private static func id(_ file: URL) -> String { file.deletingPathExtension().lastPathComponent }

    /// Cut off at any step, it is done again whole: a sound that moved already is left where it is.
    private func joinPdf(_ piece: String) throws {
        let apart = Self.pdf(piece)
        guard FileManager.default.fileExists(atPath: folder(of: apart).path) else { return }
        let over = try listed(apart)
        guard !over.isEmpty else { return }
        try makeFolder(of: piece)
        for take in over where FileManager.default.fileExists(atPath: sound(of: take, in: apart).path) {
            try FileManager.default.moveItem(at: sound(of: take, in: apart), to: sound(of: take, in: piece))
        }
        let kept = try listed(piece)
        try write(Self.numbered(kept + over.filter { take in !kept.contains { $0.id == take.id } }.map { take in
            var take = take
            // A number of a list apart may be one of these.
            (take.onset, take.end, take.page, take.number) = (0, 0, take.page ?? 0, nil)
            return take
        }), of: piece)
        try FileManager.default.removeItem(at: folder(of: apart))
    }

    // MARK: - The list

    private func index(of piece: String) -> URL {
        folder(of: piece).appendingPathComponent("index.json")
    }

    private func makeFolder(of piece: String) throws {
        try FileManager.default.createDirectory(at: folder(of: piece), withIntermediateDirectories: true)
    }

    private func read(_ piece: String) throws -> [Take] { Self.numbered(try listed(piece)) }

    /// The takes as the file has them. Throws where there is a list that cannot be read, so that none is written over it.
    private func listed(_ piece: String) throws -> [Take] {
        guard FileManager.default.fileExists(atPath: index(of: piece).path) else { return [] }
        return try Self.decoder.decode([Take].self, from: Data(contentsOf: index(of: piece)))
    }

    private func write(_ takes: [Take], of piece: String) throws {
        try Self.encoder.encode(takes).write(to: index(of: piece), options: [.atomic, .completeFileProtection])
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

/// The one desk every reading and writing of the takes goes over, off the main thread and one after another: a take ending as its piece is opened again
/// is listed once, and no change of the list is lost to another.
actor TakesDesk {
    static let shared = TakesDesk()

    func run<Answer: Sendable>(_ work: @Sendable () -> Answer) -> Answer { work() }
}

/// The takes on now, by their ids: the piece opened anew meanwhile, as its PDF alone, takes none of them for one cut off (`TakesStore.tidy`).
final class TakesRecorded: @unchecked Sendable {
    static let shared = TakesRecorded()
    private let lock = NSLock()
    private var ids: Set<String> = []

    func begin(_ id: String) { lock.withLock { _ = ids.insert(id) } }
    func end(_ id: String) { lock.withLock { _ = ids.remove(id) } }
    func contains(_ id: String) -> Bool { lock.withLock { ids.contains(id) } }
}
