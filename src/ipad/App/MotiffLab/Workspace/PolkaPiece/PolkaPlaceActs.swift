import SwiftUI

/// The place chosen, a new place as a double tap or a phrase's number makes it, with its own notice; the notes go to it,
/// and so does the cursor.
struct PolkaChooseAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.place, .repeats, .cursor, .beside, .sound, .speed]
    let seenInNotes = true

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard let asked = PolkaAskedPlace(action["place"], in: piece) else { return .couldNot(.unknown) }
        let score = piece.score
        let sounding = piece.player.selection
        await score.select(asked.span.lowerBound, asked.span.upperBound, replaces: true)
        guard asked.isChosen(score.selectionModel.selection), let place = piece.place else {
            return .couldNot(asked.bars.count > ScoreSelection.mostBars ? .tooLong(asked.words(in: piece)) : .notChosen(asked.words(in: piece)))
        }
        await piece.leaveBeside()
        if piece.player.selection != sounding { await piece.cursorAtPlace() }
        await score.reveal(asked.ticks.lowerBound)
        return .chose(place)
    }
}

/// The notes and the cursor go to the place, as the map and a tap there take them; the chosen place stays.
struct PolkaGoToAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.cursor, .beside, .sound]
    let asksCursor = true
    let seenInNotes = true

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard let asked = PolkaAskedPlace(action["place"], in: piece) else { return .couldNot(.unknown) }
        await piece.leaveBeside()
        let start = asked.ticks.lowerBound
        piece.player.apply(.place(start))
        await piece.score.reveal(start)
        if piece.player.ready { _ = await settled { piece.sounds || abs(piece.player.tick - start) < 1 } }
        return .showed(asked.words(in: piece))
    }
}

/// Two places side by side over the notes, as «Показать рядом» of «Фразы» puts two phrases.
struct PolkaSideBySideAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.beside, .sound]
    let seenInNotes = true

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        let places = ["one", "other"].compactMap { PolkaAskedPlace(action[$0], in: piece)?.ticks }
        guard places.count == 2, piece.beside != nil else { return .couldNot(.unknown) }
        guard !piece.session.tools.window.open else { return .couldNot(.windowOpen) }
        let inOrder = places.sorted { $0.lowerBound < $1.lowerBound }
        await piece.leaveBeside(for: .places(inOrder))
        return .besideEachOther(PolkaPlaceBeside.title(inOrder.map { PolkaPlaceBeside($0, in: piece.session) }, piece.session.text))
    }
}
