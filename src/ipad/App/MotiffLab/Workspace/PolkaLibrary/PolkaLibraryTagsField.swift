import SwiftUI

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
            PolkaLabelledField(label: text["polkaLibrary.tags"], focused: focused, opensEmpty: opensEmpty, lead: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: PolkaSpace.xs) {
                        ForEach(tags, id: \.self) { tag in chip(tag) }
                        TextField(text["polkaLibrary.details.newTag"], text: $typed)
                            .focused($focused)
                            .submitLabel(.done)
                            .onSubmit(add)
                            .frame(minWidth: PolkaLibraryMeasure.materialsColumn)
                            .accessibilityLabel(text["polkaLibrary.details.newTag"])
                    }
                    .padding(.horizontal, PolkaSpace.sm)
                }
                // The name over a field is hidden from VoiceOver: here the group of chips and the one typed says it.
                .accessibilityElement(children: .contain)
                .accessibilityLabel(text["polkaLibrary.tags"])
            }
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
