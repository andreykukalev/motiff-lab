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
            _ = await settled { !piece.player.hearingAlone && tools.answersSound.sounding == nil && tools.rhythm.findings.alone.sounding == nil }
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

/// The tempo, to a number of beats, to a share of the piece's or by a step from what it is, which the device alone knows; kept
/// within what the player plays at.
struct PolkaSpeedAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.speed]

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        let tempo = piece.player.tempo
        guard let asked = Self.asked(action, of: tempo) else { return .couldNot(.unknown) }
        // An answer goes on with its panel closed: the metronome a take is played to keeps its beat.
        guard piece.session.tools.takes.run.stage == .none else { return .couldNot(.takeGoesOn) }
        let was = tempo.share
        let words = PolkaTempoWords(piece.session.text, tempo.reading)
        let share = TempoShare.clamped(asked)
        guard share != was || asked == was else { return .couldNot(asked > was ? .fastest(words.said(share)) : .slowest(words.said(share))) }
        tempo.share = share
        return .setTempo(words.said(share))
    }

    /// The share asked, past the limits too; nil for beats of a piece whose beats are not known.
    static func asked(_ action: JSONValue, of tempo: TempoSetting) -> Double? {
        if let beats = action["beats"]?.int {
            guard let reading = tempo.reading, reading.known else { return nil }
            return beats == reading.heard() ? TempoShare.whole : Double(beats) / reading.beatsPerMinute
        }
        if let percent = action["percent"]?.int { return TempoShare.share(percent) }
        return action["change"]?.int.map { TempoShare.rounded(tempo.share + TempoShare.share($0)) }
    }
}

/// «Повтор» on or off; it is the chosen place's.
struct PolkaRepeatAct: PolkaAct {
    let changes: Set<PolkaActPart> = [.repeats, .cursor, .speed]

    func perform(_ action: JSONValue, in piece: PolkaActState) async -> PolkaDeed {
        guard case .bool(let on)? = action["on"] else { return .couldNot(.unknown) }
        guard piece.score.selectionModel.selection != nil else { return .couldNot(.noPlaceToRepeat) }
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
