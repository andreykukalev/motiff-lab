import SwiftUI

/// The two tempos the speed's popover asks for (brief 4.4.5; canvas B-65), each a dialog over the piece screen with one
/// number field: «Свой темп» of «Ввести свой», the tempo to play at in the meter's beats, which becomes the pace
/// (OwnTempo), and «Темп пьесы» of «Изменить», the tempo 100 % stands for, in the note the piece's own is written in
/// (`TempoReading.printed`), kept in the piece's file; one the player set can be let go for the notes' own.
struct PolkaTempoDialog: View {
    enum Asked {
        case own, piece
    }

    let asked: Asked
    let reading: TempoReading
    let session: PolkaPieceSession
    let close: () -> Void

    private var text: UIText { session.text }

    var body: some View {
        switch asked {
        case .own:
            PolkaTempoField(title: text["polkaPiece.own"], reach: Self.ownReach(reading, text), action: text["polkaPiece.own.set"], text: text,
                            read: { Self.own(reading.ownTempo($0), text) }, set: { session.player.tempo.percent = $0 }, close: close)
        case .piece:
            PolkaTempoField(title: text["polkaPiece.pieceTempo"], reach: Self.pieceReach(reading, text), action: text["polkaPiece.pieceTempo.set"],
                            text: text, read: { Self.piece($0, reading, text) }, set: setPiece,
                            other: reading.player == nil ? nil : PolkaAction(title: text["polkaPiece.pieceTempo.asRead"]) { setPiece(nil) },
                            close: close)
        }
    }

    private func setPiece(_ quarters: Int?) {
        Task { await session.score.setPieceTempo(quarters) }
    }

    /// The beat the own tempo is typed in and the tempos the pace reaches, in words.
    static func ownReach(_ reading: TempoReading, _ text: UIText) -> String {
        let pace = TempoReading.percentRange
        let heard = reading.heardRange
        return text.format("polkaPiece.own.reach", text["polkaPiece.note.\(reading.counted.name)"],
                           String(pace.lowerBound), String(pace.upperBound), String(heard.lowerBound), String(heard.upperBound))
    }

    /// The note the piece's tempo is typed in and the tempos it can have, in words.
    static func pieceReach(_ reading: TempoReading, _ text: UIText) -> String {
        let range = reading.setRange
        return text.format("polkaPiece.pieceTempo.reach", text["polkaPiece.note.\(reading.printed.name)"],
                           String(range.lowerBound), String(range.upperBound))
    }

    /// What the own tempo typed comes to: its percent, or the bound it passed; nothing before a number.
    static func own(_ typed: OwnTempo, _ text: UIText) -> (said: String, value: Int?) {
        switch typed {
        case .none: ("", nil)
        case .pace(let percent): (text.format("polkaPiece.own.is", String(percent)), percent)
        case .tooSlow(let least): (text.format("polkaPiece.own.tooSlow", String(least)), nil)
        case .tooFast(let most): (text.format("polkaPiece.own.tooFast", String(most)), nil)
        }
    }

    /// What the piece's tempo typed comes to: quarter notes a minute as music-core keeps them, or the bound it passed.
    static func piece(_ typed: String, _ reading: TempoReading, _ text: UIText) -> (said: String, value: Int?) {
        guard let beats = TypedTempo.beats(typed) else { return ("", nil) }
        let range = reading.setRange
        if beats < range.lowerBound { return own(.tooSlow(least: range.lowerBound), text) }
        if beats > range.upperBound { return own(.tooFast(most: range.upperBound), text) }
        return ("", reading.quarterNotes(beats))
    }
}

/// A dialog with one field for a tempo: over it what it is counted in and how far it goes (`reach`), beside it what the
/// typed one comes to (`read`), which VoiceOver hears as it changes. The action takes the value and closes, and waits
/// for a tempo that can be taken; «Отмена», a touch outside and VoiceOver's escape close it. The field takes the keyboard
/// only when touched, and it is the ordinary keyboard on its digits, docked: iPadOS 26 shows the number pad as a popover
/// at its field whose dismiss region swallows the first touch on the dialog's buttons (the owner's choice, 2026-12-17).
private struct PolkaTempoField: View {
    let title: String
    let reach: String
    let action: String
    let text: UIText
    /// What the typed text comes to: words beside the field, and the value the action takes, nil while there is none.
    let read: (String) -> (said: String, value: Int?)
    let set: (Int) -> Void
    /// Another way out beside «Отмена» («Как в нотах»); it closes the dialog too.
    var other: PolkaAction?
    let close: () -> Void
    @State private var typed = ""
    @FocusState private var focused: Bool

    var body: some View {
        let field = text["polkaPiece.own.field"]
        let now = read(typed)
        PolkaDialog(title: title, width: PolkaMeasure.dialogNarrowWidth, close: close) {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                Text(reach).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: PolkaSpace.md) {
                    TextField(field, text: $typed)
                        .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                        .keyboardType(.numbersAndPunctuation)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit(done)
                        .accessibilityLabel(field)
                        .padding(.horizontal, PolkaSpace.md)
                        .polkaField(focused: focused)
                    Text(now.said).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } footer: {
            PolkaDialogButtons {
                if let other {
                    Button(other.title) {
                        close()
                        other.perform()
                    }
                    .buttonStyle(.polka(.normal))
                }
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(action, action: done).buttonStyle(.polka(.main))
                    .disabled(now.value == nil)
            }
        }
        .onChange(of: typed) { _, now in
            let digits = TypedTempo.digits(now)
            if digits != now { typed = digits }
        }
        .onChange(of: now.said) { _, now in
            if !now.isEmpty { UIAccessibility.post(notification: .announcement, argument: now) }
        }
    }

    private func done() {
        guard let value = read(typed).value else { return }
        close()
        set(value)
    }
}
