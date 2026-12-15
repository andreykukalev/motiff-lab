import SwiftUI

/// The library's projects online on its screen (0014, #335, version 0.2): «Нет на этом iPad», the lines of the conflicts a
/// pass resolved, and the screen's asks of its sync (`LibrarySync`, which owns the passes and what they found).
extension LibraryView {
    /// «Нет на этом iPad» at the end of the pieces, while a project saved online is not here.
    var onlineTab: OnlineTab? {
        guard !sync.online.isEmpty else { return nil }
        return OnlineTab(projects: sync.online) { project in Task { await getHere(project) } }
    }

    /// One sync pass while saving online is on, then the projects saved online not here (`LibrarySync.refresh`).
    func refreshOnline() async {
        await sync.refresh(account, library, syncOn: syncOn)
    }

    /// The library's Delete, here and online (`LibrarySync.deleteHereAndOnline`).
    func deleteHereAndOnline(_ url: URL) {
        sync.deleteHereAndOnline([url], account, library, syncOn: syncOn)
    }

    /// Get it here (#335, `LibrarySync.getHere`).
    func getHere(_ project: OnlineProject) async {
        await sync.getHere(project, account, library)
    }

    /// The pieces the last pass resolved with a conflict, a line each, and «Скрыть».
    var conflictLines: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            ForEach(sync.conflicts.indices, id: \.self) { index in
                Text(sync.conflicts[index].line(text))
                    .dsType(.label)
                    .foregroundStyle(Color.ds("ink-2"))
            }
            Button(text["sync.hide"]) { sync.hideConflicts() }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        }
    }
}

extension LibrarySync {
    /// A previous copy's title in `text`'s words, «{0} (прежняя копия, 11.11.2026, 20:40)», "{0}" standing for the
    /// piece's title.
    static func copyTitle(_ text: UIText) -> @Sendable (Date) -> String {
        let previous = text.format("sync.previousCopy", "{0}", "%@")
        let language = text.language
        return { made in previous.replacingOccurrences(of: "%@", with: when(made, language: language)) }
    }

    /// "11.11.2026, 20:40" in the interface's language, for a previous copy's title.
    nonisolated private static func when(_ date: Date, language: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language)
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
