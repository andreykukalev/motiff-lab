import Foundation

extension AccountOptions {
    /// Where a path of the Motiff Lab API is.
    func address(of path: String) -> URL? {
        URL(string: api.hasSuffix("/") ? api : api + "/").flatMap { URL(string: path, relativeTo: $0) }
    }
}
