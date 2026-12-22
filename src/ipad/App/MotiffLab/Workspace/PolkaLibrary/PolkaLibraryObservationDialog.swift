import SwiftUI

/// An observation written or changed (brief 4.14.9): one field for the musician's words, typed or dictated. The speech
/// is recognised on this iPad alone and only its words are kept (`Dictation`); a microphone that cannot hear says why
/// under the field, and the words can always be typed (E-observations-5). Opened by voice it listens at once. The words are never lost by
/// accident: a touch beside the dialog closes it only while nothing was changed (E-observations-3), and words that
/// could not be kept stay in the field (E-observations-4).
struct PolkaLibraryObservationDialog: View {
    let writing: PolkaLibraryObservationsModel.Writing
    let text: UIText
    /// Writes the words and closes the dialog; false when they were not written.
    let save: (String) async -> Bool
    let close: () -> Void

    @State private var words: String
    @State private var saving = false
    @State private var failed = false
    @StateObject private var dictation: Dictation
    @FocusState private var focused: Bool
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase

    init(writing: PolkaLibraryObservationsModel.Writing, text: UIText, save: @escaping (String) async -> Bool, close: @escaping () -> Void) {
        self.writing = writing
        self.text = text
        self.save = save
        self.close = close
        _words = State(initialValue: Self.first(writing))
        _dictation = StateObject(wrappedValue: Dictation(language: text.language))
    }

    /// The words the field opens with.
    private static func first(_ writing: PolkaLibraryObservationsModel.Writing) -> String {
        if case .edit(let observation) = writing { observation.text } else { "" }
    }

    private var isNew: Bool {
        if case .new = writing { true } else { false }
    }

    var body: some View {
        PolkaDialog(title: text[isNew ? "polkaLibrary.observations.new" : "polkaLibrary.observations.edit.title"],
                    width: PolkaMeasure.dialogNarrowWidth, close: leave) {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                field
                if failed { line("polkaLibrary.observations.notSaved") }
                hearing
            }
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal)).disabled(saving)
                Button(text[isNew ? "polkaLibrary.observations.write" : "polkaLibrary.observations.save"], action: done)
                    .buttonStyle(.polka(.main))
                    .disabled(saving || !PolkaLibraryObservationsModel.writes(words))
                    .accessibilityIdentifier("ml-observation-save")
            }
        }
        .onAppear(perform: begin)
        .onDisappear { dictation.halt() }
        .onChange(of: phase) { _, now in if now == .background { dictation.halt() } }
        .onChange(of: words) { _, now in
            failed = false
            // Typed in while it hears: the words stay as typed, not written over by the next ones heard.
            if now != dictation.flow.text { dictation.halt() }
        }
        .onChange(of: dictation.flow.told) { _, told in
            guard told, let key = problem else { return }
            UIAccessibility.post(notification: .announcement, argument: text[key])
        }
    }

    private var field: some View {
        let hears = dictation.flow.listening
        let name = text[hears ? "polkaLibrary.observations.voice.stop" : "polkaLibrary.observations.dictate"]
        return HStack(alignment: .bottom, spacing: PolkaSpace.sm) {
            TextField(text["polkaLibrary.observations.field"], text: $words, axis: .vertical)
                .polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                .lineLimit(2...)
                .focused($focused)
                .accessibilityLabel(text["polkaLibrary.observations.field"])
                .accessibilityIdentifier("ml-observation-field")
                .padding(.vertical, PolkaSpace.sm)
            Button { dictation.press(draft: words) } label: {
                PolkaIcon(.mic)
                    .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
                    .background(hears ? PolkaColor.surfaceSelected : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.md))
                    .polkaOnSelected(hears)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .disabled(!dictation.flow.pressable || saving)
            .polkaSelected(hears)
            .accessibilityLabel(name)
            .help(name)
            .accessibilityIdentifier("ml-observation-dictate")
        }
        .padding(.leading, PolkaSpace.md)
        .polkaField(focused: focused)
    }

    /// Under the field: that it hears now, or why it cannot, with the way to the iPad's settings for a microphone that
    /// is not allowed.
    @ViewBuilder private var hearing: some View {
        if dictation.flow.listening {
            line("polkaLibrary.observations.listening")
        } else if dictation.flow.told, let problem {
            line(problem)
            if dictation.flow.state == .unavailable(.denied), let settings = URL(string: UIApplication.openSettingsURLString) {
                Button(text["polkaPiece.takes.openSettings"]) { openURL(settings) }
                    .buttonStyle(.polka(.normal, place: .panel))
            }
        }
    }

    /// The words of what keeps the microphone from hearing; nil while nothing does.
    private var problem: String? {
        guard case .unavailable(let problem) = dictation.flow.state else { return nil }
        return Self.words(of: problem)
    }

    static func words(of problem: DictationFlow.Problem) -> String {
        switch problem {
        case .notOnDevice: "polkaLibrary.observations.voice.notOnDevice"
        case .denied: "polkaLibrary.observations.voice.denied"
        case .restricted: "polkaLibrary.observations.voice.restricted"
        case .failed: "polkaLibrary.observations.voice.failed"
        }
    }

    private func line(_ key: String) -> some View {
        Text(text[key]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.text2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func begin() {
        let field = $words
        dictation.write = { field.wrappedValue = $0 }
        if writing == .new(byVoice: true) { dictation.press(draft: words) } else { focused = true }
    }

    /// A touch beside the dialog, or VoiceOver's escape.
    private func leave() { // E-observations-3
        if !saving, words == Self.first(writing) { close() }
    }

    private func done() {
        guard !saving, PolkaLibraryObservationsModel.writes(words) else { return }
        dictation.halt()
        saving = true
        Task {
            guard await !save(words) else { return }
            saving = false
            failed = true
            UIAccessibility.post(notification: .announcement, argument: text["polkaLibrary.observations.notSaved"])
        }
    }
}
