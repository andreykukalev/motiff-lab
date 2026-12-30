import SwiftUI

/// Under the stack's rows (canvas SP-02): whether it is saved as a playlist and what can be done about that, and «Убрать все». Saved
/// a moment ago, its name stands ready in a field; all taken off, «Отменить» stands in the same place.
struct PolkaStackFoot: View {
    /// What the foot remembers while the list is open.
    struct Kept: Equatable {
        /// The playlist the stack was saved as now, whose name can be written.
        var saved: String?
        /// «Убрать все», to be taken back.
        var cleared: StackStep?
    }

    @ObservedObject var stack: LibraryStack
    let another: PolkaAnotherPiece
    @Binding var kept: Kept
    /// What was not done, in words; nil: the change was made.
    let tell: (String?) -> Void

    private var text: UIText { another.text }

    var body: some View {
        PolkaFlow(spacing: PolkaSpace.sm) {
            if stack.rows.isEmpty {
                if let step = kept.cleared {
                    said(text["polkaStack.cleared"])
                    Button(text["polkaStack.undo"]) { undo(step) }.buttonStyle(.polka(.normal, place: .panel))
                }
            } else {
                keeping
                Button(text["polkaStack.clear"], action: clear).buttonStyle(.polka(.text, place: .panel))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var keeping: some View {
        switch stack.keeping {
        case .nowhere:
            save("polkaStack.save")
        case .saved(let playlist) where playlist.id == kept.saved:
            PolkaStackName(name: playlist.name, text: text) { await rename(playlist, to: $0, closing: $1) }
        case .saved(let playlist):
            said(text.format("polkaStack.savedAs", playlist.name))
        case .differs(let playlist):
            said(text.format("polkaStack.differs", playlist.name))
            Button(text["polkaStack.update"]) { Task { ended(await stack.update(), ofPlaylist: true) } }.buttonStyle(.polka(.normal, place: .panel))
            save("polkaStack.saveNew")
        }
    }

    private func said(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: PolkaSize.controlCompact)
            .padding(.leading, PolkaSpace.xs)
    }

    private func save(_ words: String) -> some View {
        Button(text[words]) {
            Task {
                let edit = await stack.save()
                if case .done(let step) = edit, case .made(let playlist)? = step.playlist { kept.saved = playlist.id }
                ended(edit, ofPlaylist: true)
            }
        }
        .buttonStyle(.polka(.normal, place: .panel))
    }

    private func clear() {
        let edit = stack.clear()
        if case .done(let step) = edit { kept.cleared = step }
        ended(edit)
    }

    private func undo(_ step: StackStep) {
        Task {
            if await stack.undo(step) { kept.cleared = nil } else { ended(.failed) }
        }
    }

    private func ended(_ edit: StackEdit, ofPlaylist: Bool = false) {
        tell(edit == .failed ? ofPlaylist ? playlistsKept : text["polkaStack.failed"] : nil)
    }

    private var playlistsKept: String { text["polkaLibrary.told.playlists"] + ". " + text["polkaLibrary.told.again"] }

    /// Whether the playlist has the name now. The list closing with a name that was not taken, the piece's screen says so.
    private func rename(_ playlist: ShelfPlaylist, to name: String, closing: Bool) async -> Bool {
        let problem: String?
        switch await another.library.renamePlaylist(playlist.id, to: name) {
        case .done: problem = nil
        case .taken(let other): problem = text.format("polkaStack.name.taken", other.name)
        case .failed: problem = playlistsKept
        }
        if closing, let problem { another.say(problem) } else { tell(problem) }
        return problem == nil
    }
}

/// «Сохранена» and the new playlist's name in a field, kept as the writing ends or the list closes.
private struct PolkaStackName: View {
    let name: String
    let text: UIText
    /// Whether the playlist took the name; asked for as the list closes too.
    let rename: (_ name: String, _ closing: Bool) async -> Bool
    @State private var typed: String
    /// The name the playlist is being given.
    @State private var asked: String?
    @FocusState private var focused: Bool

    init(name: String, text: UIText, rename: @escaping (_ name: String, _ closing: Bool) async -> Bool) {
        self.name = name
        self.text = text
        self.rename = rename
        _typed = State(initialValue: name)
    }

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(text["polkaStack.saved"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink).fixedSize()
            TextField(text["polkaStack.name"], text: $typed)
                .polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                .focused($focused)
                .submitLabel(.done)
                .padding(.horizontal, PolkaSpace.md)
                .frame(idealWidth: PolkaStackMeasure.name)
                .polkaField(focused: focused)
        }
        .padding(.leading, PolkaSpace.xs)
        .onChange(of: focused) { _, now in if !now { keep() } }
        .onDisappear { keep(closing: true) }
    }

    /// An empty name, or one the playlist did not take, leaves the one it had.
    private func keep(closing: Bool = false) {
        guard let written = LibraryShelf.clean(typed) else { return typed = name }
        guard written != name, written != asked else { return }
        asked = written
        Task {
            if await !rename(written, closing) { typed = name }
            asked = nil
        }
    }
}
