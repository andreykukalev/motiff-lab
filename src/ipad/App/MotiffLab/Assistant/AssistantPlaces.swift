import Foundation

/// What the next question is about (brief 4.14.10; canvas NT-14, NT-15): the places attached to it, or, with none, the whole
/// piece, never both. While one place or the whole piece is attached, a place newly chosen in the notes takes its stead; a set
/// of two and more is changed by the musician alone (E-assistant-32). The app adds and offers no place of its own. A place is
/// its span in the piece's ticks. Pure: `AssistantDesk` holds it.
struct AssistantPlaces: Equatable, Sendable {
    /// In the order they were attached; none: the whole piece.
    private(set) var attached: [Range<Double>] = []
    /// «Отметить в нотах»: the next place the musician chooses in the notes is attached beside the others.
    private(set) var marking = false
    /// The place chosen in the notes.
    private var selected: Range<Double>?

    /// A conversation begins with the place chosen in the notes, or the whole piece.
    static func beginning(with chosen: Range<Double>?) -> AssistantPlaces {
        var places = AssistantPlaces()
        places.chosen(chosen)
        return places
    }

    /// Another place stands in the notes, or none.
    mutating func chosen(_ place: Range<Double>?) {
        guard place != selected else { return }
        let before = selected
        selected = place
        guard !marking, attached.count < 2 else { return }
        if let place {
            attached = [place]
        } else if attached == [before] {
            attached = []
        }
    }

    /// The musician chose `place` in the notes, the one chosen already too: it is what «Отметить в нотах» waits for, and the way back
    /// from the whole piece.
    mutating func marked(_ place: Range<Double>) {
        guard marking || attached.isEmpty else { return }
        selected = place
        add(place)
    }

    /// `place` attached beside the others, at most once.
    mutating func add(_ place: Range<Double>) {
        marking = false
        if !attached.contains(place) { attached.append(place) }
    }

    /// A place taken out; the last one gone, it is the whole piece. The place in the notes stays chosen.
    mutating func remove(_ place: Range<Double>) {
        attached.removeAll { $0 == place }
    }

    mutating func whole() {
        marking = false
        attached = []
    }

    /// Waits for a place in the notes, or no longer does.
    mutating func mark(_ on: Bool) {
        marking = on
    }
}
