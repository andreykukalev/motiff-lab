import Foundation

/// A technique's label put on the place the musician named, as «Метка приёма» puts it on the chosen one.
struct PolkaLabelAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.labels]
    let seenInNotes = true

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard let asked = PolkaAskedPlace(action["place"], in: piece), let name = action["name"]?.string else { return .couldNot(.unknown) }
        return await piece.session.labels.put(name, on: asked.span) ? .labelled(name, asked.words(in: piece)) : .couldNot(.notLabelled(name))
    }
}

/// The place the musician named put in the bookmarks, as the shelf's flag puts the chosen one, under the name they gave it.
struct PolkaBookmarkAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.bookmarks]
    let seenInNotes = true

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard let asked = PolkaAskedPlace(action["place"], in: piece) else { return .couldNot(.unknown) }
        let name = action["name"]?.string
        return await piece.bookmarks.add(asked.span, name: name ?? "") ? .bookmarked(name, asked.words(in: piece)) : .couldNot(.notBookmarked)
    }
}

/// A phrase's boundary set where the musician named it, as the pencil's tool sets it.
struct PolkaBoundaryAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.phrases]
    let seenInNotes = true

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard let at = action["at"]?.int, let bar = action["bar"]?.int, let beat = action["beat"]?.int else { return .couldNot(.unknown) }
        guard await piece.score.phraseSigns.editPhrases(facadeRequest(["start": at])) else { return .couldNot(.noBoundary) }
        return .bounded(action["atEnd"]?.isTrue == true ? nil : BarBeat(bar: bar, beat: beat, part: BeatPart(sign: action["part"]?.string)))
    }
}
