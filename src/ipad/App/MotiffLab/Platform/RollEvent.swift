import Foundation

// What the roll's page says back (`Web/roll.js` posts it), the other half of the port `RollPage.swift` is: each kind of
// message decoded in one place, with the values it carries. The kinds and their fields are the contract
// (`tests/contracts/roll-page.json`, RollPageContractTests).

/// What the roll page posts (`post({ <kind>: … })` in roll.js), each kind decoded in one place. A message carries one
/// kind; the page's first message, the string "ready", is no event.
enum RollEvent {
    /// Where a broken contract of the page goes (a message that is not what the page sends): a log line, and an assertion
    /// in Debug builds (FacadeAnswer.loud); a test that breaks one on purpose puts its own here and back.
    static var broken: (String) -> Void = FacadeAnswer.loud

    /// The keys of the page's messages; the contract's list.
    enum Kind: String, CaseIterable {
        case zoom, space, seek, blank, drag, key, pick, change
    }

    case zoom(RollZoom)
    case space
    /// The sound put at a tick by a tap.
    case seek(Double)
    /// The empty paper round the lanes tapped.
    case blank
    /// The lanes taken, led or let go: `{ phase, handle, tick }`, read by Playback's PlayheadGesture as the score's is.
    case drag([String: Any])
    /// A key of the keyboard pressed or let go.
    case key(pitch: Int, down: Bool)
    /// What the finger asks of the notes changed by hand.
    case edit(RollEdit.Asked)

    /// The events of one message; what does not decode, and a message with no kind of the contract's, is reported.
    static func events(in message: [String: Any]) -> [RollEvent] {
        let kinds = Kind.allCases.filter { message[$0.rawValue] != nil }
        if kinds.isEmpty { broken("the roll page posted a message of no kind the app knows: \(message.keys.sorted())") }
        return kinds.compactMap { kind in
            let read = event(kind, message[kind.rawValue] as? [String: Any] ?? [:])
            if read == nil { broken("the roll page's \(kind.rawValue) lacks its fields") }
            return read
        }
    }

    private static func event(_ kind: Kind, _ fields: [String: Any]) -> RollEvent? {
        switch kind {
        case .zoom: RollZoom(fields).map { .zoom($0) }
        case .space: .space
        case .seek: (fields["tick"] as? NSNumber).map { .seek($0.doubleValue) }
        case .blank: .blank
        case .drag: fields.isEmpty ? nil : .drag(fields)
        case .key: (fields["pitch"] as? NSNumber).flatMap { pitch in (fields["down"] as? Bool).map { .key(pitch: pitch.intValue, down: $0) } }
        case .pick: fields.isEmpty ? nil : .edit(.pick(fields["id"] as? String))
        case .change: change(fields).map { .edit(.change($0)) }
        }
    }

    private static func change(_ fields: [String: Any]) -> RollAnswer.Placed? {
        func number(_ name: String) -> Int? { (fields[name] as? NSNumber)?.intValue }
        guard let id = fields["id"] as? String, let pitch = number("pitch"), let onset = number("onset"), let length = number("length") else { return nil }
        return RollAnswer.Placed(id: id, pitch: pitch, onset: onset, length: length)
    }
}

/// How much the lanes show, as the page reports it (`fall-zoom.ts`, ZoomReport): the bars and the octaves in view, whether
/// «Авто» chose them, and which steps are left.
struct RollZoom: Equatable, Sendable {
    /// Whole bars; the octaves are whole too but for all the piano's keys, seven and three white keys more.
    let bars: Int
    let octaves: Double
    let auto: Bool
    private let steps: Set<RollZoomStep>

    /// From the page's message: `{ bars, octaves, auto, timeIn, timeOut, keysIn, keysOut, lower, higher }`.
    init?(_ message: [String: Any]) {
        guard let bars = (message["bars"] as? NSNumber)?.intValue, let octaves = (message["octaves"] as? NSNumber)?.doubleValue,
              let auto = message["auto"] as? Bool else { return nil }
        self.bars = bars
        self.octaves = octaves
        self.auto = auto
        steps = Set(RollZoomStep.allCases.filter { $0 == .auto || message[$0.rawValue] as? Bool ?? true })
    }

    /// Whether a step would change anything; «Авто» always may.
    func can(_ step: RollZoomStep) -> Bool {
        steps.contains(step)
    }
}
