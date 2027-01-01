import Foundation
import MotiffLabCore
import os

/// How far a call on a package is: the pieces done, and the bytes of their files copied in all.
struct PackageProgress: Equatable, Sendable {
    let pieces: Int
    let bytes: Int64
}

/// music-core's calls on packages of pieces (decision record 0051; docs/package-file.md, "The calls"). A package can take
/// minutes to copy, so each call runs on a thread of its own beside the core's one (`MusicCore.run`), with the 8 MB stack
/// the .NET runtime expects: the piece on the screen goes on answering. Cancelling the task stops the call at its next step;
/// it then answers "stopped".
enum PackageCore {
    enum Name: String {
        case make = "package.make"
        case look = "package.look"
        case add = "package.add"
        case unmark = "package.unmark"
    }

    /// The call's answer as its type, or why there is none. `progress` is told on the call's thread.
    static func call<Answer: Decodable>(
        _ name: Name, _ fields: [String: Any], as type: Answer.Type, progress: @escaping @Sendable (PackageProgress) -> Void = { _ in }
    ) async -> Result<Answer, PackageFailure> {
        let text = await run(name, facadeRequest(fields), progress)
        if let failure = PackageFailure(answer: text) { return .failure(failure) }
        return FacadeAnswer.decode(type, text, of: name.rawValue).map { .success($0) } ?? .failure(.failed(message: nil))
    }

    private static func run(_ name: Name, _ request: String, _ progress: @escaping @Sendable (PackageProgress) -> Void) async -> String {
        let steps = Steps(progress)
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let thread = Thread {
                    continuation.resume(returning: autoreleasepool { answer(name, request, steps) })
                }
                thread.name = "music-core packages"
                thread.stackSize = 8 << 20
                thread.qualityOfService = .userInitiated
                thread.start()
            }
        } onCancel: {
            steps.stop()
        }
    }

    private static func answer(_ name: Name, _ request: String, _ steps: Steps) -> String {
        withExtendedLifetime(steps) {
            MusicCore.take(ml_package(name.rawValue, request, { context, pieces, bytes in
                guard let context else { return 1 }
                return Unmanaged<Steps>.fromOpaque(context).takeUnretainedValue().goesOn(PackageProgress(pieces: Int(pieces), bytes: bytes)) ? 1 : 0
            }, Unmanaged.passUnretained(steps).toOpaque()))
        }
    }

    /// What the C function calls back: the progress told, and whether the call goes on.
    private final class Steps: Sendable {
        private let stopped = OSAllocatedUnfairLock(initialState: false)
        private let progress: @Sendable (PackageProgress) -> Void

        init(_ progress: @escaping @Sendable (PackageProgress) -> Void) {
            self.progress = progress
        }

        func stop() {
            stopped.withLock { $0 = true }
        }

        func goesOn(_ now: PackageProgress) -> Bool {
            guard !stopped.withLock({ $0 }) else { return false }
            progress(now)
            return true
        }
    }
}
