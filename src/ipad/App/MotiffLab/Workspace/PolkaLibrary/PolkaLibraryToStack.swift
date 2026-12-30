import SwiftUI

/// What the library does to the stack (`LibraryStack`; instruction of 30 December, part 11) and tells of it: the sign of a row, the
/// pieces ticked with «Выбрать», «Сделать стопкой» of a playlist. A piece put on or taken off by its sign is told by the sign alone.
@MainActor
struct PolkaLibraryToStack {
    let stack: LibraryStack
    let text: UIText
    let tell: (PolkaLibraryNotice.What) -> Void

    /// The sign of the piece's row; in the stack's own section `shown` are the ids of its rows, one taken off goes back to its place.
    func sign(of entry: LibraryEntry, inOrderOf shown: [String] = []) -> PolkaStackSign {
        PolkaStackSign(title: entry.title, held: stack.holds(entry), able: entry.project != nil, text: text) {
            told(stack.holds(entry) ? stack.remove([entry]) : stack.put([entry], inOrderOf: shown))
        }
    }

    /// «Добавить в стопку» of the pieces ticked, at its end in the order given.
    func put(_ pieces: [LibraryEntry]) {
        let edit = stack.put(pieces)
        if edit == .unchanged { tell(.ofStack(.words(text["polkaStack.has"]))) } else { told(edit) { .added($0) } }
    }

    /// «Сделать стопкой» with an empty stack and «Заменить стопку»; `name`, the playlist a stack saved nowhere becomes first.
    func replace(with playlist: ShelfPlaylist, keepingAs name: String? = nil) {
        Task { told(await stack.replace(with: playlist, keepingAs: name)) { .made($0) } }
    }

    /// «Объединить».
    func join(with playlist: ShelfPlaylist) {
        told(stack.join(with: playlist)) { .added($0) }
    }

    func told(_ edit: StackEdit, _ news: ((StackStep) -> PolkaLibraryStackNews)? = nil) {
        switch edit {
        case .done(let step): if let news { tell(.ofStack(news(step))) }
        case .failed: tell(.ofStack(.words(text["polkaStack.failed"])))
        case .unchanged: break
        }
    }
}

/// What the library tells of the stack (PolkaLibraryNotice).
enum PolkaLibraryStackNews: Equatable {
    /// A playlist made the stack; pieces put on it, several at once.
    case made(StackStep), added(StackStep)
    /// Such a step taken back.
    case back
    /// Why nothing was done.
    case words(String)

    /// What «Отменить» takes back.
    var step: StackStep? {
        switch self {
        case .made(let step), .added(let step): step
        case .back, .words: nil
        }
    }

    /// How many of the stack's pieces are on this iPad, as the choice and the section count them.
    private static func here(_ stack: PieceStack) -> Int { stack.items.filter { $0.file != nil }.count }

    func words(_ text: UIText) -> (String, String?) {
        switch self {
        case .made(let step):
            guard !step.before.items.isEmpty else { return (text["polkaStack.made"], nil) }
            guard case .made(let playlist)? = step.playlist else { return (text["polkaStack.replaced"], nil) }
            return (text["polkaStack.replaced"], text.format("polkaStack.replaced.kept", playlist.name))
        case .added(let step):
            return (text.format("polkaStack.put.told", text.count("polkaLibrary.pieces", Self.here(step.after) - Self.here(step.before))), nil)
        case .back: return (text["polkaStack.back"], nil)
        case .words(let words): return (words, nil)
        }
    }
}
