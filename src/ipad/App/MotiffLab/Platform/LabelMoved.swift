import Foundation

/// Where the musician led a labelled place's sign to stand over the place's own bars (#1434): over the note at `tick`, `above`
/// hundredths of a staff space over its line's top. The page works it out and draws by it; the app only carries it.
struct LabelSign: Decodable, Equatable, Sendable {
    let tick: Int
    let above: Int

    var fields: [String: Any] { ["tick": tick, "above": above] }
}

extension LabelSign {
    /// Nil for anything else.
    init?(_ value: Any?) {
        guard let fields = value as? [String: Any], let tick = (fields["tick"] as? NSNumber)?.intValue,
              let above = (fields["above"] as? NSNumber)?.intValue else { return nil }
        self.init(tick: tick, above: above)
    }
}

/// A labelled place moved on the sheet (page-label-carry.ts): to other bars, as long as it was, or its sign alone over its own.
struct LabelMoved: Equatable, Sendable {
    enum Way: Equatable, Sendable {
        case to(Range<Int>)
        case sign(LabelSign)
    }

    let place: Range<Int>
    let way: Way

    init(place: Range<Int>, way: Way) {
        self.place = place
        self.way = way
    }

    /// The page's `labelMoved`; nil for anything else.
    init?(_ value: Any?) {
        guard let fields = value as? [String: Any], let place = Self.span(fields) else { return nil }
        if let to = Self.span(fields["to"]) {
            self.init(place: place, way: .to(to))
        } else if let sign = LabelSign(fields["sign"]) {
            self.init(place: place, way: .sign(sign))
        } else {
            return nil
        }
    }

    /// What `labels.edit` is asked.
    var fields: [String: Any] {
        let from: [String: Any] = ["onset": place.lowerBound, "end": place.upperBound]
        switch way {
        case .to(let to): return ["move": ["place": from, "to": ["onset": to.lowerBound, "end": to.upperBound]] as [String: Any]]
        case .sign(let sign): return ["move": ["place": from, "sign": sign.fields] as [String: Any]]
        }
    }

    private static func span(_ value: Any?) -> Range<Int>? {
        guard let fields = value as? [String: Any], let onset = (fields["onset"] as? NSNumber)?.intValue,
              let end = (fields["end"] as? NSNumber)?.intValue, end > onset else { return nil }
        return onset..<end
    }
}
