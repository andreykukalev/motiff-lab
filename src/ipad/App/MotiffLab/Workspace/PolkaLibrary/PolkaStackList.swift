import SwiftUI

/// The list under a piece's title (instruction of 30 December, part 11; canvas SP-01, SP-02): «Добавить в стопку» while the open piece
/// is not there, the search in the whole library, the stack with its foot (PolkaStackFoot), and «Недавние». A touch of a row opens its
/// piece and closes the list. Where all does not fit, the rows scroll and what is over them stays. It opens on what it had when it was
/// asked for (`PolkaStackShown`): no row goes from under the finger while it is open.
struct PolkaStackList: View {
    @ObservedObject var stack: LibraryStack
    /// Observed for where each piece was left.
    @ObservedObject var facts: PolkaLibraryFacts
    let another: PolkaAnotherPiece
    let close: () -> Void
    /// The open piece, when it was not on the stack as the list opened: what stands first is about it until the list closes.
    @State private var offered: LibraryEntry?
    @State private var shown: PolkaStackShown
    @State private var kept = PolkaStackFoot.Kept()
    @State private var search = ""
    @State private var found: [LibraryEntry] = []
    /// What was not written.
    @State private var problem: String?
    @State private var headHeight: CGFloat = 0
    @State private var rowsHeight: CGFloat = 0
    @Environment(\.polkaSightInTurn) private var sight
    @Environment(\.polkaPopoverWidth) private var width
    @Environment(\.polkaPopoverHeight) private var height

    private var text: UIText { another.text }

    init(stack: LibraryStack, facts: PolkaLibraryFacts, another: PolkaAnotherPiece, close: @escaping () -> Void) {
        self.stack = stack
        self.facts = facts
        self.another = another
        self.close = close
        let open = another.open
        _shown = State(initialValue: PolkaStackShown(stack: stack.rows, recent: another.library.recentItems.map(\.entry), open: open?.url))
        _offered = State(initialValue: open.flatMap { stack.holds($0) ? nil : $0 })
    }

    var body: some View {
        VStack(spacing: PolkaSpace.sm) {
            head.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headHeight = $0 }
            ScrollView {
                rows.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(rowsHeight, room))
        }
        .frame(width: min(PolkaSize.stackPopover - 2 * PolkaSpace.sm, width ?? .infinity))
        .onAppear(perform: another.forget)
        .onChange(of: stack.rows) { _, rows in shown.follow(rows) }
    }

    /// What is left for the rows under what stays.
    private var room: CGFloat {
        max((height ?? .infinity) - headHeight - PolkaSpace.sm, PolkaStackMeasure.row)
    }

    // MARK: - What stays

    private var head: some View {
        VStack(spacing: PolkaSpace.sm) {
            if let offered { PolkaStackOffer(added: stack.holds(offered), text: text, add: { offer(offered) }, undo: { takeBack(offered) }) }
            PolkaSearchField(search: $search, text: text, prompt: "polkaStack.search", height: PolkaLibraryMeasure.searchHeight) {
                if let first = found.first { pick(first) }
            }
            .onChange(of: search) { _, typed in
                found = LibrarySearch.find(typed, in: another.library.entries, onStack: stack.holds, locale: Locale(identifier: another.library.language))
            }
            if let problem { PolkaProblemLine(line: problem).frame(maxWidth: .infinity, alignment: .leading) }
        }
    }

    // MARK: - The rows

    @ViewBuilder private var rows: some View {
        if LibraryShelf.words(search).isEmpty {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                if shown.rows.isEmpty {
                    told(text["polkaStack.empty"])
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: PolkaSpace.sm) { heading("polkaStack.title", count: stack.rows.count); Spacer(minLength: 0); atSight }
                        VStack(alignment: .leading, spacing: PolkaSpace.xs) { heading("polkaStack.title", count: stack.rows.count); atSight }
                    }
                    PolkaStackRows(stack: stack, shown: $shown, text: text, done: ended) { entry, grip in row(entry, grip) }
                    PolkaStackFoot(stack: stack, library: another.library, text: text, kept: $kept) { words, closing in
                        // The list closing with a name that was not taken, the piece's screen says so.
                        if closing, let words { another.say(words) } else { problem = words }
                    }
                }
                if !shown.recent.isEmpty {
                    heading("polkaLibrary.recent")
                    VStack(spacing: 0) { ForEach(shown.recent) { row($0) } }
                }
            }
        } else if found.isEmpty {
            told(text.format("polkaStack.search.none", search))
        } else {
            LazyVStack(spacing: 0) { ForEach(found) { row($0) } }
        }
    }

    private func row(_ entry: LibraryEntry, _ grip: AnyView? = nil) -> some View {
        PolkaStackRow(entry: entry, held: stack.holds(entry), open: entry.url == another.open?.url,
                      place: PolkaLibraryFactsWords.place(facts.cards[entry.url], entry: entry, text: text), text: text,
                      toggle: { toggle(entry) }, press: { pick(entry) }) { grip }
            .task(id: entry.url) { if entry.sources.contains(.notes) { await facts.want(entry.url) } }
    }

    private func heading(_ words: String, count: Int = 0) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            Text(text[words]).polkaText(PolkaType.titlePage.sized(PolkaStackMeasure.title)).foregroundStyle(PolkaColor.ink)
            if count > 0 { Text(String(count)).polkaText(PolkaType.tempoShare).foregroundStyle(PolkaColor.textMuted) }
        }
        .frame(minHeight: PolkaSize.controlCompact)
        .padding(.horizontal, PolkaSpace.xs)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// «Играть с листа»: the stack read at sight in a row, from the open piece or the first; none with nothing on it to read.
    @ViewBuilder private var atSight: some View {
        if let sight, sight.start != nil {
            Button {
                close()
                // Said why, as by a touch of its row.
                sight.begin { [another] in another.open($0) }
            } label: {
                HStack(spacing: PolkaSpace.sm) {
                    PolkaMoreItem.Sign.canvas(.sightReading).drawn(PolkaMeasure.iconMedium)
                    Text(text["polkaStack.sightReading"])
                }
            }
            .buttonStyle(.polka(.main, place: .panel))
            .accessibilityIdentifier("ml-stack-sight")
        }
    }

    private func told(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(PolkaSpace.md)
    }

    // MARK: - What a touch does

    private func pick(_ entry: LibraryEntry) {
        close()
        another.open(entry)
    }

    private func toggle(_ entry: LibraryEntry) {
        if stack.holds(entry) { ended(stack.remove([entry])) } else { put(entry) }
    }

    @discardableResult
    private func put(_ entry: LibraryEntry) -> StackEdit {
        let edit = stack.put([entry], inOrderOf: shown.order)
        ended(edit)
        return edit
    }

    /// «Добавить в стопку» about the open piece: the button is no longer there, so VoiceOver is told.
    private func offer(_ entry: LibraryEntry) {
        guard case .done = put(entry) else { return }
        UIAccessibility.post(notification: .announcement, argument: text["polkaStack.added"])
    }

    /// «Отменить» beside «Добавлена в стопку»: its row goes too.
    private func takeBack(_ entry: LibraryEntry) {
        let edit = stack.remove([entry])
        if case .done = edit { shown.drop(entry) }
        ended(edit)
    }

    private func ended(_ edit: StackEdit) {
        problem = edit == .failed ? text["polkaStack.failed"] : nil
    }
}

/// «Добавить в стопку» about the open piece and, once touched, in the same place and as high «Добавлена в стопку» with «Отменить».
private struct PolkaStackOffer: View {
    let added: Bool
    let text: UIText
    let add: () -> Void
    let undo: () -> Void

    var body: some View {
        if added {
            HStack(spacing: PolkaSpace.sm) {
                words("polkaStack.added", .stopkaLezhit, PolkaColor.edge).accessibilityElement(children: .combine)
                Button(text["polkaStack.undo"], action: undo).buttonStyle(.polka(.normal, place: .panel))
            }
            .modifier(Plate())
        } else {
            Button(action: add) {
                words("polkaStack.add", .stopkaDobavit, PolkaColor.textMuted).modifier(Plate())
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityIdentifier("ml-stack-add")
        }
    }

    private func words(_ key: String, _ sign: PolkaIconName, _ colour: Color) -> some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(sign, size: PolkaStackMeasure.icon).foregroundStyle(colour)
            Text(text[key]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
        }
    }

    private struct Plate: ViewModifier {
        func body(content: Content) -> some View {
            content
                .padding(.horizontal, PolkaSpace.sm)
                .frame(maxWidth: .infinity, minHeight: PolkaStackMeasure.add)
                .background(PolkaColor.surface2, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
        }
    }
}
