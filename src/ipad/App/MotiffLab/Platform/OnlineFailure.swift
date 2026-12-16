import Foundation

/// Why a project saved online did not come (`OnlineProjects`, #335): signed out, not online any more, no connection, or
/// another problem of the API's. Here, below the folders, because the library says it too (`LibraryProblem`).
enum OnlineFailure: Error, Equatable, Sendable {
    case signedOut, notFound, offline, problem
}
