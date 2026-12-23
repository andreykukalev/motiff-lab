import Foundation

/// Waits for what another part tells a moment after it was asked (the player's engine, music-core), a second at most;
/// whether it came.
@MainActor
func settled(_ done: () -> Bool) async -> Bool {
    for _ in 0..<40 {
        if done() { return true }
        try? await Task.sleep(for: .milliseconds(25))
    }
    return done()
}
