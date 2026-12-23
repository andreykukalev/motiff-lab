import SwiftUI

// Words spoken into a field: the library's observation (B-155) and a question to the assistant (B-24). The speech is
// recognised on this iPad alone (`Dictation`); the field, what it holds and when the dictation stops are its owner's.

/// The microphone at a field's end: a press listens, the next one stops.
struct PolkaDictateButton: View {
    @ObservedObject var dictation: Dictation
    /// What the button is called while it does not listen.
    let name: String
    let text: UIText
    /// What the field holds: the words heard go after it.
    let draft: () -> String

    var body: some View {
        let hears = dictation.flow.listening
        let name = hears ? text["polkaPiece.dictation.stop"] : self.name
        Button { dictation.press(draft: draft()) } label: {
            PolkaIcon(.mic)
                .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                .background(hears ? PolkaColor.surfaceSelected : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                .polkaOnSelected(hears)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .disabled(!dictation.flow.pressable)
        .polkaSelected(hears)
        .accessibilityLabel(name)
        .help(name)
    }
}

/// Under the field: that it hears now, or why it cannot, with the way to the iPad's settings for a microphone that is
/// not allowed.
struct PolkaDictationLine: View {
    @ObservedObject var dictation: Dictation
    let text: UIText
    @Environment(\.openURL) private var openURL

    var body: some View {
        if dictation.flow.listening {
            Text(text["polkaPiece.dictation.listening"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
        } else if dictation.flow.told, case .unavailable(let problem) = dictation.flow.state {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                PolkaProblemLine(line: text[Self.words(of: problem)])
                if problem == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                    Button(text["polkaPiece.takes.openSettings"]) { openURL(settings) }
                        .buttonStyle(.polka(.normal, place: .panel))
                }
            }
        }
    }

    /// The words of what keeps the microphone from hearing.
    static func words(of problem: DictationFlow.Problem) -> String {
        switch problem {
        case .notOnDevice: "polkaPiece.dictation.notOnDevice"
        case .denied: "polkaPiece.dictation.denied"
        case .restricted: "polkaPiece.dictation.restricted"
        case .failed: "polkaPiece.dictation.failed"
        }
    }
}

/// What did not work, in `danger` with its sign (canvas B-157), said aloud as it comes.
struct PolkaProblemLine: View {
    let line: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            PolkaIcon(.info, size: PolkaMeasure.iconSmall)
            Text(line).polkaText(PolkaType.caption).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(PolkaColor.danger)
        .accessibilityElement(children: .combine)
        .onAppear { UIAccessibility.post(notification: .announcement, argument: line) }
    }
}
