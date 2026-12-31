import Foundation

/// The musician marks their own sections over the whole piece (canvas VP-05…VP-09; brief 4.7.13): the one owner of whether they do (`on`), of the
/// section chosen, of the edge in hand and of the name being written. The sections themselves are PolkaOwnReading's: each change here is
/// one step of its Undo.
@MainActor
final class PolkaSectionMarking: ObservableObject {
    /// An edge of a section the musician holds or touched last: where it stands in the piece and where it is led to now.
    struct Edge: Equatable {
        let from: Double
        var to: Double
        /// A finger leads it: the magnifier shows where it will stand.
        var led = false
    }

    @Published private(set) var on = false
    /// Where the chosen section starts.
    @Published private(set) var chosen: Double?
    @Published private(set) var edge: Edge?
    /// The name being written; nil while none is.
    @Published var name: String?
    private let own: PolkaOwnReading
    private let player: Player
    private var moving: Task<Void, Never>?

    init(own: PolkaOwnReading, player: Player) { (self.own, self.player) = (own, player) }

    /// The chosen section, also while its edge is being put elsewhere.
    var section: OwnReadingAnswer.Section? {
        own.sections.first { $0.onset == chosen } ?? own.sections.first { chosen != nil && chosen == edge?.from && $0.onset == edge?.to }
    }

    /// Where it stands now, its edge led with the finger.
    var stands: Range<Double>? { section.map { Self.shown([$0], edge: edge)[0] } }

    /// The names the piece's sections have, each once, in the piece's order.
    var names: [String] {
        own.sections.compactMap(\.name).reduce(into: []) { names, name in if !names.contains(name) { names.append(name) } }
    }

    func begin() { on = true }

    /// The marking is over, what is marked stays, the name being written too.
    func end() {
        finishNaming()
        on = false
        choose(nil)
    }

    /// The section `tick` is in, chosen: a touch of the line over it.
    func choose(at tick: Double) {
        finishNaming()
        if let there = own.sections.first(where: { $0.ticks.contains(tick) }) { choose(there.onset) }
    }

    private func choose(_ onset: Double?) { (chosen, edge, name) = (onset, nil, nil) }

    /// A touch of the bar `ticks`: the section that starts in it is chosen, else one starts there, up to the next one's start or the piece's end.
    func touched(_ ticks: Range<Double>) {
        finishNaming()
        if let there = own.sections.first(where: { ticks.contains($0.onset) }) { return choose(there.onset) }
        choose(nil)
        Task {
            guard await own.edit(["sectionFrom": ticks.lowerBound]), on else { return }
            choose(own.sections.last { $0.onset <= ticks.lowerBound }?.onset)
        }
    }

    // MARK: - The name

    /// «Назвать»: the name is written, from the one there is.
    func startNaming() {
        edge = nil
        name = section?.name ?? ""
    }

    /// «Готово», or an earlier name touched: the section has the name written, none where it is empty.
    func finishNaming(_ written: String? = nil) {
        guard let section, let given = written ?? name else { return }
        name = nil
        let clean = given.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean != section.name ?? "" else { return }
        Task { await own.edit(["section": ["onset": section.onset, "end": section.end, "was": section.onset, "name": clean]]) }
    }

    /// «Убрать раздел»: nothing takes its place.
    func remove() {
        guard let section else { return }
        choose(nil)
        Task { await own.edit(["removeSection": section.onset]) }
    }

    /// «Отменить» or «Вернуть» of the marking.
    func step(redo: Bool) {
        (edge, name) = (nil, nil)
        Task {
            await own.step(redo: redo)
            if section == nil { chosen = nil }
        }
    }

    // MARK: - An edge

    /// A finger came down on the edge at `tick`, or it was touched.
    func take(edge tick: Double) {
        finishNaming()
        edge = Edge(from: tick, to: tick)
    }

    /// The finger leads it to `tick`, as far as the sections beside it let it.
    func lead(to tick: Double) {
        guard let edge, edge.led || tick != edge.from, let room = Self.room(of: edge.from, in: own.sections), room.contains(tick),
              !(edge.led && edge.to == tick) else { return }
        self.edge = Edge(from: edge.from, to: tick, led: true)
    }

    /// The finger lifted: the edge stands where it was led.
    func leave() {
        guard let held = edge, held.led else { return }
        inTurn { await $0.put(held) }
    }

    /// The finger was taken away by the system: the edge is where it was.
    func letGo() { edge = edge.map { Edge(from: $0.from, to: $0.from) } }

    /// The edge at `tick` a note earlier (-1) or later (+1) of `notes`, the piece's in its order: the button for the drag. Touched again
    /// while a step is made, it goes on from where that one leads.
    func move(edge tick: Double, by step: Int, over notes: [Double]) {
        let held = edge?.from == tick
        inTurn { marking in
            guard let at = held ? marking.edge?.from : tick, let to = Self.next(at, by: step, over: notes, in: marking.own.sections) else { return }
            await marking.put(Edge(from: at, to: to))
        }
    }

    /// One move of an edge after another, each over what the one before left.
    private func inTurn(_ act: @escaping @MainActor (PolkaSectionMarking) async -> Void) {
        let before = moving
        moving = Task { [weak self] in
            await before?.value
            if let self { await act(self) }
        }
    }

    private func put(_ moved: Edge) async {
        guard moved.to != moved.from, Self.room(of: moved.from, in: own.sections) != nil else {
            if edge?.from == moved.from { edge = Edge(from: moved.from, to: moved.from) }
            return
        }
        // Where it was led, until music-core has put it there.
        edge = moved
        let done = await own.edit(["sectionEdge": ["from": moved.from, "to": moved.to]])
        guard edge == moved else { return }
        let at = done ? moved.to : moved.from
        if chosen == moved.from { chosen = at }
        // Led there, it is done with; the buttons go on from where it stands.
        edge = moved.led ? nil : Edge(from: at, to: at)
    }

    /// The addresses at the two sides of the edge at `tick` as it stands now; nil where there is no section.
    func sides(of tick: Double) -> (before: BarSpan?, after: BarSpan?) {
        let edge = edge?.from == tick ? edge : nil
        let shown = Self.shown(own.sections, edge: edge)
        func address(_ index: Int?) -> BarSpan? { index.flatMap { player.barBeats.address(of: shown[$0]) } }
        return (address(own.sections.firstIndex { $0.end == tick }), address(own.sections.firstIndex { $0.onset == tick }))
    }

    // MARK: - The rules of an edge

    /// Between which ticks the edge at `tick` can stand, both left out: a section keeps some of its music, and another is not run over.
    nonisolated static func room(of tick: Double, in sections: [OwnReadingAnswer.Section]) -> OpenRange? {
        let before = sections.first { $0.end == tick }, after = sections.first { $0.onset == tick }
        guard before != nil || after != nil else { return nil }
        let least = before?.onset ?? sections.last { $0.end <= tick }.map { $0.end - 1 } ?? -1
        let most = after?.end ?? sections.first { $0.onset >= tick }.map { $0.onset + 1 } ?? .infinity
        return OpenRange(after: least, before: most)
    }

    struct OpenRange: Equatable, Sendable {
        let after: Double
        let before: Double

        func contains(_ tick: Double) -> Bool { after < tick && tick < before }
    }

    /// The note `step` away from the edge at `tick`; nil where the edge cannot go there.
    nonisolated static func next(_ tick: Double, by step: Int, over notes: [Double], in sections: [OwnReadingAnswer.Section]) -> Double? {
        let to = step < 0 ? notes.last { $0 < tick } : notes.first { $0 > tick }
        return to.flatMap { to in room(of: tick, in: sections)?.contains(to) == true ? to : nil }
    }

    /// The sections as they stand with `edge` where it is led.
    nonisolated static func shown(_ sections: [OwnReadingAnswer.Section], edge: Edge?) -> [Range<Double>] {
        sections.map { section in
            guard let edge, edge.to != edge.from else { return section.ticks }
            let onset = section.onset == edge.from ? edge.to : section.onset
            return onset..<max(section.end == edge.from ? edge.to : section.end, onset)
        }
    }
}
