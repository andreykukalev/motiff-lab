import SwiftUI

/// The list under a piece's title (behavior.md, part 11; canvas SP-01, SP-02, SP-06): «Стопка» with its number, «•••» and «Очистить»
/// (PolkaStackTools), the stack's rows on a white card, the search in the whole library and «Недавние», every other piece on no ground.
/// The sign at a row's start puts its piece on the stack or takes it off, and the piece flies there (`PolkaStackFlight`); a touch of a row
/// opens its piece and closes the list. Where all does not fit the card and «Недавние» scroll, each in its room, and what is between
/// them stays. While something is typed there is only the field and what it finds.
struct PolkaStackList: View {
    @ObservedObject var stack: LibraryStack
    /// Observed for where each piece was left.
    @ObservedObject var facts: PolkaLibraryFacts
    let another: PolkaAnotherPiece
    let close: () -> Void
    @StateObject private var flight = PolkaStackFlight()
    @State private var search = ""
    @State private var found: [LibraryEntry] = []
    /// What was not written.
    @State private var problem: String?
    @State private var measured = PolkaStackRoom()
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.polkaPopoverWidth) private var width
    @Environment(\.polkaPopoverHeight) private var height

    private var text: UIText { another.text }
    private var searches: Bool { !LibraryShelf.words(search).isEmpty }

    var body: some View {
        let others = searches ? found : Self.others(another.library.entries, stack: stack.rows, open: another.open?.url)
        VStack(alignment: .leading, spacing: 0) {
            if !searches {
                VStack(alignment: .leading, spacing: 0) {
                    heading
                    if let problem { PolkaProblemLine(line: problem).padding(.bottom, PolkaSpace.sm) }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured.heading = $0 }
                card
            }
            VStack(alignment: .leading, spacing: 0) {
                field
                if searches, let problem { PolkaProblemLine(line: problem).padding(.top, PolkaSpace.sm) }
                if !others.isEmpty || searches { name(of: searches ? "polkaStack.found" : "polkaLibrary.recent") }
            }
            .padding(.top, searches ? 0 : PolkaSpace.lg)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured.search = $0 }
            if searches && found.isEmpty {
                said("polkaStack.search.none")
            } else {
                list(others)
            }
        }
        .padding(PolkaSpace.xs)
        .polkaStackFlight(flight) { row($0, AnyView(EmptyView())) }
        .frame(width: min(PolkaSize.stackPopover - 2 * PolkaSpace.sm, width ?? .infinity))
        .animation(still ? nil : PolkaStackFlight.move, value: stack.rows.map(\.url))
        .modifier(PolkaStackAsked())
        .onAppear {
            another.forget()
            stack.settle()
        }
        .onDisappear(perform: stack.settle)
    }

    /// Every piece that is not on the stack: the open one first, then the one opened last.
    static func others(_ entries: [LibraryEntry], stack: [LibraryEntry], open: URL?) -> [LibraryEntry] {
        let there = Set(stack.map(\.url))
        let rest = entries.filter { !there.contains($0.url) }.sorted { $0.modified > $1.modified }
        return rest.filter { $0.url == open } + rest.filter { $0.url != open }
    }

    // MARK: - The stack

    private var heading: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) { title; Spacer(minLength: 0); tools }
            VStack(alignment: .leading, spacing: 0) { title; tools }
        }
        .padding(.leading, PolkaSpace.sm)
        .padding(.top, PolkaSpace.xs)
        .padding(.bottom, PolkaSpace.md)
    }

    private var title: some View {
        HStack(spacing: PolkaSpace.sm) {
            Text(text["polkaStack.title"]).polkaText(PolkaType.titlePage.sized(PolkaStackMeasure.title)).foregroundStyle(PolkaColor.ink)
            if !stack.rows.isEmpty { PolkaNumberPlate(number: stack.rows.count) }
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var tools: some View {
        PolkaStackTools(stack: stack, library: another.library, text: text) { words, closing in
            problem = words
            // The list may be closing with the menu: then the piece's screen says it.
            if closing, let words { another.say(words) }
        }
    }

    @ViewBuilder private var card: some View {
        if stack.rows.isEmpty {
            said("polkaStack.empty")
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured.rows = $0 }
                .polkaRaised()
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    PolkaStackRows(stack: stack, text: text, done: ended) { entry, grip in
                        row(entry, grip)
                            .overlay(alignment: .top) { if entry != stack.rows.first { PolkaRule() } }
                            .polkaStackLanding(flight, entry, onStack: true)
                            .id(entry.url)
                            .transition(.identity)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in grow { measured.rows = height } }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: measured.card(in: height))
                .onChange(of: stack.rows.count) { before, now in if now == before + 1, flight.way?.toStack == true { proxy.scrollTo(stack.rows.last?.url) } }
            }
            .polkaRaised()
        }
    }

    // MARK: - Every other piece

    private var field: some View {
        PolkaSearchField(search: $search, text: text, prompt: "polkaStack.search", height: PolkaLibraryMeasure.searchHeight) {
            if let first = found.first { pick(first) }
        }
        .onChange(of: search) { _, typed in
            found = LibrarySearch.find(typed, in: another.library.entries, onStack: stack.holds, locale: Locale(identifier: another.library.language))
        }
    }

    private func name(of list: String) -> some View {
        Text(text[list]).polkaText(PolkaType.labelSm).foregroundStyle(PolkaColor.textMuted)
            .padding(.top, PolkaSpace.lg)
            .padding(.bottom, PolkaSpace.xs)
            .padding(.leading, PolkaSpace.sm)
            .accessibilityAddTraits(.isHeader)
    }

    private func list(_ pieces: [LibraryEntry]) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(pieces) { entry in
                    row(entry, AnyView(EmptyView()))
                        .polkaStackLanding(flight, entry, onStack: false)
                        .transition(.identity)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in grow { measured.others = height } }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(PolkaStackFlight.space)) } action: { flight.others = $0 }
        }
        // What is found is read from its first row.
        .id(search)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.immediately)
        .frame(height: measured.list(in: height, alone: searches))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(PolkaStackFlight.space)) } action: { flight.window = $0 }
    }

    private func row(_ entry: LibraryEntry, _ grip: AnyView) -> some View {
        PolkaStackRow(entry: entry, held: stack.holds(entry), open: entry.url == another.open?.url,
                      place: PolkaLibraryFactsWords.place(facts.cards[entry.url], entry: entry, text: text), text: text,
                      toggle: { toggle(entry) }, press: { pick(entry) }) { grip }
            .task(id: entry.url) { if entry.sources.contains(.notes) { await facts.want(entry.url) } }
    }

    /// The card and the list under it grow and shrink with the piece that flies; nothing else of theirs is slowed.
    private func grow(_ change: () -> Void) {
        withAnimation(flight.way == nil ? nil : PolkaStackFlight.move, change)
    }

    private func said(_ words: String) -> some View {
        Text(text[words]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(PolkaSpace.lg)
            .frame(maxWidth: .infinity, minHeight: PolkaStackMeasure.row, alignment: .leading)
    }

    // MARK: - What a touch does

    private func pick(_ entry: LibraryEntry) {
        close()
        another.open(entry)
    }

    private func toggle(_ entry: LibraryEntry) {
        let held = stack.holds(entry)
        // What is found stays in its row, and its sign says all.
        if !searches, !still { flight.begin(entry, toStack: !held) }
        let edit = held ? stack.remove([entry]) : stack.put([entry])
        ended(edit)
        PolkaStackSign.say(edit, held: held, text)
        guard case .done = edit else { return flight.end() }
        let others = Self.others(another.library.entries, stack: stack.rows, open: another.open?.url)
        if held, let at = others.firstIndex(of: entry) { flight.leaves(to: CGFloat(at) / CGFloat(others.count)) }
    }

    private func ended(_ edit: StackEdit) {
        problem = edit == .failed ? text["polkaStack.failed"] : nil
    }
}

/// How the list shares the room it has: the stack's card as high as its rows, as the canvas has it at most, and no higher than leaves a row
/// of the other pieces in view; they take the rest.
struct PolkaStackRoom: Equatable {
    /// «Стопка» and its buttons; the search with the name of the list under it.
    var heading: CGFloat = 0
    var search: CGFloat = 0
    /// The stack's rows, or the line in their place, and the other pieces', whole.
    var rows: CGFloat = 0
    var others: CGFloat = 0

    private static let around = 2 * PolkaSpace.xs

    func card(in height: CGFloat?) -> CGFloat {
        let left = (height ?? .infinity) - Self.around - heading - search - min(others, PolkaStackMeasure.row)
        return min(rows, PolkaStackMeasure.card, max(left, PolkaStackMeasure.row))
    }

    /// `alone`: under the search there is no stack.
    func list(in height: CGFloat?, alone: Bool) -> CGFloat {
        let over = alone ? search : heading + card(in: height) + search
        return min(others, max((height ?? .infinity) - Self.around - over, PolkaStackMeasure.row))
    }
}
