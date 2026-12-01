import Foundation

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
}
