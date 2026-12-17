import SwiftUI

/// «Свой темп», opened by «Ввести свой» of «Скорость» (brief 4.4.5, the owner's answer 2 of 7.22; the canvas draws only
/// the button, B-65): a dialog over the piece screen with one number field, the tempo to play at in the piece's beat.
/// Over the field, the beat and the tempos the pace reaches; beside it, the percent of the piece's tempo the typed one
/// is, or the bound it passed (OwnTempo); under it, where the piece counts half notes (2/2, 3/2), the typed quarters in
/// halves (Andrei, 2026-12-17). VoiceOver hears both as they change. The action sets the pace and closes, and
/// waits for a tempo the pace takes; «Отмена», a touch outside and VoiceOver's escape close it. The field takes the
/// keyboard only when touched, and it is the ordinary keyboard on its digits, docked: iPadOS 26 shows the number pad as a
/// popover at its field whose dismiss region swallows the first touch on the dialog's buttons (the owner's choice,
/// 2026-12-17).
struct PolkaOwnTempo: View {
    let reading: TempoReading
    let text: UIText
    let set: (Int) -> Void
    let close: () -> Void
    @State private var typed = ""
    @FocusState private var focused: Bool

    private var own: OwnTempo { reading.ownTempo(typed) }

    var body: some View {
        let field = text["polkaPiece.own.field"]
        PolkaLibraryDialog(title: text["polkaPiece.own"], width: PolkaMeasure.dialogNarrowWidth, close: close) {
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
                        .polkaLibraryField(focused: focused)
                    Text(beside).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if !under.isEmpty {
                    Text(under).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).monospacedDigit()
                }
            }
        } footer: {
            PolkaLibraryDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal))
                Button(text["polkaPiece.own.set"], action: done).buttonStyle(.polka(.main))
                    .disabled(pace == nil)
            }
        }
        .onChange(of: typed) { _, now in
            let digits = TypedTempo.digits(now)
            if digits != now { typed = digits }
        }
        .onChange(of: announced) { _, now in
            if !now.isEmpty { UIAccessibility.post(notification: .announcement, argument: now) }
        }
    }

    /// The beat the tempo is typed in and the tempos the pace reaches, in words.
    private var reach: String {
        let pace = TempoReading.percentRange
        let heard = reading.heardRange
        return text.format(reading.dotted ? "polkaPiece.own.dottedQuarters" : "polkaPiece.own.quarters",
                           String(pace.lowerBound), String(pace.upperBound), String(heard.lowerBound), String(heard.upperBound))
    }

    /// What the typed tempo comes to, beside the field: its percent, or the bound it passed; nothing before a number.
    private var beside: String {
        switch own {
        case .none: ""
        case .pace(let percent): text.format("polkaPiece.own.is", String(percent))
        case .tooSlow(let least): text.format("polkaPiece.own.tooSlow", String(least))
        case .tooFast(let most): text.format("polkaPiece.own.tooFast", String(most))
        }
    }

    /// Under the field, where the piece counts half notes: the typed quarters in halves; nothing before a number.
    private var under: String {
        reading.halves(typed).map { text.count("polkaPiece.own.halves", $0) } ?? ""
    }

    /// What VoiceOver hears as the typed tempo changes: the line beside the field, then the one under it.
    private var announced: String {
        [beside, under].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private var pace: Int? {
        guard case .pace(let percent) = own else { return nil }
        return percent
    }

    private func done() {
        guard let pace else { return }
        close()
        set(pace)
    }
}
