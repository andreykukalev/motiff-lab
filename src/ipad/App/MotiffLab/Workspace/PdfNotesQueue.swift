import Foundation

/// The PDFs whose notes are to be read, one at a time (canvas L2-09): from the library in the order they were asked for,
/// and one asked for inside its piece next. Each has the iPad's time for it when the app is left. Not kept over a relaunch.
@MainActor
final class PdfNotesQueue {
    private var line: [PdfNotesReading] = []
    private var isReading = false

    /// Puts `reading` into the line and starts it once its turn has come.
    func add(_ reading: PdfNotesReading, ahead: Bool) {
        line.insert(reading, at: ahead ? 0 : line.endIndex)
        startNext()
    }

    /// `reading` waits no more. One that goes on ends by itself.
    func remove(_ reading: PdfNotesReading) {
        line.removeAll { $0 === reading }
    }

    private func startNext() {
        guard !isReading, !line.isEmpty else { return }
        isReading = true
        let reading = line.removeFirst()
        BackgroundTime.run { [self] in
            await reading.read()
            isReading = false
            startNext()
        }
    }
}
