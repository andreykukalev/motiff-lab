#if DEBUG
import Foundation

/// The walk's fresh library forgets, before the library reads them, what an earlier walk left on the iPad: the
/// pieces opened last, the selections saved, the assistant's consents, model and key, «Отсчёт перед записью», when and how the metronome clicks, how a PDF shows, the musician's
/// observations, the labels' words and the stack of pieces (ScreensHook.resets). Once a launch: the library's root is made again as the account changes.
@MainActor
enum PolkaWalkForgets {
    static let once: Void = {
        guard ScreensHook.resets else { return }
        RecentPieces.save([], ProjectFiles.folder, to: .standard)
        PolkaLibrarySelections.write([])
        for key in [AssistantModelChoice.key, TakeSwitch.countIn.key, TakeSwitch.withSound.key] + MetronomeChoices.keys + AssistantConsent.keys + PdfViewSettings.keys { UserDefaults.standard.removeObject(forKey: key) }
        _ = AssistantModelChoice().forgetKey()
        for name in [ObservationsRecord.fileName, LabelWordsRecord.fileName, LibraryFile.stackName] {
            try? FileManager.default.removeItem(at: ProjectFiles.folder.appendingPathComponent(name))
        }
    }()

    /// The walk's library, before it is read: `-ml-screens-reset` clears it and `-ml-screens-copies` fills it,
    /// `-ml-screens-recording` or `-ml-screens-materials` puts a recording in it, `-ml-screens-pdf-notes` a piece with a PDF,
    /// `-ml-screens-pdf-away` one whose PDF is not here and `-ml-screens-worked` a piece worked at.
    static func seed() async {
        guard ScreensHook.active else { return }
        await ScreensHook.start()
        await RecordingSeed.make(language: UIText.current.language)
        await PdfSeed.makeWithNotes(language: UIText.current.language)
        await PdfSeed.makeAway()
        await WorkedPieceSeed.make(language: UIText.current.language)
    }
}
#endif
