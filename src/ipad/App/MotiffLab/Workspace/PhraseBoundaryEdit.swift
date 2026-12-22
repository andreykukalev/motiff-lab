import Foundation

/// An edit of a boundary with the pencil's tool (canvas B-17): one set at a tick, the one at a tick taken away, or one
/// moved from a tick to another. A value alone; who makes the edit is PhraseSignsModel.
enum PhraseBoundaryEdit: Equatable, Sendable {
    case set(Double)
    case remove(Double)
    case move(from: Double, to: Double)

    /// The edit as `phrases.edit` takes it.
    var request: String {
        switch self {
        case .set(let at): "{\"start\": \(Int(at))}"
        case .remove(let at): "{\"remove\": \(Int(at))}"
        case let .move(from, to): "{\"move\": {\"from\": \(Int(from)), \"to\": \(Int(to))}}"
        }
    }
}
