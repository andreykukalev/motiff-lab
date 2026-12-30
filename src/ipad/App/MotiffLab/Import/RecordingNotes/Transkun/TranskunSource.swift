import Accelerate
import CoreML

/// Transkun V2 (Yujia Yan, MIT) hearing a recording on this iPad: the window's spectrum (`TranskunSpectrum`), the network,
/// each key's notes from the network's scores (`TranskunPath`) and their touch and exact moments (`TranskunTouch`). Its two
/// models are made by tools/transkun, whose README says where they come from and what must be decided before a release.
actor TranskunSource: RecordingNotesSource {
    enum Failure: Error {
        case noModel(String)
        /// A model answered with something other than what it was made to.
        case answer(String)
    }

    nonisolated let engine = "transkun 2.0.1"

    /// The pedals' two keys in the network's answer, not used, before the piano's 88, the lowest of which is MIDI's 21.
    private static let pedals = 2
    private static let keys = 90
    private static let lowest = 21
    /// How many notes the second model takes at once.
    private static let batch = 256

    private struct Loaded {
        let net: MLModel
        let edges: MLModel
        let spectrum = TranskunSpectrum()
    }

    /// A note found: its key's place in the network's answer and its first and last frame.
    private struct Found {
        let key: Int
        let frames: ClosedRange<Int>
    }

    private var loaded: Loaded?

    func prepare() async throws {
        _ = try await ready()
    }

    func rest() {
        loaded = nil
    }

    func hear(_ window: Range<Int>, of url: URL) async throws -> [HeardSpan] {
        let models = try await ready()
        let sound = try WindowSound.read(window, of: url, rate: TranskunSpectrum.rate)
        let shape = [1, TranskunSpectrum.frames, TranskunSpectrum.bands, TranskunSpectrum.shapes]
        let spectrum = MLMultiArray(MLShapedArray(scalars: models.spectrum.input(sound), shape: shape))
        let answer = try await models.net.prediction(from: MLDictionaryFeatureProvider(dictionary: ["spectrum": spectrum]))
        let scores = try TranskunAnswer(answer, "score", shape: [1, Self.keys, TranskunSpectrum.frames, TranskunPath.row])
        let features = try TranskunAnswer(answer, "features", shape: [1, Self.keys, TranskunSpectrum.frames, TranskunPath.half])
        let found = (Self.pedals..<Self.keys).flatMap { key in
            TranskunPath.notes(scores.table([0, key])).map { Found(key: key, frames: $0) }
        }
        let touches = try await touches(of: found, features, with: models.edges)
        let byKey = Dictionary(grouping: zip(found, touches), by: \.0.key)
        return byKey.flatMap { key, notes in
            TranskunTouch.spans(key - Self.pedals + Self.lowest, notes.map { ($0.0.frames, $0.1) }, from: window.lowerBound)
        }
    }

    /// The models in memory: loaded once, for the processor and the Neural Engine. The graphics processor is left to the
    /// screen; the simulator has only the processor.
    private func ready() async throws -> Loaded {
        if let loaded { return loaded }
        let configuration = MLModelConfiguration()
        #if targetEnvironment(simulator)
        configuration.computeUnits = .cpuOnly
        #else
        configuration.computeUnits = .cpuAndNeuralEngine
        #endif
        func model(_ name: String) async throws -> MLModel {
            guard let url = Bundle.main.url(forResource: name, withExtension: "mlmodelc") else { throw Failure.noModel(name) }
            return try await MLModel.load(contentsOf: url, configuration: configuration)
        }
        let models = Loaded(net: try await model("TranskunNet"), edges: try await model("TranskunEdges"))
        loaded = models
        return models
    }

    /// What the second model says of each note found, by the network's features at its first and last frame.
    private func touches(of found: [Found], _ features: TranskunAnswer, with model: MLModel) async throws -> [TranskunTouch] {
        let width = TranskunPath.half
        var touches: [TranskunTouch] = []
        for start in stride(from: 0, to: found.count, by: Self.batch) {
            let notes = found[start..<min(found.count, start + Self.batch)]
            func input(_ frame: (Found) -> Int) -> MLMultiArray {
                let rows = notes.flatMap { features.row([0, $0.key, frame($0)]) }
                let empty = [Float](repeating: 0, count: Self.batch * width - rows.count)
                return MLMultiArray(MLShapedArray(scalars: rows + empty, shape: [Self.batch, width]))
            }
            let input = try MLDictionaryFeatureProvider(dictionary: ["first": input(\.frames.lowerBound), "last": input(\.frames.upperBound)])
            let answer = try await model.prediction(from: input)
            let velocity = try TranskunAnswer(answer, "velocity", shape: [Self.batch, TranskunTouch.velocities])
            let edges = try TranskunAnswer(answer, "edges", shape: [Self.batch, TranskunTouch.edges])
            touches += notes.indices.map { TranskunTouch(velocity: velocity.row([$0 - start])[...], edges: edges.row([$0 - start])[...]) }
        }
        return touches
    }
}
