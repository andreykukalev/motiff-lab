#if DEBUG
import Foundation

/// The walk's fresh library forgets, before the library reads them, what an earlier walk left on the iPad: the
/// pieces opened last, the selections saved, the assistant's consents, model and key, «Отсчёт перед записью», when and how the metronome clicks, how a PDF shows, the musician's
/// observations and the labels' words (ScreensHook.resets). Once a launch: the library's root is made again as the account changes.
@MainActor
enum PolkaWalkForgets {
    static let once: Void = {
        guard ScreensHook.resets else { return }
        RecentPieces.save([], ProjectFiles.folder, to: .standard)
        PolkaLibrarySelections.write([])
        for key in [AssistantModelChoice.key, TakeSwitch.countIn.key, TakeSwitch.withSound.key] + MetronomeChoices.keys + AssistantConsent.keys + PdfViewSettings.keys { UserDefaults.standard.removeObject(forKey: key) }
        _ = AssistantModelChoice().forgetKey()
        for name in [ObservationsRecord.fileName, LabelWordsRecord.fileName] {
            try? FileManager.default.removeItem(at: ProjectFiles.folder.appendingPathComponent(name))
        }
    }()
}
#endif
