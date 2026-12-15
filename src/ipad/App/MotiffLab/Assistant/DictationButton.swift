import SwiftUI

/// The microphone inside a chat's field (Dictation), with the words for what it is doing. Its line under the field says why it cannot dictate, or that it listens.
struct DictationButton: View {
    @ObservedObject var dictation: Dictation
    let text: UIText
    let draft: String

    var body: some View {
        Button {
            // Speaking, not typing: the keyboard goes, and a press on the field to type stops the dictation (AskInputRow).
            Typing.shared.hide()
            dictation.press(draft: draft)
        } label: {
            Icon(name: "mic")
        }
        .buttonStyle(DSIconItemStyle(on: dictation.flow.listening))
        .disabled(!dictation.flow.pressable)
        .accessibilityLabel(text[dictation.flow.listening ? "dictation.stop" : "dictation.start"])
        .accessibilityHint(DictationButton.line(dictation.flow, text) ?? "")
    }

    /// What the line under the field says: listening, or, once pressed, why the microphone does not dictate; nil otherwise.
    static func line(_ flow: DictationFlow, _ text: UIText) -> String? {
        if case .unavailable = flow.state, !flow.told { return nil }
        switch flow.state {
        case .ready, .starting: return nil
        case .listening: return text["dictation.listening"]
        case .unavailable(.notOnDevice): return text["dictation.notOnDevice"]
        case .unavailable(.denied): return text["dictation.denied"]
        case .unavailable(.restricted): return text["dictation.restricted"]
        case .unavailable(.failed): return text["dictation.failed"]
        }
    }
}
