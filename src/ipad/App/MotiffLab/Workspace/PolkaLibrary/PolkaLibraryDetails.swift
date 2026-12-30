import SwiftUI

/// «Сведения о пьесе» (brief 4.1.7; canvas B-61): the piece's title, with a line under it when the lines of its
/// paper could not be read (`PolkaLibraryLinesUnread`), with «Вернуть из файла» while it is not what the file
/// says and what the file says under it; its composer, with the library's composers that hold what is typed; what
/// music-core read of its music, the key, metre and tempo of its card, only said (Andrei's answer 7 of 21.12); its tags as
/// chips, each taken off by its cross, a new one typed with the library's tags that hold it (how many pieces each has) and
/// the typed one as a new tag; the playlists it is on, ticked, and «Новый плейлист». «Сохранить сведения» (answer 3 of
/// 18.12) writes them through the kept paths (`PieceDetailsFile.save`, the title kept only when it is not the file's
/// own; `LibraryModel.keepPlaylists`) and the library is read again. A piece the app carries says its edition and licence, from the app's own list of them
/// (`StarterPiece.source`). At the foot, across the dialog, «Удалить пьесу…» with the bin, in `danger`, which asks first (`delete`: it cannot be undone).
struct PolkaLibraryDetails: View {
    let entry: LibraryEntry
    @ObservedObject var library: LibraryModel
    let text: UIText
    /// The piece's number in music-core while it is the one on the screen («Ещё» of the piece screen): its details are
    /// set on the open piece.
    var open: Int32?
    let close: () -> Void
    let delete: () -> Void

    private enum Field: Hashable { case title, composer, playlist }

    /// What the fields hold, to know it from what was saved.
    struct Typed: Equatable {
        var title, composer: String
        var tags, playlists: [String]

        /// Whether what the piece's file keeps differs: the playlists are the library's own, kept for a piece only to be read too.
        func changesPiece(from written: Typed) -> Bool {
            title != written.title || composer != written.composer || tags != written.tags
        }
    }

    @State private var title: String
    @State private var fileTitle: String
    @State private var composer: String
    @State private var tags: [String]
    @State private var newTag = ""
    @State private var playlists: [String]
    @State private var known: [String]
    @State private var newPlaylist = ""
    @State private var addingPlaylist = false
    @State private var saving = false
    /// What «Сохранить сведения» kept last here; nil before it.
    @State private var saved: Typed?
    /// The fields as the piece's file has them: as the dialog opened, then as last written.
    @State private var written: Typed
    /// The fields as the dialog opened: one that was empty then keeps the line of a field to write in (E-form-5).
    @State private var opened: Typed
    @State private var problem: String?
    @State private var lines: LinesAnswer?
    @FocusState private var focus: Field?
    @EnvironmentObject private var facts: PolkaLibraryFacts
    /// The piece the app carries this one is a copy of, for its edition and licence.
    private let starter: StarterPiece?

    init(entry: LibraryEntry, library: LibraryModel, text: UIText, open: Int32? = nil,
         close: @escaping () -> Void, delete: @escaping () -> Void) {
        self.entry = entry
        self.library = library
        self.text = text
        self.open = open
        self.close = close
        self.delete = delete
        starter = StarterPieces.all.first { library.copy(of: $0) == entry.url }
        let summary = library.summaries[entry.url]
        // The title as the library shows it: the player's, the one the score names, else the file's name.
        let opened = Typed(title: summary?.playersTitle ?? entry.title, composer: summary?.playersComposer ?? entry.composer ?? "",
                           tags: summary?.tags ?? entry.tags, playlists: entry.playlists)
        _written = State(initialValue: opened)
        _opened = State(initialValue: opened)
        _title = State(initialValue: opened.title)
        let named = summary?.titleFrom == "file" ? summary?.title : nil
        _fileTitle = State(initialValue: named ?? ProjectFiles.title(of: entry.url.lastPathComponent))
        _composer = State(initialValue: opened.composer)
        _tags = State(initialValue: opened.tags)
        _playlists = State(initialValue: opened.playlists)
        _known = State(initialValue: entry.playlists.reduce(library.shelfPlaylists.map(\.name)) { LibraryShelf.adding($1, to: $0) })
    }

    var body: some View {
        PolkaDialog(title: text["polkaLibrary.details"], width: PolkaMeasure.dialogNarrowWidth, close: close) {
            if saved == typed, newTag.isEmpty, newPlaylist.isEmpty {
                PolkaDialogSaved(text: text)
            } else {
                Button(text["polkaLibrary.details.save"]) { Task { await save() } }
                    .buttonStyle(.polka(.text))
                    .disabled(saving)
            }
            PolkaCloseButton(title: text["polkaLibrary.close"], close: close)
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.lg) {
                titleField
                PolkaLibraryLinesUnread(lines: lines, text: text)
                composerField
                musicLine
                PolkaLibraryTagsField(tags: $tags, typed: $newTag, library: library, text: text, opensEmpty: opened.tags.isEmpty)
                playlistsList
                if let source = starter?.source { PolkaLibraryEdition(source: source, text: text) }
                if let problem {
                    Text(problem).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink)
                }
            }
        } footer: {
            Button(action: delete) {
                Label { Text(text["polkaLibrary.delete.ask"]) } icon: { PolkaIcon(.trash, size: PolkaMeasure.iconMedium) }
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.polka(.danger))
            .accessibilityHint(text["polkaLibrary.delete.hint"])
            .padding(PolkaSpace.xl)
            .overlay(alignment: .top) { PolkaRule() }
        }
        .task { await readFile() }
        .task { lines = await LinesAnswer.read(entry.url, open: open) }
    }

    private var typed: Typed { Typed(title: title, composer: composer, tags: tags, playlists: playlists) }

    private func caption(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.textMuted).accessibilityAddTraits(.isHeader)
    }

    private var titleField: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            PolkaLabelledField(label: text["polkaLibrary.details.title"], focused: focus == .title) {
                if LibraryShelf.playersTitle(title, file: fileTitle) != nil {
                    Button { title = fileTitle } label: {
                        Text(text["polkaLibrary.details.fromFile"]).polkaText(PolkaType.caption.medium).underline()
                            .frame(minHeight: PolkaSize.touchMin)
                    }
                    .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.xs))
                    // Its touch is higher than the row of the names, which it does not make higher (B-61).
                    .padding(.vertical, -PolkaFormMeasure.inset)
                }
            } field: {
                TextField(fileTitle, text: $title)
                    .focused($focus, equals: .title)
                    .accessibilityLabel(text["polkaLibrary.details.title"])
                    .padding(.trailing, PolkaFormMeasure.inset)
            }
            Text(text.format("polkaLibrary.details.inFile", fileTitle)).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
        }
    }

    private var composerField: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            PolkaLabelledField(label: text["polkaLibrary.details.composer"], focused: focus == .composer, opensEmpty: opened.composer.isEmpty) {
                // One rule for a piece without a composer (L2-03): the empty field says what its card says, «композитор не указан».
                TextField(text["polkaLibrary.noComposer"], text: $composer)
                    .focused($focus, equals: .composer)
                    .accessibilityLabel(text["polkaLibrary.details.composer"])
                    .padding(.trailing, PolkaFormMeasure.inset)
            }
            if focus == .composer {
                PolkaLibrarySuggestions(rows: LibraryShelf.composerSuggestions(composer, library.composers).map { name in
                    PolkaLibrarySuggestion(icon: .user, title: name, detail: nil) { composer = name }
                })
            }
        }
    }

    /// The key, metre and tempo as the piece's card says them, the key the app assumed marked as on the card.
    @ViewBuilder private var musicLine: some View {
        let card = facts.cards[entry.url]
        if let words = PolkaLibraryFactsWords.music(card, text: text) {
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                caption("polkaLibrary.details.music")
                Text(PolkaTempoMark.line(words, PolkaType.body)).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                    .accessibilityLabel(PolkaLibraryFactsWords.music(card, spoken: true, text: text) ?? words)
            }
        }
    }

    private var playlistsList: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            caption("polkaLibrary.playlists")
            ForEach(known, id: \.self) { name in
                PolkaLibraryCheckbox(title: name, isOn: Binding { ticked(name) } set: { tick(name, $0) })
            }
            if addingPlaylist {
                TextField(text["polkaLibrary.details.playlistName"], text: $newPlaylist)
                    .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                    .focused($focus, equals: .playlist)
                    .submitLabel(.done)
                    .onSubmit(addTypedPlaylist)
                    .padding(.horizontal, PolkaSpace.md)
                    .polkaField(focused: focus == .playlist, opensEmpty: true)
            } else {
                Button {
                    addingPlaylist = true
                    focus = .playlist
                } label: {
                    Label { Text(text["polkaLibrary.details.newPlaylist"]) } icon: { PolkaIcon(.plus, size: PolkaMeasure.iconMedium) }
                }
                .buttonStyle(.polka(.text))
                .polkaTextButtonAtColumnStart()
            }
        }
        .polkaUnavailable(library.playlistsEditable ? nil : text["polkaLibrary.details.playlistsLocked"])
    }

    private func ticked(_ name: String) -> Bool {
        playlists.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    private func tick(_ name: String, _ on: Bool) {
        playlists.removeAll { $0.caseInsensitiveCompare(name) == .orderedSame }
        if on { playlists.append(name) }
    }

    private func addTypedPlaylist() {
        if let clean = LibraryShelf.clean(newPlaylist) {
            known = LibraryShelf.adding(clean, to: known)
            tick(known.first { $0.caseInsensitiveCompare(clean) == .orderedSame } ?? clean, true)
        }
        newPlaylist = ""
        addingPlaylist = false
    }

    /// Whether the title in the field is what the file was `thought` to say, and none of the player's own.
    static func isFiles(_ title: String, thought: String, players: String?) -> Bool {
        players == nil && title == thought
    }

    /// What the file itself says of its title: the field takes it only where it holds what the file was thought to say, never
    /// a title of the player's, which may be the file's name too (#1377).
    private func readFile() async {
        guard let file = await PieceDetailsFile.fromFile(entry.url), file.titleFrom == "file", let named = file.title else { return }
        if Self.isFiles(title, thought: fileTitle, players: players) {
            title = named
            written.title = named
        }
        fileTitle = named
    }

    /// The title the player gave the piece before; nil: the file's own.
    private var players: String? { library.summaries[entry.url]?.playersTitle }

    /// The player's title to keep: the one they gave before while the field still holds it, whatever the file is thought to
    /// say (a file with no title of its own is called by the project's name, which may be the player's; #1377).
    static func kept(_ title: String, players: String?, file: String) -> String? {
        if let players, LibraryShelf.clean(title) == players { return players }
        return LibraryShelf.playersTitle(title, file: file)
    }

    /// Why the details were not kept: a piece a later build saved says so, for trying again cannot help.
    static func problem(readOnly: Bool, text: UIText) -> String {
        text[readOnly ? "polkaLibrary.details.readOnly" : "polkaLibrary.details.notSaved"]
    }

    /// «Сохранить сведения»: the title, composer and tags, where they changed, into the file, the playlists into the library's playlists file, the
    /// library read again; the dialog stays and says «Сохранено», or which step failed.
    private func save() async {
        saving = true
        problem = nil
        defer { saving = false }
        tags = LibraryShelf.adding(newTag, to: tags, library: library.tags)
        newTag = ""
        addTypedPlaylist()
        let kept = typed
        if kept.changesPiece(from: written) {
            do {
                try await PieceDetailsFile.save(entry.url, open: open, title: Self.kept(kept.title, players: players, file: fileTitle),
                                                composer: LibraryShelf.clean(kept.composer), tags: kept.tags)
                written = kept
            } catch {
                problem = Self.problem(readOnly: library.summaries[entry.url]?.readOnly == true, text: text)
                return
            }
        }
        var listed = true
        if library.playlistsEditable { listed = await library.keepPlaylists(of: entry.url, kept.playlists) }
        await library.reload()
        guard listed else {
            problem = text["polkaLibrary.details.playlistsFailed"]
            return
        }
        saved = kept
    }
}

/// The tags of a piece in B-61's field: each a chip with its cross, then the tag being typed; under the field while it is
/// typed in, the library's tags (all of them before a letter is typed, then those holding what is typed) with how many
/// pieces each has, and the typed one as a new tag (brief 4.1.14: «с подсказками»). `offersAll` keeps them there with the
/// field not typed in, where putting a tag is all the dialog does (S7 of the 1.22 screen check).
struct PolkaLibraryTagsField: View {
    @Binding var tags: [String]
    @Binding var typed: String
    let library: LibraryModel
    let text: UIText
    let opensEmpty: Bool
    var offersAll = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            Text(text["polkaLibrary.tags"]).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.textMuted)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: PolkaSpace.xs) {
                    ForEach(tags, id: \.self) { tag in chip(tag) }
                    TextField(text["polkaLibrary.details.newTag"], text: $typed)
                        .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(add)
                        .frame(minWidth: PolkaLibraryMeasure.materialsColumn)
                        .accessibilityLabel(text["polkaLibrary.details.newTag"])
                }
                .padding(.horizontal, PolkaSpace.sm)
            }
            .polkaField(focused: focused, opensEmpty: opensEmpty)
            if focused || offersAll { PolkaLibrarySuggestions(rows: suggestions) }
        }
    }

    private func chip(_ tag: String) -> some View {
        Button {
            tags.removeAll { $0 == tag }
        } label: {
            HStack(spacing: PolkaSpace.xs) {
                Text(tag).polkaText(PolkaType.labelSm)
                PolkaIcon(.x, size: PolkaMeasure.iconSmall)
            }
            .foregroundStyle(PolkaColor.ink)
            .padding(.horizontal, PolkaSpace.sm)
            .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .background(PolkaColor.surface3, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
        .accessibilityLabel(text.format("polkaLibrary.details.removeTag", tag))
    }

    private var suggestions: [PolkaLibrarySuggestion] {
        var rows = LibraryShelf.suggestions(library.tags, excluding: tags, typed: typed).map { tag in
            let count = text.count("polkaLibrary.pieces", PolkaLibraryList.tagged(tag, in: library.entries))
            return PolkaLibrarySuggestion(icon: .tag, title: tag, detail: count) { pick(tag) }
        }
        if let typedTag = LibraryShelf.clean(typed), !library.tags.contains(where: { $0.caseInsensitiveCompare(typedTag) == .orderedSame }) {
            let isNew = text.format("polkaLibrary.details.isNewTag", typedTag)
            rows.append(PolkaLibrarySuggestion(icon: .tag, title: isNew, detail: nil, pick: add))
        }
        return rows
    }

    private func add() {
        tags = LibraryShelf.adding(typed, to: tags, library: library.tags)
        typed = ""
    }

    private func pick(_ tag: String) {
        tags = LibraryShelf.adding(tag, to: tags, library: library.tags)
        typed = ""
    }
}

/// One line offered under a field: its icon, its words and, at its end, a count.
struct PolkaLibrarySuggestion: Identifiable {
    let icon: PolkaIconName
    let title: String
    let detail: String?
    let pick: () -> Void
    var id: String { title }
}

/// The lines offered under a field (B-61): on the window's white, ruled between, each 44 high.
struct PolkaLibrarySuggestions: View {
    let rows: [PolkaLibrarySuggestion]

    var body: some View {
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ForEach(rows) { row in
                    Button(action: row.pick) {
                        HStack(spacing: PolkaSpace.sm) {
                            PolkaIcon(row.icon, size: PolkaMeasure.iconSmall)
                            Text(row.title).polkaText(PolkaType.label)
                            Spacer(minLength: PolkaSpace.sm)
                            if let detail = row.detail { Text(detail).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
                        }
                        .foregroundStyle(PolkaColor.ink)
                        .padding(.horizontal, PolkaSpace.md)
                        .frame(minHeight: PolkaSize.touchMin)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PolkaPressStyle(cornerRadius: 0))
                    .overlay(alignment: .bottom) { if row.id != rows.last?.id { PolkaRule() } }
                }
            }
            .polkaRaised()
        }
    }
}
