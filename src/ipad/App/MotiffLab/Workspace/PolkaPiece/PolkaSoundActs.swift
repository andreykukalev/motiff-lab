import SwiftUI

/// Play, as the shelf's button: the chosen place, else from the cursor. What an answer lets hear gives way first.
struct PolkaPlayAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.sound, .cursor]
    // A PDF is never played.
    let seenInNotes = true

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        if let waits = piece.session.soundWaits { return .couldNot(.soundWaits(waits)) }
        // The musician is in another app by now: nothing starts to sound there.
        guard UIApplication.shared.applicationState != .background else { return .couldNot(.away) }
        let tools = piece.session.tools
        // An answer goes on with its panel closed: the musician may be recording by the time it comes.
        guard tools.takes.run.stage == .none else { return .couldNot(.notPlayed) }
        if piece.player.hearingAlone {
            piece.session.stopSound()
            _ = await settled { !piece.player.hearingAlone && tools.answersSound.sounding == nil && tools.findings.alone.sounding == nil }
        }
        if !piece.sounds { piece.session.play() }
        return await settled { piece.sounds } ? .played : .couldNot(.notPlayed)
    }
}

/// Pause, as the shelf's button.
struct PolkaStopAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.sound, .cursor]

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard piece.player.state != .stopped else { return .couldNot(.silent) }
        piece.session.stopSound()
        return await settled { piece.player.state == .stopped } ? .stopped : .couldNot(.unknown)
    }
}

/// The speed, to a percent or by a step from what it is, which the device alone knows; kept within what the player plays at.
struct PolkaSpeedAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.speed]

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        let was = piece.player.tempoPercent
        guard let asked = action["percent"]?.int ?? action["change"]?.int.map({ was + $0 }) else { return .couldNot(.unknown) }
        let speed = TempoReading.clamped(asked)
        guard speed != was || asked == was else { return .couldNot(asked > was ? .fastest(speed) : .slowest(speed)) }
        piece.player.tempoPercent = speed
        return .setSpeed(speed)
    }
}

/// «Повтор» on or off; it is the chosen place's, and in «Крупно» it is always on.
struct PolkaRepeatAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.repeats, .cursor]

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard case .bool(let on)? = action["on"] else { return .couldNot(.unknown) }
        guard piece.score.selectionModel.selection != nil else { return .couldNot(.noPlaceToRepeat) }
        guard on || !piece.session.tools.rhythm.open else { return .couldNot(.alwaysRepeats) }
        if piece.player.cycle != on {
            piece.player.apply(.cycle)
            // Turned on, it takes the cursor to the place's start.
            if on { await piece.cursorAtPlace() }
        }
        return .setRepeat(on)
    }
}

/// «Руки»: one hand, or both, where the notes tell them apart.
struct PolkaHandsAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.hands]

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard let hands = action["hand"]?.string.flatMap(PlayerHands.init(rawValue:)) else { return .couldNot(.unknown) }
        if let waits = piece.session.soundWaits { return .couldNot(.soundWaits(waits)) }
        guard hands == .both || piece.player.handsHeld.canSeparate else { return .couldNot(.handsTogether) }
        piece.player.sound.hands = hands
        return .setHands(hands)
    }
}
