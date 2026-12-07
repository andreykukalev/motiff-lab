import SwiftUI

// What a place's card changes and what a draft shows on request (v1.14 «Свой черновик за три шага», plan items 2 and 4):
// «Изменить» at the head of a place's card, the place's key and tempo, each a step of the draft through the seam's own step
// (`SourcesController.take(_:of:)`, music-core's drafts.transpose and drafts.tempo), undone from its toast; and which of the
// draft's controls stand in its row and card while the draft is one place. Nothing here changes the draft by itself.

/// What a draft's row and a place's card show only once there is something to show (v1.14 plan item 4, Andrei's answer 1
/// of 2026-12-07): «Карта» stands in the row with a second place or variant, «Полка · N» once the shelf has one, each else
/// one touch away in «Ещё»; a place's variants, its «основа» and «Взять всё уверенное» with its second variant.
enum DraftOnRequest {
    /// «Карта» in the draft's row: a second place (a bridge's too) or a second variant of a place.
    static func mapInRow(_ draft: DraftViewAnswer.Draft) -> Bool {
        draft.places.count > 1 || draft.places.contains(where: variantsShown)
    }

    /// «Полка · N» in the draft's row: something on the shelf.
    static func shelfInRow(_ draft: DraftViewAnswer.Draft) -> Bool {
        !draft.shelf.isEmpty
    }

    /// The place's variants with the base marked, and «Взять всё уверенное», in its card: with a second variant. One
    /// variant is the place itself, which the card's title names.
    static func variantsShown(_ place: DraftViewAnswer.Place) -> Bool {
        place.variants.count > 1
    }
}

/// A change of a place's key or tempo as music-core's step takes it, a seam's offer (`DraftSeamsAnswer.Offer`) the card
/// makes itself, its label the toast's words: «Место ① на полтона выше», «Место ①: ♩ = 80». No key is named: the iPad
/// names no key music-core has not named, and drafts.transpose answers none (E-draft14-2).
enum DraftPlaceChange {
    /// «−½», «+½», an octave down and up: drafts.transpose takes 1 to 24 semitones either way.
    static let keySteps = [-1, 1, -12, 12]
    /// The tempos drafts.tempo takes, in quarter notes a minute.
    static let tempos = 20...300

    /// The key is changed but on a guitar draft: its notes keep the strings and frets placed for their pitch, so a place
    /// moved would sound and show on other frets than its tablature (E-draft14-1); a guitar draft's key is chosen when it
    /// is saved («Сохранить для гитары» in another key).
    static func keyOffered(_ draft: DraftViewAnswer.Draft) -> Bool {
        draft.guitar == nil
    }

    /// The place's number as music-core's label starts with it: «①» of «① Ноты 9–16».
    static func number(_ place: DraftViewAnswer.Place) -> String {
        String(place.label.prefix { !$0.isWhitespace })
    }

    /// The step moving `place` by `semitones` (one of `keySteps`), named for its toast.
    static func transpose(_ place: DraftViewAnswer.Place, by semitones: Int, _ text: UIText) -> DraftSeamsAnswer.Offer {
        DraftSeamsAnswer.Offer(kind: "transpose", place: place.id, semitones: semitones, quarterNotesPerMinute: nil,
                               label: text.format(words(semitones).toast, number(place)))
    }

    /// The step playing `place` at `perMinute` quarter notes a minute from its start, named for its toast.
    static func tempo(_ place: DraftViewAnswer.Place, _ perMinute: Int, _ text: UIText) -> DraftSeamsAnswer.Offer {
        DraftSeamsAnswer.Offer(kind: "tempo", place: place.id, semitones: nil, quarterNotesPerMinute: perMinute,
                               label: text.format("drafts.toastTempo", number(place), String(perMinute)))
    }

    /// The words of a key step: its button, what VoiceOver says of it, its toast. «−½» and «+½» as «Тональность» in
    /// «Инструмент» writes them (`KeyMenuRow`).
    static func words(_ semitones: Int) -> (button: String, spoken: String, toast: String) {
        switch semitones {
        case -1: ("key.down", "key.downLabel", "drafts.toastLower")
        case 1: ("key.up", "key.upLabel", "drafts.toastHigher")
        case ..<0: ("drafts.octaveDown", "drafts.octaveDown", "drafts.toastOctaveDown")
        default: ("drafts.octaveUp", "drafts.octaveUp", "drafts.toastOctaveUp")
        }
    }

    /// The tempo of the draft's view at `onset` (a place's start), in whole quarter notes a minute within `tempos`, from
    /// the tempos its playback answers; nil with none.
    static func perMinute(at onset: Int, in tempos: [PlaybackAnswer.TempoChange]) -> Int? {
        guard let tempo = tempos.last(where: { $0.at <= Double(onset) }) ?? tempos.first, tempo.microsecondsPerQuarter > 0 else { return nil }
        let perMinute = Int((60_000_000 / tempo.microsecondsPerQuarter).rounded())
        return min(max(perMinute, Self.tempos.lowerBound), Self.tempos.upperBound)
    }
}

/// A place's tempo being chosen in its card: the tempo it plays at now and the one asked, within the tempos drafts.tempo
/// takes; «Применить» only once they differ.
struct DraftTempoChoice: Equatable, Sendable {
    let now: Int
    private(set) var asked: Int

    init(_ now: Int) {
        self.now = now
        asked = now
    }

    /// The tempo asked `by` quarter notes a minute on, kept within `DraftPlaceChange.tempos`.
    mutating func step(by change: Int) {
        asked = min(max(asked + change, DraftPlaceChange.tempos.lowerBound), DraftPlaceChange.tempos.upperBound)
    }

    /// The tempo to send; nil while it is the place's own.
    var changed: Int? {
        asked == now ? nil : asked
    }
}

/// «Изменить»'s key and tempo at the head of a place's card (v1.14 plan item 2): «Тональность» «−½», «+½», «Октава ниже»
/// and «Октава выше», each a step at once (none on a guitar draft, E-draft14-1); «Темп…», which reads the tempo the
/// place plays at now (only then, as it reads the view's playback) and steps it, held on, «Применить» once it differs, as
/// the place's length does (`DraftLengthRow`). Each step goes through the card's `act`, which holds its other steps until
/// the view has opened again and says why one was refused.
struct DraftPlaceChanges: View {
    let score: ScoreController
    let place: DraftViewAnswer.Place
    let draft: DraftViewAnswer.Draft
    let owner: SourcesController
    let text: UIText
    let act: (@escaping @MainActor () async -> Bool) -> Void
    @State private var tempo: DraftTempoChoice?
    /// The place «Темп…» was tapped for, while its tempo is read.
    @State private var asked: DraftViewAnswer.Place?
    /// The tempo could not be read: the card says so under «Темп…».
    @State private var unread = false

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            if DraftPlaceChange.keyOffered(draft) {
                VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                    Text(text["key.title"]).dsType(.label).foregroundStyle(Color.ds("ink-2"))
                    FlowLayout(spacing: CGFloat.ds("s-2"), alignment: .center) {
                        ForEach(DraftPlaceChange.keySteps, id: \.self) { semitones in
                            let words = DraftPlaceChange.words(semitones)
                            Button(text[words.button]) {
                                act { await owner.take(DraftPlaceChange.transpose(place, by: semitones, text), of: draft.id) }
                            }
                            .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                            .accessibilityLabel(text[words.spoken])
                        }
                    }
                }
            }
            tempoRow
        }
        // E-draft14-4: tapped, the tempo read, the stepper shown at the place's own; a place changed meanwhile drops the answer.
        .task(id: asked) {
            guard let asked else { return }
            let read = await score.placeTempo(asked)
            guard !Task.isCancelled else { return }
            tempo = read.map(DraftTempoChoice.init)
            unread = read == nil
            self.asked = nil
        }
        // The place changed (a step taken): the stepper goes, read again at the next «Темп…».
        .onChange(of: place) { _, _ in
            asked = nil
            tempo = nil
            unread = false
        }
    }

    @ViewBuilder private var tempoRow: some View {
        if let tempo {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                PageStepper(label: text["drafts.tempo"], spoken: text["drafts.tempoSpoken"], value: tempo.asked, range: DraftPlaceChange.tempos,
                            shown: TempoReading.note(beat: "quarter") + " = " + String(tempo.asked)) { self.tempo?.step(by: $0) }
                HStack(spacing: CGFloat.ds("s-2")) {
                    // «Применить», the word the place's length applies with.
                    Button(text["drafts.lengthApply"]) {
                        guard let perMinute = tempo.changed else { return }
                        act { await owner.take(DraftPlaceChange.tempo(place, perMinute, text), of: draft.id) }
                    }
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                    .disabled(tempo.changed == nil)
                    Button(text["common.cancel"]) { self.tempo = nil }
                        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                }
            }
        } else {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                Button(text["drafts.tempoOpen"]) { asked = place }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                    .disabled(asked != nil)
                if unread {
                    Text(text["drafts.refused"]).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// «▶ Как было» and «▶ Как стало» of a place (v1.14 plan item 3), in its card: the place's base as it was taken, its own
/// notes before any step (`ScoreController.hearAsTaken`), and the place as the draft has it now (`hearNow`), each heard once.
struct DraftPlaceHearing: View {
    let score: ScoreController
    let place: DraftViewAnswer.Place
    let text: UIText

    var body: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            hear("drafts.asTaken", "drafts.asTakenHint") { score.hearAsTaken(place) }
            hear("drafts.asNow", "drafts.asNowHint") { score.hearNow(place) }
        }
    }

    private func hear(_ words: String, _ hint: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { Text(text[words]) } icon: { Icon(name: "play", size: CGFloat.ds("icon-s")) }
        }
        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
        .accessibilityHint(text[hint])
    }
}
