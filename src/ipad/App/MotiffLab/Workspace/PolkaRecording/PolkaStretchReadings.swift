import Foundation

/// The screen of a recording, for what comes of the reading of a stretch of it (PolkaRecordingRecognition).
@MainActor
protocol PolkaStretchShowing: AnyObject {
    /// `read` was kept, or `nil`, why it was not: whether the screen shows it itself.
    func came(_ read: RecordingRead?, of asked: RecordingReading.Asked, why: String?) -> Bool
}

/// The stretches of recordings read by the scan server and kept on this iPad (brief 4.12), whichever screen of the piece is on when one comes:
/// it is kept with the musician's own chords of the reading before, and shown by the recording's screen or told. One for the app.
@MainActor
final class PolkaStretchReadings {
    static let shared = PolkaStretchReadings()

    let reading: RecordingReading
    private let store: RecordingReads
    /// Those the disk refused, at hand while the app is open.
    private var unwritten: [(of: RecordingReading.Asked, read: RecordingRead)] = []
    /// The recording's screen that is on.
    weak var screen: (any PolkaStretchShowing)?
    /// Tells what no screen shows; the library's.
    var tell: (PolkaSessionNotice) -> Void = { _ in }

    init(reading: RecordingReading? = nil, store: RecordingReads = .standard) {
        (self.reading, self.store) = (reading ?? .shared, store)
    }

    /// The stretches read of the recording `asked` names.
    func reads(of asked: RecordingReading.Asked) -> [RecordingRead] {
        let here = unwritten.filter { Self.same($0.of, asked) }.map(\.read)
        return store.reads(of: asked.original, in: asked.project).filter { kept in !here.contains { $0.stretch == kept.stretch } } + here
    }

    /// Keeps `read` in place of the one of its stretch; false where the disk refuses it, and it lasts while the app is open.
    func keep(_ read: RecordingRead, of asked: RecordingReading.Asked) -> Bool {
        unwritten.removeAll { Self.same($0.of, asked) && $0.read.stretch == read.stretch }
        if (try? store.keep(read, of: asked.original, in: asked.project)) != nil { return true }
        unwritten.append((asked, read))
        return false
    }

    /// Sends the stretch `asked` names, with what the musician knows of it, and keeps what comes.
    func send(_ asked: RecordingReading.Asked, entered: [String: Any], key: RecordingFrameAnswer.Key?, account: Account, text: UIText) async {
        guard let stretch = asked.stretch else { return }
        await reading.read(asked, account: account, text: text) { heard in
            switch heard {
            case .failure(let why): fails(asked, why.message, text)
            case .success(let heard): await took(RecordingRead(stretch, heard: heard.request, entered: entered, key: key), of: asked, text)
            }
        }
    }

    private func took(_ new: RecordingRead, of asked: RecordingReading.Asked, _ text: UIText) async {
        var read = new
        // Read again to nothing, the stretch keeps what was read before.
        guard let bars = await PieceCore.recordingBars(read.request(language: text.language))?.bars, !bars.isEmpty else {
            return fails(asked, text["polkaRecording.read.stretch.nothing"], text)
        }
        let own = reads(of: asked).first { $0.stretch == read.stretch }?.chords ?? [:]
        let homeless = read.carry(own, onto: bars)
        let unkept = !keep(read, of: asked)
        let left = homeless.isEmpty ? nil : text.format("polkaRecording.read.chords.left", homeless.map { "\(PolkaWaveLabels.exact($0.key, text)) \($0.value)" }.joined(separator: ", "))
        let more = [unkept ? text["polkaRecording.read.unkept"] : nil, left].compactMap { $0 }.joined(separator: " ")
        let shown = screen?.came(read, of: asked, why: nil) ?? false
        if shown, more.isEmpty { return }
        tell(PolkaSessionNotice(text: text.format("polkaRecording.read.stretch.ready", PolkaWaveLabels.span(from: read.start, to: read.end, text)),
                                detail: more.isEmpty ? text["polkaRecording.read.stretch.ready.more"] : more))
    }

    private func fails(_ asked: RecordingReading.Asked, _ why: String, _ text: UIText) {
        if screen?.came(nil, of: asked, why: why) ?? false { return }
        tell(PolkaSessionNotice(text: text["polkaRecording.read.failed"], detail: why))
    }

    private static func same(_ one: RecordingReading.Asked, _ other: RecordingReading.Asked) -> Bool {
        one.project == other.project && one.original == other.original
    }
}
