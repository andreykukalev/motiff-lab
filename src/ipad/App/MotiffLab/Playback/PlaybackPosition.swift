import Foundation

/// The playback model of v0.5.2 (#495 UX-10, the architect's design playback-model-v0.5.2; «Два
/// указателя и режимы»): one position in the engine, two playheads on screen, one Play button and the selection's Цикл. The
/// engine's position is the black playhead, the piece's place; the blue one stores nothing, it is the position held to the
/// selection; Цикл is the promise that while it is on, playback keeps the position inside the selection.
///
/// The Swift port of the reference, src/shared/Scripts/playback/playback-model.ts: the same pure rules (the
/// design's T1–T16, the drag of a playhead included), run on the same case file, tests/ipad/MotiffLabTests/Golden/playback-model.json
/// (PlaybackPositionTests), but for rules of the iPad's own (Golden/playback-model-ipad.json): a selection changed while
/// Цикл plays takes the position to its start when it does not hold it (`select`), a new place or an edge moved as the
/// musician changed it (`PlaceChange`, 17.12), a tap on the score's beat leaves Цикл on (`place`), and so does the black
/// playhead let go outside the selection (`release`). Player owns the selection, Цикл and the lead-in and sends the steps
/// to the engine.
enum PlaybackModel {
    /// The selection and Цикл are the player's own, the tick and the transport the engine's.
    struct State: Equatable {
        /// The selection as the range it plays, [start, end).
        var selection: Range<Double>?
        /// Цикл: the selection loops while it is on; it means something only with a selection, and is kept without one.
        var loop: Bool
        var tick: Double
        var transport: TransportState
        /// The iPad's own (answers 14 and 16, `place`): the position was put outside the selection with Цикл on, so Play plays
        /// from it into the selection, which then loops; any other move of the position, the selection or Цикл ends it.
        var leadIn = false
        /// The iPad's own (30.12, `Event.once`): with Цикл off the selection still holds the sound, which plays it once.
        var once = false
    }

    /// Which playhead a gesture held: the black one is the piece's, the blue one the selection's.
    enum Handle: String {
        case black, blue
    }

    enum Event: Equatable {
        /// T1–T3: the Play button, Space or a pedal.
        case press
        /// T4–T6: the engine reported where it is and whether it plays (it loops and stops by itself).
        case report(tick: Double, transport: TransportState)
        /// T7, T8: the Цикл control.
        case cycle
        /// The iPad's own (30.12): from now on a selection sounds once with Цикл off, or the piece plays on past it again.
        case once(Bool)
        /// T9–T11: the selection appeared, changed or went (nil), and how the musician changed it (`kept` for a change no
        /// step of theirs made now: the resume point, Undo, the recording's segment).
        case select(Range<Double>?, PlaceChange = .kept)
        /// T12: a tap on a beat or a bar, or on the whole-piece strip, moves the black playhead.
        case seek(Double)
        /// T12 on the iPad's score (Andrei's answers 14 and 16, 2026-11-18): a tap on a beat, or the position kept with the
        /// notes' view put back, moves the black playhead and leaves Цикл as it is.
        case place(Double)
        /// T13: a tap on the falling notes, or VoiceOver's step there, moves the position inside the selection.
        case seekInLoop(Double)
        /// T14: a playhead's handle taken by the pen or a finger: playback stands while it is held.
        case grab
        /// T15: the held playhead dragged to a tick the view already put on the grid and in its bar (playhead-drag.ts); with
        /// `jump`, put there by a long press (#582 item 12): it goes there without sounding what lies between.
        case drag(Handle, to: Double, jump: Bool = false)
        /// T16: a playhead let go where the position now is, playing on when it played as the gesture began.
        case release(Handle, resume: Bool)
    }

    /// How the place changed, for where the one cursor goes (17.12, kit «Курсор звука, место и что звучит», brief 6.8.4
    /// item 6). The selection is what sounds, so its start is the start of what sounds.
    enum PlaceChange: Equatable {
        /// Not by the musician now: the rule of T9–T11 as before (`select`).
        case kept
        /// A new place by any path (drawn, a bar chosen, a phrase, a neighbour): the cursor to its start, playing on.
        case new
        /// An edge moved: the cursor stays if the place still holds it, else to its start, playing on.
        case edge
        /// «Вернуть» after a new place (the lead's decision of 17.12): the place before and the cursor where it was,
        /// playing on; outside the place with Цикл on it is a lead-in, as a tap there makes (`place`).
        case back(Double)
    }

    /// The colour of the Play button and its words: the selection's (cobalt) or the piece's (ink).
    enum Context: String {
        case selection, piece
    }

    /// What the views draw, derived from the state alone.
    struct View: Equatable {
        /// Whether the position lies inside the selection, from its start up to, not at, its end.
        var inside: Bool
        /// The black playhead: the position, always shown.
        var black: Double
        /// The blue playhead, with a selection: the position held to it; at its end it stands at the band's right edge.
        var blue: Double?
        var playing: Bool
        /// Playing, where the sound is; stopped, what Play will play.
        var context: Context
        /// The place the Play button names: the position, or stopped with Цикл on outside the selection, where Play starts.
        var at: Double
    }

    /// The model after an event, as the engine will report it once it has the steps, and the steps, in order.
    typealias Decision = (state: State, steps: [TransportStep])

    static func inside(_ tick: Double, _ selection: Range<Double>?) -> Bool {
        selection?.contains(tick) ?? false
    }

    static func playing(_ transport: TransportState) -> Bool {
        transport != .stopped
    }

    /// The passage the engine loops for this model: the selection while Цикл is on, else none. Other owners of the engine's
    /// loop (hearing in turn, a variation, the circle's scale) put this one back when they end.
    static func engineLoop(_ state: State) -> Range<Double>? {
        state.loop ? state.selection : nil
    }

    /// The selection as the sound keeps to it, round and round or `once`; nil where the piece plays on past it.
    static func held(_ state: State) -> Range<Double>? {
        state.loop || state.once ? state.selection : nil
    }

    /// The engine's loop for this model, as a step: round and round, once, or none.
    static func loopStep(_ state: State) -> TransportStep {
        guard let selection = held(state) else { return .loopOff }
        return state.loop ? .loop(selection) : .once(selection)
    }

    /// The two playheads, the Play button's colour and the place it names.
    static func view(of state: State) -> View {
        let within = inside(state.tick, state.selection)
        let sounding = playing(state.transport)
        var blue: Double?
        var at = state.tick
        var holds = within
        if let selection = state.selection {
            if within {
                blue = state.tick
            } else {
                blue = held(state) != nil ? selection.lowerBound : min(max(state.tick, selection.lowerBound), selection.upperBound)
            }
            if !sounding && !state.leadIn {
                holds = held(state) != nil || within
                if held(state) != nil && !within { at = selection.lowerBound }
            }
        }
        return View(inside: within, black: state.tick, blue: blue, playing: sounding, context: holds ? .selection : .piece, at: at)
    }

    /// The model's answer to an event: what the engine is told and what the state becomes.
    static func next(_ state: State, _ event: Event) -> Decision {
        switch event {
        case .press:
            return press(state)
        case .report(let tick, let transport):
            var after = state
            after.tick = tick
            after.transport = transport
            after.leadIn = state.leadIn && !inside(tick, state.selection)
            return (after, [])
        case .cycle:
            return cycle(state)
        case .once(let on):
            return once(state, on)
        case .select(let selection, let change):
            return select(state, selection, change)
        case .seek(let at):
            return seek(state, to: at)
        case .place(let at):
            return place(state, at: at)
        case .seekInLoop(let at):
            return seekInLoop(state, to: at)
        case .grab:
            return grab(state)
        case .drag(let handle, let at, let jump):
            return drag(state, handle, to: at, jump: jump)
        case .release(let handle, let resume):
            return release(state, handle, resume: resume)
        }
    }

    /// T1 a pause while it plays; T2 stopped with Цикл on outside the selection, the selection from its start, or after a
    /// lead-in (`place`) from the position: the engine starts there with no loop, then loops the selection as it reaches its
    /// end; T3 else from the position.
    private static func press(_ state: State) -> Decision {
        var after = state
        if playing(state.transport) {
            after.transport = .stopped
            return (after, [.pause])
        }
        after.transport = .playing
        if let selection = held(state), !selection.contains(state.tick) {
            if state.leadIn { return (after, [.loopOff, .play, loopStep(state)]) }
            after.tick = selection.lowerBound
            return (after, [.seek(selection.lowerBound), .play])
        }
        return (after, [.play])
    }

    /// T7 on: the selection loops and the position goes to its start, playing on or waiting there as it was; T8 off:
    /// playback goes on past the selection, or with `once` stops at its end. Without a selection there is no Цикл to press.
    private static func cycle(_ state: State) -> Decision {
        guard let selection = state.selection else { return (state, []) }
        var after = state
        after.loop = !state.loop
        after.leadIn = state.loop && ahead(after)
        if state.loop {
            return (after, [loopStep(after)])
        }
        after.tick = selection.lowerBound
        return (after, [.loop(selection), .seek(selection.lowerBound)])
    }

    /// A selection that holds the sound with the position outside it: Play goes on from there into it.
    private static func ahead(_ state: State) -> Bool {
        held(state) != nil && !inside(state.tick, state.selection)
    }

    /// With Цикл on nothing changes now; off, the selection takes the sound where it is, or lets it go.
    private static func once(_ state: State, _ on: Bool) -> Decision {
        guard on != state.once else { return (state, []) }
        var after = state
        after.once = on
        guard !state.loop, state.selection != nil else { return (after, []) }
        after.leadIn = ahead(after)
        return (after, [loopStep(after)])
    }

    /// T9 a selection appears: Цикл turns on (design question В2); T10 it changes: Цикл as it was; T11 it goes: nothing
    /// loops, Цикл is kept. The engine loops the new selection while Цикл is on. Where the position goes is the change's
    /// (`cursor`); the transport stays as it was, so playing plays on from there.
    /// Golden/playback-model-ipad.json holds these cases in place of the shared ones they replace.
    private static func select(_ state: State, _ selection: Range<Double>?, _ change: PlaceChange) -> Decision {
        guard selection != state.selection else { return (state, []) }
        var after = state
        after.selection = selection
        after.leadIn = false
        if state.selection == nil && selection != nil {
            after.loop = true
        }
        let wanted = held(after)
        var steps: [TransportStep] = wanted != nil || held(state) != nil ? [loopStep(after)] : []
        if let to = cursor(state, in: selection, looping: wanted != nil, change) {
            after.tick = to
            after.leadIn = wanted.map { !$0.contains(to) } ?? false
            steps.append(.seek(to))
        }
        return (after, steps)
    }

    /// Where the position goes with a new selection, nil where it stays. Kept: stopped, it stays (Play starts at the
    /// selection's start, T2); the iPad's own rule (v0.6.3, #608 item 3, the lead's decision reversing #521 5 here; the web's
    /// reference keeps it): playing with Цикл on, a position the new selection does not hold, behind it or ahead of it, goes
    /// to its start, one it holds plays on. 17.12 (kit «Курсор звука, место и что звучит», brief 6.8.4 item 6, the old rule
    /// «the position stays» cancelled): a new place takes it to its start, an edge moved keeps it only inside, and «Вернуть
    /// прежнее» puts it back where it was, with a place or none.
    private static func cursor(_ state: State, in selection: Range<Double>?, looping: Bool, _ change: PlaceChange) -> Double? {
        if case .back(let at) = change { return max(0, at) }
        guard let selection else { return nil }
        let holds = selection.contains(state.tick)
        switch change {
        case .new:
            return selection.lowerBound
        case .edge:
            return holds ? nil : selection.lowerBound
        case .kept, .back:
            return playing(state.transport) && looping && !holds ? selection.lowerBound : nil
        }
    }

    /// T12: the black playhead is the piece's, so taking it out of the selection leaves the loop: Цикл turns off first (В8).
    private static func seek(_ state: State, to at: Double) -> Decision {
        let to = max(0, at)
        var after = state
        after.tick = to
        after.leadIn = false
        if held(state) != nil && !inside(to, state.selection) {
            after.loop = false
            after.leadIn = state.once
            return (after, [loopStep(after), .seek(to)])
        }
        return (after, [.seek(to)])
    }

    /// T12 on the iPad's score (answers 14 and 16): the position goes there and Цикл stays as it is. Outside the selection
    /// with Цикл on it is a lead-in: playing, it plays on and the engine's loop takes it round at the selection's end;
    /// stopped, Play plays from there (T2). With Цикл off it is T12.
    private static func place(_ state: State, at: Double) -> Decision {
        let to = max(0, at)
        var after = state
        after.tick = to
        after.leadIn = held(state) != nil && !inside(to, state.selection)
        return (after, [.seek(to)])
    }

    /// T13: the falling notes move the position inside the selection only, so Цикл stays as it is.
    private static func seekInLoop(_ state: State, to at: Double) -> Decision {
        guard let selection = state.selection else { return (state, []) }
        let to = min(max(at, selection.lowerBound), max(selection.lowerBound, selection.upperBound - 1))
        var after = state
        after.tick = to
        after.leadIn = false
        return (after, [.seek(to)])
    }

    /// T14: playback stands while a playhead is held, so the drag is heard alone; the player keeps whether it played (T16).
    private static func grab(_ state: State) -> Decision {
        guard playing(state.transport) else { return (state, []) }
        var after = state
        after.transport = .stopped
        return (after, [.pause])
    }

    /// T15: the position follows the held playhead. The black one goes anywhere in the piece (the view keeps it in its bar on
    /// the score); the blue one stays inside the selection, so Цикл is never touched while it moves. Nothing is sent when the
    /// place is where the position already is. The engine scrubs there: the notes whose starts it passes sound (#495 UX-09).
    private static func drag(_ state: State, _ handle: Handle, to at: Double, jump: Bool) -> Decision {
        var to = max(0, at)
        if handle == .blue {
            guard let selection = state.selection else { return (state, []) }
            to = min(max(at, selection.lowerBound), max(selection.lowerBound, selection.upperBound - 1))
        }
        guard to != state.tick else { return (state, []) }
        var after = state
        after.tick = to
        after.leadIn = false
        // Put down by a long press it seeks: nothing it jumped over sounds, and the drag's first move sounds the note it leaves.
        let step: TransportStep = jump ? .seek(to) : .scrub(from: state.tick, to: to)
        return (after, [step])
    }

    /// T16, the rules of letting go: the drag's notes fade first; playing when the gesture began, it plays on from there.
    /// The iPad's own (17.12, kit «Курсор звука, место и что звучит», C-06 «Курсор за местом, повтор ждёт»; brief 6.8.4
    /// items 4 and 8): the black playhead let go outside the selection with Цикл on leaves Цикл on and is a lead-in, as a
    /// tap there (`place`): before the selection it plays into it, after it on through the piece while the loop waits.
    /// The blue one stays inside the selection and leaves Цикл alone.
    private static func release(_ state: State, _ handle: Handle, resume: Bool) -> Decision {
        var after = state
        var steps: [TransportStep] = [.scrubEnd]
        let leadsIn = handle == .black && held(state) != nil && !inside(state.tick, state.selection)
        after.leadIn = leadsIn
        if resume && !playing(state.transport) {
            after.transport = .playing
            // The engine plays a loop from its start when it starts outside it (PlaybackEngine.play), so it starts with
            // none and loops as it gets there, as Play after a lead-in (`press`).
            steps += leadsIn ? [.loopOff, .play, loopStep(state)] : [.play]
        }
        return (after, steps)
    }
}

/// Notes heard in place of the piece's own (`Player.hearAlone`), which take its one cursor with them.
struct AloneSound: Equatable {
    /// How the piece stood before them, for the cursor to go back there; nil as the musician moves the cursor, the place or
    /// the repeat meanwhile, which ends them (`Player.apply`): then it stays where they put it.
    var before: PlaybackModel.State?
}

/// What the engine is told, in order (PlaybackModel's steps, Player.perform).
enum TransportStep: Equatable {
    case pause
    case play
    case seek(Double)
    case loop(Range<Double>)
    /// The range played through once: the sound stops at its end, back at its start.
    case once(Range<Double>)
    case loopOff
    /// The position moved by a drag while stopped: the notes whose starts it passed sound (#495 UX-09).
    case scrub(from: Double, to: Double)
    /// The drag let go: the notes it sounded fade.
    case scrubEnd
}

/// What the score's page is told for its cursor (`motiff.playheads`, Scripts/score/page-contract.ts `PagePlayheads`): what
/// sounds, on every staff of the system (1.7.1: a selection is both hands), and the bar before the place while it sounds.
enum PlayheadsShown {
    static func selection(_ range: Range<Double>) -> [String: Any] {
        ["start": range.lowerBound, "end": range.upperBound]
    }

    /// What sounds before the place starts («+1 перед местом», kit «Курсор звука, место и что звучит», C-04), which the page
    /// draws hatched; nil when what sounds starts with the place or nothing sounds.
    static func lead(sounds: Range<Double>?, placeStart: Double?) -> Range<Double>? {
        guard let sounds, let placeStart, sounds.lowerBound < placeStart else { return nil }
        return sounds.lowerBound..<min(placeStart, sounds.upperBound)
    }
}
