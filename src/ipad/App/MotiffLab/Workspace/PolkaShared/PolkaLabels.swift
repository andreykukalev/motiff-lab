import Foundation

/// The words of the labels of приёмы that the screens share (kit «Полка», «Метки приёмов»; brief 4.11.10): the rules
/// alone, pure (PolkaLabelRulesTests). A label's name is the musician's, shown as written; the app proposes none.
enum PolkaLabelWords {
    /// The most characters a label's name takes as it is typed: a word or a few, read whole on its chip in the
    /// label's popover (canvas T-01) and above the notes. The sources give no number; this is the build's.
    static let nameLimit = 40

    /// What is typed as a label's name, cut at `nameLimit` characters.
    static func limited(_ typed: String) -> String {
        String(typed.prefix(nameLimit))
    }

    /// The sign's words above a place: its labels in the order they were put, the first two by a dot, the rest
    /// counted, «перелёт левой · сексты +1».
    static func sign(_ names: [String]) -> String {
        let shown = names.prefix(2).joined(separator: " · ")
        return names.count > 2 ? "\(shown) +\(names.count - 2)" : shown
    }

    /// «Все места «сексты»», of a sign's menu and of its element for VoiceOver.
    static func allPlaces(_ name: String, _ text: UIText) -> String {
        text.format("polkaPiece.label.all", name)
    }

    /// «Снять метку с этого места», by the label's name where the place has several (`names`).
    static func remove(_ name: String, among names: [String], _ text: UIText) -> String {
        names.count == 1 ? text["polkaPiece.label.remove"] : text.format("polkaPiece.label.remove.named", name)
    }

    /// «отмечено 14 дек.»'s date: the day and the short month of when a label was put
    /// (`at`, as music-core writes a time), in the interface's language and the device's time zone unless one is
    /// given; nil for a date that does not read.
    static func day(_ at: String, language: String, zone: TimeZone = .current) -> String? {
        guard let date = VersionEntry.date(at) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language)
        formatter.timeZone = zone
        formatter.setLocalizedDateFormatFromTemplate("dMMM")
        return formatter.string(from: date)
    }
}

/// A walk along the places of one label (kit «Полка», «Метки приёмов»: «Идти по метке»; brief 4.11.11; canvas T-04):
/// the label, the order its places are walked in and the place stood at. While the screen's place is that place the
/// piece's line offers «К списку» and «Следующее место с меткой», and the piece does not keep the place as the one it
/// was left at (`holds`); a place the musician makes themself is theirs.
struct PolkaLabelWalk: Equatable, Sendable {
    let label: String
    let order: LabelOrder
    var place: LabelPlaceRef

    /// Whether the screen's place is the walk's place.
    func holds(_ selected: Range<Double>?) -> Bool {
        selected == place.ticks
    }
}

/// Two places of one label side by side (canvas T-05): the label, its order in the list they were ticked in, the two
/// places in that order, and which of them is the screen's place and sounds.
struct PolkaLabelPair: Equatable, Sendable {
    let label: String
    let order: LabelOrder
    let places: [LabelPlaceRef]
    var chosen: Int
    /// The chosen one plays as soon as it can: its Play opened it.
    var plays = false

    var walk: PolkaLabelWalk { PolkaLabelWalk(label: label, order: order, place: places[chosen]) }
}

/// How a piece is opened from a label (the library's root hands it to the piece's screen as it is made): at one of the
/// label's places, walked along, or with two of them side by side.
enum PolkaLabelArrival: Equatable, Sendable {
    case walk(PolkaLabelWalk)
    case pair(PolkaLabelPair)

    var walk: PolkaLabelWalk {
        switch self {
        case .walk(let walk): return walk
        case .pair(let pair): return pair.walk
        }
    }
}

/// A piece opened from a label: its file and how it is opened.
struct PolkaLabelArriving: Equatable {
    let file: URL
    let arrival: PolkaLabelArrival
}

/// What a piece's screen has of the labels across the library (the root gives it): the catalogue, how this piece was
/// opened from a label, and the ways out of the piece that a label gives.
struct PolkaLabelLinks {
    let catalogue: LabelCatalogue
    /// How the piece was opened from a label; nil when it was opened any other way.
    var arrival: PolkaLabelArrival?
    /// «Все места «…»», «К списку»: the library's list of the label's places, the piece left.
    let list: (String) -> Void
    /// A place of another piece: that piece opened at it.
    let open: (PolkaLabelArrival) -> Void
}
