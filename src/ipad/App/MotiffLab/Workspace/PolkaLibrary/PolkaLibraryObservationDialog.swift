import SwiftUI

/// An observation written or changed (brief 4.14.9): one field for the musician's words, typed or dictated. The speech
/// is recognised on this iPad alone and only its words are kept (`Dictation`); a microphone that cannot hear says why
/// under the field, and the words can always be typed (E-observations-5). Opened by voice it listens at once. The words
/// are never lost by accident: a touch beside the dialog closes it only while nothing was changed (E-observations-3),
/// words that could not be kept stay in the field (E-observations-4), and those left unsaved as the app ends or a piece
/// opens are here again (E-observations-8).
struct PolkaLibraryObservationDialog: View {
    let writing: PolkaLibraryObservationsModel.Writing
    let text: UIText
    /// The words as they change, for them to outlast the dialog.
    let keep: (String) -> Void
    /// Writes the words and closes the dialog; false when they were not written.
    let save: (String) async -> Bool
    let close: () -> Void

    @State private var words: String
    @State private var saving = false
    @State private var failed = false
    @StateObject private var dictation: Dictation
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var phase

    init(writing: PolkaLibraryObservationsModel.Writing, unsaved: String?, text: UIText, keep: @escaping (String) -> Void,
         save: @escaping (String) async -> Bool, close: @escaping () -> Void) {
        self.writing = writing
        self.text = text
        self.keep = keep
        self.save = save
        self.close = close
        _words = State(initialValue: unsaved ?? Self.first(writing))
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
                if failed { PolkaProblemLine(line: text["polkaLibrary.observations.notSaved"]) }
                PolkaDictationLine(dictation: dictation, text: text)
            }
        } footer: {
            PolkaDialogButtons {
                Button(text["polkaLibrary.cancel"], action: close).buttonStyle(.polka(.normal)).disabled(saving)
                Button(text[isNew ? "polkaLibrary.observations.write" : "polkaLibrary.observations.save"], action: done)
                    .buttonStyle(.polka(.main))
                    .disabled(saving || !OwnObservation.writes(words))
                    .accessibilityIdentifier("ml-observation-save")
            }
        }
        .onAppear(perform: begin)
        .onDisappear { dictation.halt() }
        .onChange(of: phase) { _, now in if now == .background { dictation.halt() } }
        .onChange(of: words) { _, now in
            failed = false
            keep(now)
            // Typed in while it hears: the words stay as typed, not written over by the next ones heard.
            if now != dictation.flow.text { dictation.halt() }
        }
    }

    private var field: some View {
        PolkaLabelledField(label: text["polkaLibrary.observations.field"], focused: focused, opensEmpty: isNew) {
            HStack(alignment: .bottom, spacing: PolkaSpace.sm) {
                TextField("", text: $words, axis: .vertical)
                    // Words of several lines, not one value.
                    .polkaText(PolkaType.body)
                    .lineLimit(2...)
                    .focused($focused)
                    // What is typed after «Записать» would not be in what is saved.
                    .disabled(saving)
                    .accessibilityLabel(text["polkaLibrary.observations.field"])
                    .accessibilityIdentifier("ml-observation-field")
                    .padding(.vertical, PolkaSpace.sm)
                PolkaDictateButton(dictation: dictation, name: text["polkaLibrary.observations.dictate"], text: text) { words }
                    .disabled(saving)
                    .accessibilityIdentifier("ml-observation-dictate")
            }
        }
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
        guard !saving, OwnObservation.writes(words) else { return }
        dictation.halt()
        saving = true
        failed = false
        Task {
            guard await !save(words) else { return }
            saving = false
            failed = true
        }
    }
}
