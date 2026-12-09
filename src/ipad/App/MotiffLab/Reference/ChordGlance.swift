import SwiftUI

/// One chord at a glance, the app's one small chord card wherever a chord is named (Andrei, 2026-12-09: the same card in
/// the Assistant's answers, in Понять and on the piece map, working without AI): its symbol and name, its step and role in
/// the piece's key when known, its notes, a keyboard, and the chord heard struck together or broken. Everything but the
/// role comes from the Reference's own chord card (music-core's `reference.chord`); the Reference opens it whole.
struct ChordGlance: View {
    /// The chord: its root, its id as reference.chord takes it ("minor", "dominant7") and its role in the key ("i ·
    /// тоника"), nil when the key is not known.
    let chord: ChordCardRequest
    let text: UIText
    @StateObject private var reference = ReferenceController()

    private var root: ReferenceRoot { ReferenceRoot(step: chord.step, alter: chord.alter) }

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            if let card = reference.chords?.chord {
                HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                    Text(card.symbol).dsType(.heading).foregroundStyle(Color.ds("ink"))
                    Text(card.name).dsType(.body).foregroundStyle(Color.ds("ink-2"))
                }
                .accessibilityElement(children: .combine)
                if let role = chord.role {
                    Text(role).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                }
                Text(card.notes.joined(separator: " ")).dsType(.body).foregroundStyle(Color.ds("ink"))
                if let shown = reference.chordShown {
                    MiniKeyboard(sound: shown)
                        .frame(maxWidth: CGFloat.ds("s-12") * 11, alignment: .leading)
                        .accessibilityLabel(text.format("reference.keys", shown.notes.joined(separator: " ")))
                }
                if let position = card.positions.first {
                    HStack(spacing: CGFloat.ds("s-2")) {
                        play(position.block, label: "reference.block", chord: card)
                        play(position.arpeggio, label: "reference.arpeggio", chord: card)
                    }
                }
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .task(id: "\(root.id) \(chord.type)") {
            await reference.loadChord(root, type: chord.type, language: text.language, naming: DeviceSettings.shared["notes.naming"])
        }
        .onDisappear { reference.stop() }
    }

    private func play(_ sound: ReferenceCard.Sound, label: String, chord: ReferenceLookup.Chord) -> some View {
        Button {
            Task { await reference.hearChord(sound) }
        } label: {
            HStack(spacing: CGFloat.ds("s-1")) {
                Icon(name: "play")
                Text(text[label])
            }
        }
        .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
        .frame(minHeight: CGFloat.ds("h-touch"))
        .accessibilityLabel("\(chord.symbol), \(text[label])")
    }
}
