import Combine
import Foundation

/// «Как называть ноты» changed while a piece is open (canvas IN-28, B-135: «Меняется везде сразу»): music-core is told, so all it
/// writes of the piece from now names notes so, and what is on the screen with names in it is read again.
@MainActor
enum PolkaPieceNames {
    /// Follows the choice for `piece` as long as what it returns is kept; `shown`, what shows notes' names, each read their own
    /// anew after music-core took it.
    static func follow(for piece: OpenPiece, language: String, shown: [@MainActor () -> Void]) -> AnyCancellable {
        // The choice told music-core last: the next one waits for it, so the one made last is the one it keeps.
        var told: Task<Void, Never>?
        let id = piece.id
        return NoteNaming.changes.sink { naming in
            let before = told
            told = Task {
                await before?.value
                let request = facadeRequest(["language": language, "naming": naming.rawValue])
                _ = await MusicCore.run { PieceCore(piece: id).send(.language, request) }
                shown.forEach { $0() }
            }
        }
    }
}
