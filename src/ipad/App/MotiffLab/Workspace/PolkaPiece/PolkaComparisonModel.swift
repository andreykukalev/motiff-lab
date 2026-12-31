import Combine
import Foundation

/// Two places of the piece side by side while they stand over its notes (PolkaPieceCompare): the one owner of what music-core said of
/// them, of whether the second is shown as written, and of what is heard of them in turn (PolkaHeardAlone); it tells their page
/// (PolkaCompareSheet) what to show. A row's Play is the piece's own, of that place.
@MainActor
final class PolkaComparisonModel: ObservableObject {
    /// What it is all drawn for.
    struct Looks: Equatable {
        let places: [PolkaPlaceBeside]
        /// The notes' version (`RenderQueue.engravings`).
        let notes: Int
        /// The key the notes are shown in, from the written one.
        let semitones: Int
        let written: Bool
        let width: CGFloat
        /// How much larger than usual the musician reads the words.
        let size: Double
    }

    /// nil until it is read.
    @Published private(set) var comparison: PolkaComparison?
    @Published private(set) var failed = false
    /// «Как написано»: the second place stays in its own key.
    @Published var written = false
    /// The difference heard last, whose two places can be gone to.
    @Published private(set) var met: Int?
    let sheet = PolkaCompareSheet()
    let heard: PolkaHeardAlone<PolkaComparison.Heard>
    private let session: PolkaPieceSession
    private var read: Looks?
    /// The stretches of what was pressed last.
    private var pressedLast: (heard: PolkaComparison.Heard, steps: [PolkaComparison.Step])?

    init(session: PolkaPieceSession) {
        self.session = session
        heard = PolkaHeardAlone(player: session.player)
        heard.wire()
        sheet.pressed = { [weak self] event in self?.pressed(event) }
    }

    /// Reads the comparison where the places, the key or «Как написано» are other than last, engraves it for the width and shows it.
    func show(_ looks: Looks) async {
        guard looks.width > 0, looks.places.count == 2, let piece = session.score.piece?.id else { return }
        var comparison = self.comparison
        if comparison == nil || read?.places != looks.places || read?.notes != looks.notes || read?.semitones != looks.semitones || read?.written != looks.written {
            comparison = await compare(looks, piece: piece)
        }
        var notes: String?
        if let comparison { notes = await CompareEngraver.engrave(comparison.answer.document, width: looks.width) }
        guard !Task.isCancelled else { return }
        failed = notes == nil
        guard let comparison, let notes else { return }
        // What was heard is of the differences that stood before.
        if comparison.answer.differences != self.comparison?.answer.differences || read?.places != looks.places {
            heard.stop()
            met = nil
        }
        (self.comparison, read) = (comparison, looks)
        sheet.show(comparison.shown(notes, beats: session.player.barBeats, size: looks.size, session.text))
    }

    private func compare(_ looks: Looks, piece: Int32) async -> PolkaComparison? {
        let places = looks.places
        guard let answer = await PlacesCompareAnswer.read(piece: piece, places[0].ticks, places[1].ticks, phrases: places.allSatisfy { $0.own != nil },
                                                          written: looks.written, semitones: looks.semitones),
              let first = await notes(looks.semitones, piece) else { return nil }
        let second = answer.semitones == 0 ? first : await notes(PlayerSound.withinAnOctave(looks.semitones - answer.semitones), piece)
        return second.map { PolkaComparison(places: places, answer: answer, notes: [first, $0]) }
    }

    /// The piece's notes `semitones` from the written ones; none where it has no sound.
    private func notes(_ semitones: Int, _ piece: Int32) async -> [PlaybackNote]? {
        await PieceCore(piece: piece).playback(PlayerSound(semitones: semitones).request).value.map { PlaybackScore($0).notes }
    }

    // MARK: - The sound

    /// What sounds of the two, for the page and the line over them; the piece's own sound lights the place it plays.
    var sounding: CompareSounding {
        if let step { return CompareSounding(row: step.difference == nil ? step.side : nil, difference: step.difference) }
        let place = session.score.selectionModel.selection.map { $0.onset..<$0.end }
        let row = comparison?.places.firstIndex { $0.span == place }
        return CompareSounding(row: session.playing && heard.sounding == nil && !session.player.hearingAlone ? row : nil)
    }

    /// The stretch that sounds now; nil while none of the two's does.
    var step: PolkaComparison.Step? {
        guard let pressedLast, heard.sounding == pressedLast.heard, pressedLast.steps.indices.contains(heard.pass) else { return nil }
        return pressedLast.steps[heard.pass]
    }

    /// The button over the notes: all of it in turn, or it stops. Starts or stops the sound.
    func playMain() {
        comparison.map { play($0.main) }
    }

    private func play(_ what: PolkaComparison.Heard) {
        guard let comparison, session.soundWaits == nil else { return }
        let steps = comparison.steps(of: what)
        pressedLast = (what, steps)
        heard.press(what) { steps.map(\.pass) }
    }

    /// Follows the sound: the page lights what sounds, and the difference stays named after it.
    func follow(_ sounding: CompareSounding) {
        sheet.sound(sounding)
        if let difference = sounding.difference { met = difference } else if sounding.row != nil { met = nil }
    }

    /// The two leave the screen: what is heard of them stops, the piece as it stood.
    func close() {
        heard.stop()
    }

    private func pressed(_ event: CompareEvent) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        switch event {
        case .paper: session.tools.paperTouched()
        case .difference(let index): play(.difference(index))
        case .pause: if heard.sounding == nil { session.play() } else { heard.stop() }
        case .play(let row): listen(row)
        }
    }

    /// A row's Play: the place it is becomes the screen's and plays, after what sounds of the two has given way.
    private func listen(_ row: Int) {
        guard let place = comparison?.places[row], session.soundWaits == nil else { return }
        Task {
            if heard.sounding != nil {
                heard.stop()
                _ = await settled { heard.sounding == nil && !session.playing }
            }
            session.phrases.listen(place.span)
        }
    }
}
