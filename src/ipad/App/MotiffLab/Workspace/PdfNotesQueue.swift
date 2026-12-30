import Foundation

/// What waits in the queue for its turn to be read.
@MainActor
protocol PdfNotesTurn: AnyObject {
    /// Ends when the reading does, whatever came of it.
    func read() async
}

/// The PDFs whose notes are to be read, one at a time (canvas L2-09): from the library in the order they were asked for,
/// and one asked for inside its piece next. Each has the iPad's time for it when the app is left. Not kept over a relaunch,
/// nor once the library that owns it has gone (the app in another language).
@MainActor
final class PdfNotesQueue {
    private var line: [any PdfNotesTurn] = []
    /// What is read now, and which run of the queue that is.
    private var current: (any PdfNotesTurn)?
    private var run = 0

    /// Puts `reading` into the line and starts it once its turn has come.
    func add(_ reading: any PdfNotesTurn, ahead: Bool) {
        line.insert(reading, at: ahead ? 0 : line.endIndex)
        startNext()
    }

    /// `reading` waits no more. One that is being read gives way to the next at once: what it still waits for, a PDF on its
    /// way from the cloud, may take long.
    func remove(_ reading: any PdfNotesTurn) {
        line.removeAll { $0 === reading }
        guard current === reading else { return }
        current = nil
        startNext()
    }

    private func startNext() {
        guard current == nil, !line.isEmpty else { return }
        let reading = line.removeFirst()
        run += 1
        let mine = run
        current = reading
        BackgroundTime.run { [weak self] in
            guard self?.isOn(mine) == true else { return }
            await reading.read()
            self?.ended(mine)
        }
    }

    private func isOn(_ mine: Int) -> Bool { current != nil && run == mine }

    private func ended(_ mine: Int) {
        guard isOn(mine) else { return }
        current = nil
        startNext()
    }
}
