import Combine
import Foundation

/// The keyboard under the recording's wave (canvas ZV-30): whether it shows, and which keys sound at a moment, as the iPad hears them
/// (`RecordingNotes`, a machine's hearing and never the truth). It asks for the notes round the place heard while it shows and lets go
/// when it does not: hidden, the screen gone or the app away. «Клавиши» is not kept: a recording opens with its wave alone.
@MainActor
final class RecordingSoundingKeys: ObservableObject {
    /// What is taken round the place, in milliseconds before and after it, how near its end the next is taken, and the least taken where
    /// the rest was not heard yet.
    private static let before = 2_000, after = 8_000, spare = 3_000, least = 1_000

    @Published private(set) var shown = false
    /// The keys drawn: the canvas's 26 white ones, and more where the recording goes past them; never fewer again.
    @Published private(set) var range = RecordingPianoRange.least
    /// What stands in the way of the notes, or that they are being heard; nil while the keys show what sounds.
    @Published private(set) var wait: RecordingNotes.State?

    private var notes: RecordingNotes?
    private var following: AnyCancellable?
    /// The notes round the place, and the stretch they were taken for; nil until it was heard.
    private var near: (stretch: Range<Int>, notes: [HeardNote])?
    /// The place last followed, and the semitones the sound is moved by.
    private var last = (place: 0, moved: 0)
    /// The app is away, or the screen has gone: nothing is heard until it is back.
    private var away = false

    /// The recording's sound has opened.
    func take(_ sound: URL, milliseconds: Int) {
        take(RecordingNotes(sound, milliseconds: milliseconds))
    }

    /// The same with the notes made: the tests give their own.
    func take(_ heard: RecordingNotes) {
        notes?.rest()
        notes = heard
        near = nil
        // On the next turn, when the change is made: a window heard, or why there are no more.
        following = heard.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in
            guard let self, shown, !away else { return }
            look(again: true)
        }
        if shown { look(again: true) }
    }

    func show(_ on: Bool) {
        guard on != shown else { return }
        shown = on
        if on { look(again: true) } else { notes?.rest() }
    }

    /// The place heard is now `place`, the sound moved by `moved` semitones.
    func follow(_ place: Int, moved: Int) {
        let again = last.moved != moved
        last = (place, moved)
        if shown, !away { look(again: again) }
    }

    func rest() {
        away = true
        notes?.rest()
    }

    func wake() {
        away = false
        if shown { look(again: true) }
    }

    /// The keys that sound at `place`, by their MIDI numbers, moved as the sound is; nil where the iPad has not heard yet.
    func sounding(at place: Int) -> Set<Int>? {
        guard let near, near.stretch.contains(place) else { return nil }
        return Set(near.notes.filter { $0.start <= place && place < $0.end }.map { $0.key + last.moved })
    }

    /// Asks for the notes round the place, and takes them where they are not at hand or `again`. Changes the range and the wait.
    private func look(again: Bool) {
        guard let notes else { return }
        let place = last.place
        let round = max(0, place - Self.before)..<(place + Self.after)
        notes.look(at: round)
        if again || near.map({ !$0.stretch.contains(place) || $0.stretch.upperBound < place + Self.spare }) ?? true {
            near = [round, place..<(place + Self.least)].lazy.compactMap { stretch in notes.notes(in: stretch).map { (stretch: stretch, notes: $0) } }.first
            if let keys = near?.notes.map({ $0.key + last.moved }) {
                let grown = range.holding(keys)
                if grown != range { range = grown }
            }
            objectWillChange.send()
        }
        let waits = near == nil ? notes.state : nil
        if wait != waits { wait = waits }
    }
}
