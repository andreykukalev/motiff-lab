import Foundation
import Network

/// The connection of this iPad, one rule for every request (v1.8 с-1, с-2): the sign-in's (`AccessToken`) and the scan
/// server's (`ScanServer`).
enum Connection {
    /// Whether a request failed because this iPad has no connection now (none, or mobile data not allowed), rather than
    /// because the server did not answer.
    static func isOffline(_ error: Error) -> Bool {
        let error = error as NSError
        return error.domain == NSURLErrorDomain
            && [NSURLErrorNotConnectedToInternet, NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff].contains(error.code)
    }

    /// Tells whether this iPad has no connection, now and as it goes or comes back, until the task that follows it ends.
    @MainActor static func follow(_ told: @MainActor (Bool) -> Void) async {
        for await path in NWPathMonitor() { told(path.status == .unsatisfied) }
    }

    /// Whether this iPad has no connection at this moment, for a failure that came without its error (MSAL's native
    /// authentication gives only words).
    static func isOfflineNow() async -> Bool {
        await NWPathMonitor().first { _ in true }?.status == .unsatisfied
    }
}
