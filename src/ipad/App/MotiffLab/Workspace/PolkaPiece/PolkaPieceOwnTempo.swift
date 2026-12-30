import SwiftUI

/// «Темп пьесы» in the tempo's window (canvas IN-22): the number every share is a share of, where it comes from, and − and + that
/// correct it, a beat at a time; corrected, «вернуть 144» beside it. The share stays, so the tempo that sounds follows.
struct PolkaPieceOwnTempo: View {
    let reading: TempoReading
    let text: UIText
    @StateObject private var edit: PolkaPieceTempoEdit

    init(reading: TempoReading, text: UIText, set: @escaping PolkaPieceTempoEdit.Setting) {
        self.reading = reading
        self.text = text
        _edit = StateObject(wrappedValue: PolkaPieceTempoEdit(set: set))
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                words.fixedSize()
                Spacer(minLength: 0)
                asFound
                number
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                HStack(spacing: PolkaSpace.sm) {
                    words
                    Spacer(minLength: 0)
                    asFound
                }
                number
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                words
                asFound
                number
            }
        }
        .onChange(of: reading) { _, now in edit.arrived(now) }
        .onDisappear(perform: edit.flush)
    }

    private var words: some View {
        PolkaTitleAndDetail(title: text["polkaPiece.pieceTempo"], detail: text[Self.sourceKey(reading, edited: edit.asked)])
            .accessibilityElement(children: .combine)
    }

    /// The number, in the meter's beats; VoiceOver names the note it counts.
    private var number: some View {
        let quarters = edit.asked ?? reading.quarters
        let beats = String(reading.beats(quarters: quarters))
        return PolkaTempo(value: beats, caption: nil, name: text["polkaPiece.pieceTempo"],
                          slower: PolkaAction(title: text["polkaPiece.pieceTempo.less"]) { edit.step(reading, up: false) },
                          faster: PolkaAction(title: text["polkaPiece.pieceTempo.more"]) { edit.step(reading, up: true) },
                          canSlow: reading.pieceStep(from: quarters, up: false) != nil,
                          canSpeed: reading.pieceStep(from: quarters, up: true) != nil,
                          accelerates: true, look: .window(PolkaTempoMeasure.pieceNumber),
                          spoken: text.format("polkaPiece.tempo.spoken", text["polkaPiece.note.one.\(reading.counted.name)"], beats))
    }

    /// «вернуть 144»: the tempo the piece's notes have.
    @ViewBuilder private var asFound: some View {
        if (edit.asked ?? reading.quarters) != reading.piecePerMinute {
            Button(text.format("polkaPiece.pieceTempo.back", String(reading.beats(quarters: reading.piecePerMinute)))) { edit.putBack(reading) }
                .buttonStyle(.polka(.text, place: .panel, sides: PolkaSpace.xs))
                .fixedSize()
        }
    }

    /// Where the tempo comes from, in words.
    static func sourceKey(_ reading: TempoReading, edited: Double? = nil) -> String {
        if let edited, edited != reading.piecePerMinute { return "polkaPiece.pieceTempo.fromPlayer" }
        switch edited == nil ? reading.source : reading.pieceSource {
        case "player": return "polkaPiece.pieceTempo.fromPlayer"
        case "inferred": return "polkaPiece.pieceTempo.inferred"
        case "default": return "polkaPiece.pieceTempo.byDefault"
        default: return reading.isFromPdf ? "polkaPiece.pieceTempo.fromPdf" : "polkaPiece.pieceTempo.fromNotes"
        }
    }
}

/// The piece's tempo as it is being corrected: the number asked is shown at once, and music-core, which engraves the notes
/// again with it, is told once the finger rests, one request after another. Starts tasks.
@MainActor
final class PolkaPieceTempoEdit: ObservableObject {
    /// Tells the score the whole quarters a minute, nil for the piece's own; false where they were refused.
    typealias Setting = @MainActor (Int?) async -> Bool

    /// The quarters a minute asked, until the piece is read with them.
    @Published private(set) var asked: Double?
    private let set: Setting
    private var waiting: Task<Void, Never>?
    private var setting: Task<Void, Never>?
    /// The value `waiting` is to send.
    private var unsent: Double?
    /// The tempo the piece's notes have, sent as none of the musician's.
    private var own: Double?

    init(set: @escaping Setting) {
        self.set = set
    }

    /// A beat more or less than the number shown.
    func step(_ reading: TempoReading, up: Bool) {
        guard let next = reading.pieceStep(from: asked ?? reading.quarters, up: up) else { return }
        ask(Double(next), of: reading)
    }

    func putBack(_ reading: TempoReading) {
        ask(reading.piecePerMinute, of: reading)
        flush()
    }

    private func ask(_ quarters: Double, of reading: TempoReading) {
        // The piece's own number is its own tempo, though a recording's is no whole one (72.4).
        let quarters = reading.beats(quarters: quarters) == reading.beats(quarters: reading.piecePerMinute) ? reading.piecePerMinute : quarters
        asked = quarters
        unsent = quarters
        own = reading.piecePerMinute
        waiting?.cancel()
        waiting = Task { [weak self] in
            try? await Task.sleep(for: .seconds(PolkaBehavior.repeatDelay))
            if !Task.isCancelled { self?.flush() }
        }
    }

    /// Sends what is asked now: the finger rested, or the window goes.
    func flush() {
        waiting?.cancel()
        guard let quarters = unsent else { return }
        unsent = nil
        let sent = quarters == own ? nil : Int(quarters)
        let before = setting
        setting = Task { [set] in
            await before?.value
            if await !set(sent), asked == quarters { asked = nil }
        }
    }

    /// The piece was read again: what was asked and is there is asked no more.
    func arrived(_ reading: TempoReading) {
        if unsent == nil, asked == reading.quarters { asked = nil }
    }
}
