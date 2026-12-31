import SwiftUI

/// What the library tells at its foot, the one owner of the notice and its time (PolkaNoticeWait), and the way back of what it told: a
/// label renamed or deleted in every piece, and a change of the stack.
@MainActor
final class PolkaLibraryTelling: ObservableObject {
    @Published private(set) var notice: PolkaLibraryNotice?
    private let wait = PolkaNoticeWait()

    /// A message at the screen's foot for the kit's time.
    func tell(_ what: PolkaLibraryNotice.What, _ text: UIText) {
        let shown = PolkaLibraryNotice(what, text)
        notice = shown
        wait.begin(shown.told) { [weak self] in if self?.notice?.id == shown.id { self?.notice = nil } }
    }

    /// The step of the notice shown taken back, and said.
    func takeBack(_ step: PolkaLibraryNotice.Back, labels: LabelCatalogue, library: LibraryModel, stack: LibraryStack) {
        notice = nil
        let text = UIText.of(library.language)
        Task {
            switch step {
            case .labels(let step):
                await library.closeInUse()
                do {
                    try await PolkaLibraryLabelEdit.undo(step, in: labels)
                    tell(.labelsBack, text)
                } catch {
                    tellLabelsKept(error, text)
                }
            case .stack(let step):
                tell(await stack.undo(step) ? .ofStack(.back) : .ofStack(.words(text["polkaStack.failed"])), text)
            }
        }
    }

    /// A label renamed or deleted in every piece, told with «Вернуть»; a refusal is told in its own words.
    func editLabels(_ edit: LabelFiles.Edit, in labels: LabelCatalogue, library: LibraryModel) {
        let text = UIText.of(library.language)
        Task {
            // Its labels are written into its file, past the piece open under the library.
            await library.closeInUse()
            do {
                let step = try await PolkaLibraryLabelEdit.apply(edit, in: labels)
                if case .rename = edit { tell(.labelRenamed(step), text) } else { tell(.labelDeleted(step), text) }
            } catch {
                tellLabelsKept(error, text)
            }
        }
    }

    /// The labels stayed as they were: said in music-core's or the disk's own words.
    private func tellLabelsKept(_ error: Error, _ text: UIText) {
        tell(.labelsKept((error as? ProjectError)?.message ?? error.localizedDescription), text)
    }
}
