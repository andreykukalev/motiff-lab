import Foundation

/// One bar's staff on a page Verovio drew: where it stands and where its noteheads and accidentals are, in tenths of the
/// page's units. Grace notes, drawn smaller, are left out: they may stand close.
struct EngravedStaff: Sendable {
    struct Sign: Sendable {
        let left: Double
        let y: Double
        /// How wide a notehead is; nil for an accidental.
        let head: Double?
    }

    /// Which bar of the page it is of, from 0.
    let bar: Int
    private(set) var left = 0.0
    private(set) var right = 0.0
    private(set) var signs: [Sign] = []

    /// A whole note's head and the others', at the size of a staff's notes.
    private static let wholeHead = 300.0
    private static let head = 212.0
    /// The least part of Verovio's own size that is not a grace note's.
    private static let leastScale = 0.6

    /// The staves of `page` in Verovio's order, the bars one by one and a bar's from its top. The page is read by its bytes,
    /// once: a long piece laid out on one line is megabytes of them.
    static func all(in page: String) -> [EngravedStaff] {
        var page = page
        return page.withUTF8 { bytes in
            var reader = EngravedReader(bytes: bytes)
            var staves: [EngravedStaff] = []
            var bar = -1
            var lined = true
            while let tag = reader.next() {
                switch tag {
                case .measure:
                    bar += 1
                case .staff:
                    staves.append(EngravedStaff(bar: bar))
                    lined = false
                case .line where !lined:
                    // The first of its five lines.
                    guard let from = reader.number(), reader.number() != nil, let to = reader.number() else { continue }
                    staves[staves.count - 1].left = from
                    staves[staves.count - 1].right = to
                    lined = true
                case .line:
                    break
                case .glyph(let code):
                    guard !staves.isEmpty, let head = head(code), let left = reader.number(), let y = reader.number(),
                          let scale = reader.number(), scale >= leastScale else { continue }
                    staves[staves.count - 1].signs.append(Sign(left: left, y: y, head: head > 0 ? head : nil))
                }
            }
            return staves
        }
    }

    /// How wide the head with this code in Leland is, 0 for an accidental, nil for any other sign.
    private static func head(_ code: UInt32) -> Double? {
        switch code {
        case 0xE0A2: wholeHead
        case 0xE0A3, 0xE0A4: head
        case 0xE260...0xE264: 0
        default: nil
        }
    }
}

/// The tags of a page's SVG that say where its bars' staves and signs are, one after another.
private struct EngravedReader {
    enum Tag {
        case measure, staff
        /// A straight line or a curve.
        case line
        /// A sign of the music font, by its code.
        case glyph(UInt32)
    }

    let bytes: UnsafeBufferPointer<UInt8>
    private var at = 0
    private static let group = Array("<g ".utf8)
    private static let path = Array("<path d=\"M".utf8)
    private static let use = Array("<use xlink:href=\"#".utf8)
    private static let measure = Array("class=\"measure\"".utf8)
    private static let staff = Array("class=\"staff\"".utf8)
    private static let translate = Array("translate(".utf8)

    init(bytes: UnsafeBufferPointer<UInt8>) {
        self.bytes = bytes
    }

    /// The next tag of those, the numbers after it (`number`) being its own; nil at the page's end.
    mutating func next() -> Tag? {
        while let tag = find(UInt8(ascii: "<")) {
            at = tag + 1
            if has(Self.use, at: tag) {
                at = tag + Self.use.count
                let code = hex(4)
                skip(past: Self.translate)
                return .glyph(code)
            }
            if has(Self.path, at: tag) {
                at = tag + Self.path.count
                return .line
            }
            if has(Self.group, at: tag) {
                let end = find(UInt8(ascii: ">")) ?? bytes.count
                if holds(Self.measure, before: end) { return .measure }
                if holds(Self.staff, before: end) { return .staff }
            }
        }
        return nil
    }

    /// The next number of the tag; nil when it has no more.
    mutating func number() -> Double? {
        while at < bytes.count, bytes[at] != UInt8(ascii: ">"), !isDigit(bytes[at]) { at += 1 }
        guard at < bytes.count, isDigit(bytes[at]) else { return nil }
        let negative = at > 0 && bytes[at - 1] == UInt8(ascii: "-")
        var value = 0.0, place = 0.0
        while at < bytes.count {
            if isDigit(bytes[at]) {
                value = value * 10 + Double(bytes[at] - UInt8(ascii: "0"))
                place *= 10
            } else if bytes[at] == UInt8(ascii: "."), place == 0 {
                place = 1
            } else {
                break
            }
            at += 1
        }
        value /= max(place, 1)
        return negative ? -value : value
    }

    private func isDigit(_ byte: UInt8) -> Bool { byte >= UInt8(ascii: "0") && byte <= UInt8(ascii: "9") }

    private func find(_ byte: UInt8) -> Int? {
        var index = at
        while index < bytes.count, bytes[index] != byte { index += 1 }
        return index < bytes.count ? index : nil
    }

    private func has(_ word: [UInt8], at start: Int) -> Bool {
        guard start + word.count <= bytes.count else { return false }
        return word.indices.allSatisfy { bytes[start + $0] == word[$0] }
    }

    private func holds(_ word: [UInt8], before end: Int) -> Bool {
        (at..<max(at, end - word.count + 1)).contains { has(word, at: $0) }
    }

    private mutating func skip(past word: [UInt8]) {
        while at < bytes.count, bytes[at] != UInt8(ascii: ">") {
            if has(word, at: at) {
                at += word.count
                return
            }
            at += 1
        }
    }

    private mutating func hex(_ digits: Int) -> UInt32 {
        var value: UInt32 = 0
        for _ in 0..<digits where at < bytes.count {
            value = value * 16 + UInt32(Character(UnicodeScalar(bytes[at])).hexDigitValue ?? 0)
            at += 1
        }
        return value
    }
}
