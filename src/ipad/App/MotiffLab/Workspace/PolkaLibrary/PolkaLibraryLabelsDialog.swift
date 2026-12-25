import SwiftUI

/// What «Метки приёмов» asks over its list (kit «Полка», «Метки приёмов»; canvas T-03's «Переименовать, удалить»;
/// brief 4.11.10): the labels to rename or delete, and the one question before a label goes from every place or
/// becomes one with another.
enum PolkaLibraryLabelAsking: Equatable {
    case all
    /// A label to take off every place.
    case delete(String)
    /// A label renamed onto the name of another: the two become one.
    case merge(String, into: String)
}

/// The dialogs of what «Метки приёмов» asks. A label is renamed or deleted in every piece at once (`edit`, the
/// screen's: LabelFiles through PolkaLibraryLabelEdit), told in a notice with «Вернуть»; deleting asks first, and so
/// does a rename onto a name another label has, which makes the two one.
struct PolkaLibraryLabelAskingDialog: View {
    let asking: PolkaLibraryLabelAsking
    @ObservedObject var catalogue: LabelCatalogue
    let text: UIText
    let ask: (PolkaLibraryLabelAsking?) -> Void
    let edit: (LabelFiles.Edit) -> Void

    var body: some View {
        switch asking {
        case .all:
            PolkaLibraryNamesDialog(
                title: text["polkaLibrary.labels.edit.title"], line: text["polkaLibrary.labels.edit.line"], icon: .mtag,
                items: catalogue.listed.labels.map { .init(name: $0.name, count: text.count("polkaPiece.label.places", $0.places)) },
                hand: true, text: text, renameSpoken: { text.format("polkaLibrary.labels.rename.spoken", $0) },
                removeSpoken: { text.format("polkaLibrary.labels.remove.spoken", $0) },
                clean: { LibraryShelf.clean(PolkaLabelWords.limited($0)) }, rename: rename,
                remove: { ask(.delete($0)) }, close: { ask(nil) })
        case .delete(let name):
            let places = catalogue.listed.labels.first { $0.name == name }?.places ?? 0
            PolkaLibraryConfirm(title: text.format("polkaLibrary.labels.remove.title", name),
                                line: places == 0 ? text["polkaLibrary.labels.remove.line.none"]
                                    : text.format("polkaLibrary.labels.remove.line", text.count("polkaLibrary.labels.placesFrom", places)),
                                action: text["polkaLibrary.labels.remove"], text: text, confirm: { edit(.delete(name)) },
                                close: { ask(.all) })
        case let .merge(name, other):
            PolkaLibraryConfirm(title: text["polkaLibrary.labels.merge.title"],
                                line: text.format("polkaLibrary.labels.merge.line", name, other),
                                action: text["polkaLibrary.labels.merge"], text: text, confirm: { edit(.rename(name, to: other)) },
                                close: { ask(.all) })
        }
    }

    /// A label's new name: onto the name of another label the screen asks first; else it is renamed.
    private func rename(_ old: String, to new: String) async {
        if let other = await catalogue.spelled(new), other != old {
            ask(.merge(old, into: other))
        } else {
            edit(.rename(old, to: new))
        }
    }
}

/// A label renamed or deleted in every piece at once, and that step taken back (brief 4.11.10; decision record 0044):
/// the files of the pieces that carry it are changed together or not at all (`LabelFiles`), its word with them
/// (`LabelWordsRecord`), and the library is read again. A words' file that cannot be changed stops only the edit of a label
/// no place carries, which is nothing but its word. No piece is on the screen while the library shows, so none takes the
/// step on itself.
@MainActor
enum PolkaLibraryLabelEdit {
    /// The edit made; throws music-core's or the disk's refusal, with nothing changed.
    static func apply(_ edit: LabelFiles.Edit, in catalogue: LabelCatalogue) async throws -> LabelFiles.Step {
        let name: String
        switch edit {
        case .rename(let from, _): name = from
        case .delete(let deleted): name = deleted
        }
        let files = await catalogue.files(with: name)
        let record = catalogue.words()
        let words = await record.edit(edit)
        guard words != nil || !files.isEmpty else { throw listKept }
        do {
            var step = try await LabelFiles.apply(edit, to: files, language: catalogue.library.language)
            step.words = words
            await read(catalogue)
            return step
        } catch {
            if let words { _ = record.undo(words) }
            throw error
        }
    }

    /// «Вернуть»: the step undone in every file it changed; throws when their labels have changed since.
    static func undo(_ step: LabelFiles.Step, in catalogue: LabelCatalogue) async throws {
        let record = catalogue.words()
        let words = step.words.flatMap { record.undo($0) }
        guard words != nil || !step.files.isEmpty else { throw listKept }
        do {
            _ = try await LabelFiles.undo(step, language: catalogue.library.language)
        } catch {
            if let words { _ = record.undo(words) }
            throw error
        }
        await read(catalogue)
    }

    /// The words' file could not be changed, and nothing else was to be.
    private static var listKept: ProjectError { ProjectError(message: UIText.current["polkaLibrary.told.labelsKept.list"]) }

    private static func read(_ catalogue: LabelCatalogue) async {
        await catalogue.library.reload()
        await catalogue.refresh()
    }
}
