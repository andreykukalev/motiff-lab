import Combine
import Foundation

/// The pencil's panel over one sheet, the notes or a PDF's pages, and its layers (behavior.md, 4.11.9, «Слои»; canvas PS-05, BP-03): a short
/// touch of the paper takes all the panels away at once, this one with them, and leaves the sheet and the pencil's sign; the sign opens this
/// one alone, and the next touch of the paper closes it alone. A line written opens and closes nothing. It owns whether the panel is `open`
/// and turns the pencil off after the kit's time unused; which tool has the sheet is the session's (`isOn`, `turn`). With «Стилус сразу
/// пишет» (`StylusAtOnce`) the pencil is on only while its panel is open: closed, the panel leaves the stylus writing and the finger pointing.
@MainActor
final class PencilPanel: ObservableObject {
    /// Meant while the pencil is on alone (`shows`).
    @Published private(set) var open = false
    /// How high it stands over its place, as its view lays it out (PolkaPencilHand): what is told stands over it.
    @Published var height: CGFloat = 0
    /// A tool of the pencil has the sheet.
    private var isOn: @MainActor () -> Bool = { false }
    /// Turns the pencil on with the tool last in hand, or off.
    private(set) var turn: @MainActor (Bool) -> Void = { _ in }
    /// What takes the tool that is on now again.
    private var again: @MainActor () -> @MainActor () -> Void = { {} }
    private weak var panels: PolkaPanelsAway?
    private var idles: Task<Void, Never>?
    private var following: Set<AnyCancellable> = []
    private let atOnce: StylusAtOnce
    private let idleOff: TimeInterval

    init(atOnce: StylusAtOnce = .shared, idleOff: TimeInterval = PolkaBehavior.penIdleOff) {
        self.atOnce = atOnce
        self.idleOff = idleOff
    }

    /// Follows the panels round its sheet, however they are put away, and the switch. Once, from the session.
    func follow(
        _ panels: PolkaPanelsAway, isOn: @escaping @MainActor () -> Bool, turn: @escaping @MainActor (Bool) -> Void,
        again: @escaping @MainActor () -> @MainActor () -> Void
    ) {
        (self.panels, self.isOn, self.turn, self.again) = (panels, isOn, turn, again)
        panels.$away.dropFirst().filter { $0 }.sink { [weak self] _ in self?.close() }.store(in: &following)
        // Read on the next turn of the main queue, once the change it tells of is made.
        atOnce.$on.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.switched() }.store(in: &following)
    }

    var shows: Bool { open && isOn() }

    /// Something stands round the sheet that a touch of the paper takes away.
    var stands: Bool { panels?.away == false || shows }

    /// The pencil was taken with a tool, or put away; `was`: it was on before. Turned on it comes with its panel.
    func taken(_ on: Bool, was: Bool) {
        if on, !was { open = true }
        if !on, open { open = false }
        used()
    }

    /// The pencil's sign pressed.
    func signPressed() {
        guard isOn() else { return turn(true) }
        if open { return close() }
        open = true
        used()
    }

    private func close() {
        guard shows else { return }
        open = false
        if atOnce.on { turn(false) }
    }

    /// The paper touched: by a finger, or by the palm beside the stylus, whose `hand` then puts it back; nil for the stylus itself.
    func paperTouched(beside hand: StylusHand? = nil) {
        guard hand?.rests != true, let panels else { return }
        let (away, open, tool) = (panels.away, shows, again())
        if isOn(), away { close() } else { panels.paperTouched() }
        guard panels.away != away || shows != open else { return }
        hand?.did { [weak self] in
            if panels.away != away { away ? panels.hide() : panels.bringBack() }
            if open { self?.comesBack(with: tool) }
        }
    }

    private func comesBack(with tool: @MainActor () -> Void) {
        if !isOn() { tool() }
        open = true
    }

    /// The sheet may have closed for writing, and its tool gone with it: the panel goes too.
    func sheetChanged() {
        if open, !isOn() { open = false }
    }

    /// A finger's tap on the music, which while the pencil is on is a touch of the paper as long as there is something to take away. Whether it was.
    func takesTap(beside hand: StylusHand) -> Bool {
        guard isOn(), stands else { return false }
        paperTouched(beside: hand)
        return true
    }

    // MARK: - Unused

    /// A stroke goes on: the pencil is not unused.
    func writes() { idles?.cancel() }

    /// A stroke ended, or a tool was touched: the time begins anew. None while the stylus writes at once.
    func used() {
        idles?.cancel()
        guard isOn(), !atOnce.on else { return }
        idles = Task { [weak self, idleOff] in
            try? await Task.sleep(for: .seconds(idleOff))
            if !Task.isCancelled { self?.turn(false) }
        }
    }

    private func switched() {
        if atOnce.on, isOn(), !open { return turn(false) }
        used()
    }
}
