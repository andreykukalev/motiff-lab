import SwiftUI

/// Nothing found (brief 4.1.4: «пустой результат — отдельное состояние», 6.4, 6.8.2 item 9; canvas B-143): what was
/// asked in `title-panel`, where the search looks and, while a filter narrows, which one, how many the search finds
/// without it and «Искать без фильтров», the one way back from here (E-polka-library-7). Said to VoiceOver as it appears (kit rules, «Имена и
/// объявления»: «ничего не нашлось»).
struct PolkaLibraryNothingFound: View {
    let query: LibraryQuery
    let withoutFilters: Int?
    let text: UIText
    let clearFilters: () -> Void

    var body: some View {
        VStack(spacing: PolkaSpace.md) {
            Text(title)
                .polkaText(PolkaType.titlePanel)
                .foregroundStyle(PolkaColor.ink)
                .accessibilityAddTraits(.isHeader)
            Text(line)
                .polkaText(PolkaType.body)
                .foregroundStyle(PolkaColor.textMuted)
            if withoutFilters != nil {
                Button(text["polkaLibrary.empty.withoutFilters"], action: clearFilters)
                    .buttonStyle(.polka(.main))
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, PolkaSpace.xxl)
        .padding(.top, PolkaSpace.xxxl)
        .onAppear { UIAccessibility.post(notification: .announcement, argument: title) }
    }

    private var title: String {
        let search = query.search.trimmingCharacters(in: .whitespacesAndNewlines)
        return search.isEmpty ? text["polkaLibrary.empty.title"] : text.format("polkaLibrary.empty.titleFor", search)
    }

    /// «Поиск идёт по …», then the filter that narrows and what the search finds without it.
    private var line: String {
        let looks = text["polkaLibrary.empty.where"]
        guard let found = withoutFilters else { return looks }
        let filters = Self.filters(query, text)
        let without = text.count("polkaLibrary.empty.found", found)
        let narrows = filters.count == 1
            ? text.format("polkaLibrary.empty.oneFilter", filters[0], without)
            : text.format("polkaLibrary.empty.filters", filters.joined(separator: ", "), without)
        return looks + " " + narrows
    }

    /// The filters set, in words: «по тегу «разучиваю»».
    static func filters(_ query: LibraryQuery, _ text: UIText) -> [String] {
        var said: [String] = []
        if let composer = query.composer { said.append(text.format("polkaLibrary.filter.composer", composer)) }
        if let tag = query.tag { said.append(text.format("polkaLibrary.filter.tag", tag)) }
        if let playlist = query.playlist { said.append(text.format("polkaLibrary.filter.playlist", playlist)) }
        if let material = query.material { said.append(text.format("polkaLibrary.filter.material", material.title(text))) }
        return said
    }
}

/// A section with no pieces yet: one line of what to do (brief 6.4: «пустые списки … со словами о том, что сделать»).
struct PolkaLibraryNoneYet: View {
    let line: String

    var body: some View {
        Text(line)
            .polkaText(PolkaType.body)
            .foregroundStyle(PolkaColor.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, PolkaSpace.xl)
    }
}
