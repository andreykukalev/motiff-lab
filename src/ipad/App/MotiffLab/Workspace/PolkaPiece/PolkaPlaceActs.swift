import SwiftUI

/// The place chosen, a new place as a double tap or a phrase's number makes it, with its own notice; the notes go to it,
/// and so does the cursor.
struct PolkaChooseAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.place, .repeats, .cursor, .beside]

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard let asked = PolkaAskedPlace(action["place"], in: piece) else { return .couldNot(.unknown) }
        let score = piece.score
        let sounding = piece.player.selection
        if let own = asked.own {
            await score.select(own.span.lowerBound, own.span.upperBound, replaces: true)
        } else {
            await score.select(request: ScoreController.barsRequest(asked.bars.lowerBound, asked.bars.upperBound), replaces: true)
        }
        guard asked.isChosen(score.selectionModel.selection, in: piece), let place = piece.place else {
            return .couldNot(asked.bars.count > ScoreSelection.mostBars ? .tooLong(asked.words(in: piece)) : .notChosen(asked.words(in: piece)))
        }
        piece.beside?.shown = nil
        if piece.player.selection != sounding { await piece.cursorAtPlace() }
        await score.reveal(asked.ticks.lowerBound)
        return .chose(place)
    }
}

/// The notes and the cursor go to the place, as a touch of the strip and a tap there take them; the chosen place stays.
struct PolkaGoToAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.cursor, .beside]
    let asksCursor = true

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard let asked = PolkaAskedPlace(action["place"], in: piece) else { return .couldNot(.unknown) }
        guard !piece.session.tools.rhythm.open else { return .couldNot(.largeOpen) }
        piece.beside?.shown = nil
        let start = asked.ticks.lowerBound
        piece.player.apply(.place(start))
        await piece.score.reveal(start)
        if piece.player.ready { _ = await settled { piece.sounds || abs(piece.player.tick - start) < 1 } }
        return .showed(asked.words(in: piece))
    }
}

/// Two of the musician's phrases or parts side by side over the notes, as «Показать рядом» of «Фразы» puts them.
struct PolkaSideBySideAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.beside]

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        let places = ["one", "other"].compactMap { PolkaAskedPlace(action[$0], in: piece)?.own }
        guard places.count == 2, let beside = piece.beside else { return .couldNot(.unknown) }
        guard !piece.session.tools.rhythm.open else { return .couldNot(.largeOpen) }
        let inOrder = places.sorted { $0.ticks.lowerBound < $1.ticks.lowerBound }
        beside.shown = .phrases(inOrder)
        return .besideEachOther(PolkaPieceCompare.title(inOrder, text: piece.session.text))
    }
}
