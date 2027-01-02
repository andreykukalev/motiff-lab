import AVFoundation
import SwiftUI

/// A recording's sound read on the iPad (decision records 0014 and 0022): mono 16-bit at 22,050 Hz, as the web app takes it
/// out (Scripts/import/recording.ts), so only the sound, never the file, goes to the scan server, in the parts music-core
/// plans (`recording.parts`). It is read a block at a time, so a long recording is held only as this sound.
struct RecordingSound: Sendable {
    static let sampleRate = 22_050.0

    private static let format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: sampleRate, channels: 1, interleaved: true)

    let samples: [Int16]

    var milliseconds: Int64 { Int64((Double(samples.count) * 1000 / Self.sampleRate).rounded()) }

    /// The sound of an audio or video file, all of it or, from `start`, its next `most` milliseconds; nil when it has none the iPad can read.
    static func read(_ url: URL, from start: Int = 0, most: Int64? = nil) -> RecordingSound? {
        let wanted = most.map { Int(Double($0) / 1000 * sampleRate) } ?? Int.max
        var samples: [Int16] = []
        let read = decode(url, to: format, from: Double(start) / 1000, wanted: wanted, length: { samples.reserveCapacity(min(wanted, $0)) }, each: { samples.append(contentsOf: $0) })
        return read && !samples.isEmpty ? RecordingSound(samples: Array(samples.prefix(wanted))) : nil
    }

    /// How loud a file's sound is every `milliseconds`, all of it, kept only as the levels: every 100 ms as
    /// `levels(from:to:)` reads them (the waveform, v1.1), or finer for the wave's closest zoom (`RecordingWave.fine`). Its
    /// sound is read a block at a time and let go, so an hour's recording is never held whole; nil when it has none the
    /// iPad can read.
    static func levels(of url: URL, every milliseconds: Int = 100) -> [Int]? {
        let every = max(1, milliseconds)
        let window = max(1, Int((sampleRate * Double(every) / 1000).rounded()))
        var levels: [Int] = []
        var sum = 0
        var count = 0
        var total = 0
        let read = decode(url, to: format, wanted: Int.max, length: { levels.reserveCapacity($0 / window + 1) }, each: { (block: UnsafeBufferPointer<Int16>) in
            for sample in block {
                sum += abs(Int(sample))
                count += 1
                if count == window {
                    levels.append(Int((Double(sum) / Double(window)).rounded()))
                    sum = 0
                    count = 0
                }
            }
            total += block.count
        })
        guard read, total > 0 else { return nil }
        if count > 0 { levels.append(Int((Double(sum) / Double(count)).rounded())) }
        let windows = (Int((Double(total) * 1000 / sampleRate).rounded()) + every - 1) / every
        return Array(levels.prefix(windows))
    }

    /// Converts a file's sound to `target`, a mono format of `Sample`s, a block at a time, from `start` seconds into it and
    /// at most `wanted` samples: `length` gets about how many there will be at most first, `each` every block converted.
    /// False when the iPad cannot read it.
    static func decode<Sample>(
        _ url: URL, to target: AVAudioFormat?, from start: Double = 0, wanted: Int, length: (Int) -> Void = { _ in }, each: (UnsafeBufferPointer<Sample>) -> Void
    ) -> Bool {
        guard let target, let file = try? AVAudioFile(forReading: url),
              let converter = AVAudioConverter(from: file.processingFormat, to: target)
        else { return false }
        if start > 0 { file.framePosition = min(file.length, AVAudioFramePosition((start * file.processingFormat.sampleRate).rounded())) }
        converter.downmix = true
        let chunk: AVAudioFrameCount = 16_384
        guard let input = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: chunk) else { return false }
        length(Int(Double(file.length) * target.sampleRate / max(file.processingFormat.sampleRate, 1)) + Int(chunk))
        var converted = 0
        var ended = false
        while converted < wanted {
            guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: chunk) else { return converted > 0 }
            var failure: NSError?
            let status = converter.convert(to: output, error: &failure) { _, state in
                if ended {
                    state.pointee = .endOfStream
                    return nil
                }
                do {
                    try file.read(into: input, frameCount: chunk)
                } catch {
                    ended = true
                }
                if ended || input.frameLength == 0 {
                    ended = true
                    state.pointee = .endOfStream
                    return nil
                }
                state.pointee = .haveData
                return input
            }
            if status == .error || failure != nil { return converted > 0 }
            if let channel = output.audioBufferList.pointee.mBuffers.mData, output.frameLength > 0 {
                each(UnsafeBufferPointer(start: channel.assumingMemoryBound(to: Sample.self), count: Int(output.frameLength)))
                converted += Int(output.frameLength)
            }
            if status == .endOfStream || output.frameLength == 0 { break }
        }
        return true
    }

    /// How loud the sound is every 100 ms from one moment to another: the mean size of its samples, as the web app's
    /// levelsBetween (Scripts/import/recording.ts), so music-core lays each seam between parts at a quiet moment.
    func levels(from start: Int64, to end: Int64) -> [Int] {
        var levels: [Int] = []
        levels.reserveCapacity(Int(max(0, end - start) / 100) + 1)
        var at = start
        while at < end {
            let first = sample(at)
            let last = sample(min(end, at + 100))
            var sum = 0
            for index in first..<last { sum += abs(Int(samples[index])) }
            levels.append(last > first ? Int((Double(sum) / Double(last - first)).rounded()) : 0)
            at += 100
        }
        return levels
    }

    /// The sample at a moment, within the sound.
    private func sample(_ milliseconds: Int64) -> Int {
        max(0, min(samples.count, Int((Double(milliseconds) * Self.sampleRate / 1000).rounded())))
    }

    /// The sound from one moment to another as a WAV file, as a part is sent.
    func wav(from start: Int64, to end: Int64) -> Data {
        let first = max(0, min(samples.count, Int(Double(start) / 1000 * Self.sampleRate)))
        let last = max(first, min(samples.count, Int(Double(end) / 1000 * Self.sampleRate)))
        return Self.wav(samples[first..<last])
    }

    /// A 16-bit mono PCM WAV file of the samples.
    static func wav(_ samples: ArraySlice<Int16>) -> Data {
        let bytes = samples.count * 2
        var data = Data(capacity: 44 + bytes)
        func put(_ text: String) { data.append(contentsOf: Array(text.utf8)) }
        func put32(_ value: UInt32) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        func put16(_ value: UInt16) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let rate = UInt32(sampleRate)
        put("RIFF")
        put32(UInt32(36 + bytes))
        put("WAVE")
        put("fmt ")
        put32(16)
        put16(1)
        put16(1)
        put32(rate)
        put32(rate * 2)
        put16(2)
        put16(16)
        put("data")
        put32(UInt32(bytes))
        for sample in samples {
            withUnsafeBytes(of: sample.littleEndian) { data.append(contentsOf: $0) }
        }
        return data
    }
}

/// Motiff Lab's scan server hearing a recording (`POST /transcribe`, 0014): the sound as a WAV file, the player's Scan
/// token and a tester's plan choice; the MIDI it heard and its engine, or why there is none, as the web app's ScanService.
enum Transcriber {
    enum Heard: Equatable, Sendable {
        case notes(midi: Data, engine: String)
        /// The part had no notes to hear: a quiet stretch of a longer recording.
        case nothing
        /// The server was busy (429, 502, 503, 504), took too long or the connection was lost: the part may be sent again,
        /// after the seconds the server asked for if it did. `reached`: the server answered.
        case busy(String, after: Double?, reached: Bool)
        case failed(String)
    }

    /// Wakes the server as the musician opens «Распознать», for it sleeps while idle (0050): its `/health` alone is asked, and only
    /// where a recording may be sent now.
    static func wake(_ server: URL?, maySend: Bool, session: URLSession) {
        guard maySend, let server else { return }
        Task { _ = await ScanServer.health(server, session: session) }
    }

    /// `overlap`: the seconds of it that the part before it has too, which the month of Pro does not count twice (0053).
    @MainActor
    static func hear(_ wav: Data, overlap: Double = 0, account: Account, text: UIText, session: URLSession = .shared) async -> Heard {
        guard let options = account.options, let base = URL(string: options.scan.hasSuffix("/") ? options.scan : options.scan + "/"),
              base.host != nil, let url = URL(string: "transcribe", relativeTo: base)
        else { return .failed(text["version.recordingNoServer"]) }
        let outcome = await account.tokenUpdatingSignIn(options.scanScope)
        guard let token = outcome.value else {
            // v1.8 с-1: an expired sign-in, no connection or a sign-in service that did not answer is said as such, the last
            // two tried again as a lost connection is.
            let problem = ScanProblem(token: outcome) ?? .signIn
            switch problem {
            case .offline, .signInUnavailable: return .busy(problem.text(text), after: nil, reached: false)
            case .signIn: return .failed(text["transcribe.signIn"])
            default: return .failed(problem.text(text))
            }
        }
        let boundary = "motiff-\(UUID().uuidString)"
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 600
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if overlap > 0 { request.setValue(String(overlap), forHTTPHeaderField: "Motiff-Overlap") }
        account.addPlanChoice(to: &request)
        var body = Data()
        body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"file\"; filename=\"recording.wav\"\r\nContent-Type: application/octet-stream\r\n\r\n".utf8))
        body.append(wav)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        do {
            let (data, response) = try await session.upload(for: request, from: body)
            return answered(response as? HTTPURLResponse, data, text)
        } catch let error as URLError where error.code == .timedOut {
            return .busy(text["transcribe.tooLong"], after: nil, reached: true)
        } catch let error as URLError where [URLError.Code.networkConnectionLost, .notConnectedToInternet, .cannotConnectToHost].contains(error.code) {
            return .busy(text["transcribe.failed"], after: nil, reached: false)
        } catch {
            return .failed(text["transcribe.failed"])
        }
    }

    /// What the server's answer says: the notes, or why there are none.
    private static func answered(_ response: HTTPURLResponse?, _ data: Data, _ text: UIText) -> Heard {
        let status = response?.statusCode ?? 0
        switch status {
        case 200..<300:
            let engine = response?.value(forHTTPHeaderField: "X-Engine") ?? "unknown engine"
            return .notes(midi: data, engine: engine)
        case 402:
            return .failed(MonthUsed(data)?.words(text) ?? text["transcribe.failed"])
        case 403:
            return .failed(text["transcribe.needsPro"])
        case 404, 405:
            return .failed(text["transcribe.oldServer"])
        case 422:
            return .nothing
        case 429, 502, 503, 504:
            var after: Double?
            if let header = response?.value(forHTTPHeaderField: "Retry-After"), let seconds = Double(header), seconds > 0 {
                after = min(120, seconds)
            }
            return .busy(text["transcribe.busyServer"], after: after, reached: true)
        default:
            let message = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["message"] as? String
            return .failed(message.flatMap { $0.isEmpty ? nil : $0 } ?? text["transcribe.failed"])
        }
    }
}

/// A recording kept in the piece heard by Motiff Lab's scan server, part by part: what music-core needs to make its Notes
/// (`sources.notes.hear`, `SourcesController.hearFields`).
struct HeardRecording: Sendable {
    let engine: String
    let milliseconds: Int64
    let parts: [(index: Int, midi: Data)]
    /// How loud the sound was every 100 ms, which laid the seams between the parts.
    var levels: [Int] = []

    /// {"engine", "milliseconds", "levels", "parts": [{index, midi}]}, as the facade takes it: the same levels plan the
    /// same parts the notes were heard in.
    var request: [String: Any] {
        [
            "engine": engine,
            "milliseconds": milliseconds,
            "levels": levels,
            "parts": parts.map { ["index": $0.index, "midi": $0.midi.base64EncodedString()] as [String: Any] },
        ]
    }
}

/// Hearing a recording (0014): its sound read on the iPad, however long, the parts music-core plans sent to the scan
/// server several at once (PartHearing), and the notes heard in each kept for music-core to join.
@MainActor
enum RecordingHearing {
    /// What is happening to a recording being heard.
    enum Step: Equatable, Sendable {
        /// Its sound is read on the iPad.
        case decoding
        /// Its parts are with the server: so many heard of so many, one of them asked for `again`.
        case hearing(done: Int, count: Int, again: Bool)

        func words(_ text: UIText) -> String {
            switch self {
            case .decoding: text["transcribe.decoding"]
            case .hearing(_, 1, _): text["transcribe.busy"]
            case .hearing(let done, let count, let again): text.format(again ? "transcribe.retrying" : "transcribe.progress", String(done), String(count))
            }
        }
    }

    /// The notes heard in the recording, or in a `stretch` of it in milliseconds, of which nothing else is read or sent; or why there are
    /// none. `progress` tells what is happening.
    static func hear(_ url: URL, stretch: Range<Int>? = nil, account: Account, text: UIText, progress: (Step) -> Void) async -> Result<HeardRecording, RecordingProblem> {
        progress(.decoding)
        let lent = url.startAccessingSecurityScopedResource()
        let sound = await Task.detached { RecordingSound.read(url, from: stretch?.lowerBound ?? 0, most: stretch.map { Int64($0.count) }) }.value
        if lent { url.stopAccessingSecurityScopedResource() }
        guard let sound, sound.milliseconds > 0 else { return .failure(RecordingProblem(text["transcribe.empty"])) }
        let milliseconds = sound.milliseconds
        let levels = await Task.detached { sound.levels(from: 0, to: milliseconds) }.value
        let parts = await RecordingParts.plan(milliseconds, levels: levels)
        guard !parts.isEmpty else { return .failure(RecordingProblem(text["transcribe.failed"])) }
        let heard = await PartHearing.hear(parts, most: mostAtOnce, send: { part in
            let wav = await Task.detached { sound.wav(from: part.sendFrom, to: part.sendTo) }.value
            return await Transcriber.hear(wav, overlap: part.overlap(after: parts), account: account, text: text)
        }, progress: { done, total, retrying in
            progress(.hearing(done: done, count: total, again: retrying))
        })
        if let why = heard.failure { return .failure(RecordingProblem(why)) }
        guard !heard.parts.isEmpty else { return .failure(RecordingProblem(text["transcribe.failed"] + " " + text["transcribe.notHeardTip"])) }
        return .success(HeardRecording(engine: heard.engine, milliseconds: milliseconds, parts: heard.parts, levels: levels))
    }

    /// How many parts go to Motiff Lab's scan server at most at once, as on the web (ScanService.HostedAtOnce).
    static let mostAtOnce = 4
}

struct RecordingProblem: Error, Sendable {
    let message: String
    init(_ message: String) { self.message = message }
}

/// What hearing a recording needs first (Motiff Lab's scan server, an account, Pro), said where «Распознать · Pro» on a
/// recording kept in the piece offers it (`SourcesRecognisePanel`); picking Send there is the player's yes to sending its
/// sound (v0.5.6, #533 section 8). Since v1.1 (finding 29) Add piece adds a recording without hearing it.
enum RecordingChooser {
    /// What hearing a recording needs before it works here, in the player's words, and whether that is Pro; nil when it
    /// works: Motiff Lab's scan server in this build, an account, then Pro.
    @MainActor
    static func blocker(_ account: Account, _ text: UIText) -> (words: String, pro: Bool)? {
        if account.options.map({ URL(string: $0.scan)?.host == nil }) ?? true { return (text["version.recordingNoServer"], false) }
        if account.player == nil { return (text["transcribe.signInPrompt"], false) }
        if !account.allows(.transcribe) { return (text["transcribe.proPrompt"], true) }
        return nil
    }
}

enum RecordingParts {
    struct Part: Sendable {
        var index: Int
        var sendFrom: Int64
        var sendTo: Int64

        /// The seconds of sound it has in common with the one before it of `parts`.
        func overlap(after parts: [Part]) -> Double {
            guard let before = parts.first(where: { $0.index == index - 1 }) else { return 0 }
            return Double(max(0, before.sendTo - sendFrom)) / 1000
        }
    }

    /// The parts of `milliseconds` of sound, the seams at the quietest moment near each even cut when `levels` (every 100 ms)
    /// are given.
    static func plan(_ milliseconds: Int64, levels: [Int] = []) async -> [Part] {
        let fields: [String: Any] = ["milliseconds": milliseconds, "levels": levels]
        let request = facadeRequest(fields)
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(.recordingParts, request) }
        return (facadeObject(answer)?["parts"] as? [[String: Any]] ?? []).compactMap { part in
            guard let index = (part["index"] as? NSNumber)?.intValue,
                  let from = (part["sendFrom"] as? NSNumber)?.int64Value,
                  let to = (part["sendTo"] as? NSNumber)?.int64Value else { return nil }
            return Part(index: index, sendFrom: from, sendTo: to)
        }
    }
}
