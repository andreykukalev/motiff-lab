import Foundation
import SwiftUI
import WebKit

#if DEBUG
/// The way in for the UI tests (`MotiffLabScreens`, the `Screens` scheme), in Debug builds only: `-ml-screens-reset`
/// removes the projects in Documents before the library first reads them, and `-ml-screens-copies <n>` then fills it with
/// n copies of the example piece, each a project file of its own as a player's would be (the speed tests' library of more
/// than 200 pieces, docs/performance.md). Read once per launch.
@MainActor
enum ScreensHook {
    private static var used = false

    static let active = ProcessInfo.processInfo.arguments.contains("-ml-screens")
    /// `-ml-screens-intro`: «Знакомство» offered on a first open (`PieceIntro`); without it the walk never sees it, as it
    /// sees the first hints only in their own journey, so every other journey sees the page as it always did.
    static let intro = ProcessInfo.processInfo.arguments.contains("-ml-screens-intro")

    /// `-ml-screens-spoken`: the notes' elements of VoiceOver (the bars, the phrases, the labels' signs, PolkaPieceNotes)
    /// are there without it, so the walk finds where on the sheet to touch. Asked for by the journeys that touch it.
    static let spoken = ProcessInfo.processInfo.arguments.contains("-ml-screens-spoken")

    /// `-ml-screens-reset`: the library starts empty and the pieces opened last are forgotten with it, or a copy written
    /// under a former name would be reopened at launch (PolkaLibraryRoot forgets them before the library reads them,
    /// Library/ being above this folder).
    static let resets = ProcessInfo.processInfo.arguments.contains("-ml-screens-reset")

    /// Throwaway, for the full run of 1.29: `-ml-screens-finger pen` or `eraser`: a finger writes and erases on the notes where
    /// the stylus does, as the simulator has no stylus. What only a real stylus shows stays for the hand.
    static let finger: String? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-ml-screens-finger"), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }()

    /// `-ml-screens-window <width>x<height>`: the app laid out in that much of its window, from the top left, as in a part of
    /// the screen or on a smaller iPad; nil fills the window.
    static let window: CGSize? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-ml-screens-window"), arguments.indices.contains(index + 1) else { return nil }
        let sides = arguments[index + 1].split(separator: "x").compactMap { Double($0) }
        return sides.count == 2 ? CGSize(width: sides[0], height: sides[1]) : nil
    }()

    static func start(arguments: [String] = ProcessInfo.processInfo.arguments) async {
        guard !used else { return }
        used = true
        if arguments.contains("-ml-screens-reset") {
            for entry in ProjectFiles.list() { try? FileManager.default.removeItem(at: entry.url) }
        }
        if let index = arguments.firstIndex(of: "-ml-screens-copies"), arguments.indices.contains(index + 1),
           let copies = Int(arguments[index + 1]) {
            await fill(copies)
        }
        // Throwaway, for the full run of 1.29: a project file of the repository put into the library as it is.
        if let index = arguments.firstIndex(of: "-ml-screens-file"), arguments.indices.contains(index + 1),
           let file = try? Data(contentsOf: URL(fileURLWithPath: arguments[index + 1])) {
            try? file.write(to: ProjectFiles.newURL(for: "x129"), options: .atomic)
        }
    }

    /// The example piece opened, saved as a project file, closed, and its file written `copies` times in all.
    private static func fill(_ copies: Int) async {
        guard copies > 0, let example = OpenPiece.example,
              case .success(let opened) = await OpenPiece.open(fileName: example.fileName, data: example.data, language: UIText.current.language)
        else { return }
        let id = opened.id
        let first = ProjectFiles.newURL(for: example.title)
        let saved = (try? await ProjectFiles.save(piece: id, to: first)) != nil
        _ = await MusicCore.run { MusicCore.close(piece: id) }
        guard saved, let file = try? Data(contentsOf: first) else { return }
        for _ in 1..<copies { try? file.write(to: ProjectFiles.newURL(for: example.title), options: .atomic) }
    }
}

/// What the UI tests read from the app while they run (Debug builds, `-ml-screens`): the screen shown last and whether
/// it is ready to read, the controllers alive, the score's renders, music-core's longest call and the app's memory (the
/// switch test), and on the score's screen its selection, the Pen and its ink.
@MainActor
enum ScreensProbe {
    /// The screen that showed a piece last: "score", "pdf" or "recording", as its controller or session took the piece.
    static var latest = "library"
    static weak var score: ScoreController? { didSet { latest = "score" } }
    /// The PDF read last: a piece's own, whose screen it is (`latest`), or one read ahead beside its notes (`pdfOverNotes`).
    static weak var pdf: PdfController?
    /// The piece whose PDF stands over its notes now, as its screen says it (`PolkaPdfBeside`); nil while none does. The
    /// notes under it may take the piece after the pages did (a PDF whose notes were just read), and are not what shows.
    static var pdfOverNotes: (@MainActor () -> Int32?)?
    /// The notes' sound as the piece's session says it (`PolkaPieceSession`, which sets this as it is made), ending the
    /// score's line: ` tick=480 loop=1 playing=0 sounds=0-2400 panels=1` (what the player sounds round, `none` with no
    /// place; 0 while the panels round the notes are put away). A closure, so Platform names no type above it.
    static var sound: (@MainActor () -> String)?
    /// A PDF's screen as its session says it (`PolkaPdfSession`), ending its line: ` page=1-2 of=5 panels=1 click=0 bpm=80`
    /// (the pages in view, whether the panels are there, whether the metronome clicks and its beats a minute).
    static var pages: (@MainActor () -> String)?
    /// The recording's screen as its session says it (`PolkaRecordingSession`, which sets this as its screen appears):
    /// the piece, whether its sound is ready for Play, and its state as the UI tests assert it, ` at=19040 length=50000
    /// sel=12000-26000 loop=1 playing=1 tempo=70 wave=1 zoom=0 pause=0 pitch=0/0` (the sound's position, the recording's
    /// length and the segment in milliseconds, `none` without one and `12000-open` before «Досюда»; the milliseconds the
    /// wave drawn close shows, 0 for the whole recording; the pause between laps; the pitch in semitones and cents).
    /// Nil from it once the screen has gone; back on the notes of the same piece, `latest` is "score" again
    /// (`PolkaPieceMaterials.showNotes`).
    struct Recording {
        let piece: Int32
        let ready: Bool
        let state: String
    }

    static var recording: (@MainActor () -> Recording?)? { didSet { latest = "recording" } }

    /// What is on the screen: the PDF over its piece's notes, else the screen that showed a piece last.
    private static var shown: String {
        guard let piece = score?.piece?.id, pdfOverNotes?() == piece else { return latest }
        return "pdf"
    }

    /// One line for the test: `screen=score ready=1 piece=3 live=score:1,roll:1,pdf:0,player:1 renders=2 core=120/0 mem=210`,
    /// then the score's state (`workspace`), the main thread's longest stall and the files served since the last switch
    /// began (`stall=420 served=96/85`, ProbeCounts.loadLine), and last the phases of that switch; before them, what UIKit
    /// shows over the app's views (`over`).
    static func line() -> String {
        let screen = shown
        var ready = false
        var piece: Int32 = 0
        var state = workspace()
        if screen == "recording", let shown = Self.recording?() {
            piece = shown.piece
            ready = shown.ready
            state = shown.state
        } else if screen == "score", let score = Self.score {
            piece = score.piece?.id ?? 0
            ready = score.rendered && score.webView.alpha > 0.99
        } else if screen == "pdf", let pdf = Self.pdf {
            piece = pdf.piece
            ready = pdf.document != nil && pdf.page > 0
            state = pages?() ?? ""
        }
        let counts = ProbeCounts.shared.snapshot()
        let live = ["score", "roll", "pdf", "player"].map { "\($0):\(counts[$0] ?? 0)" }.joined(separator: ",")
        let core = "\(ProbeCounts.shared.takeLongestCall())/\(counts["pending"] ?? 0)"
        let load = ProbeCounts.shared.loadLine()
        return "screen=\(screen) ready=\(ready ? 1 : 0) piece=\(piece) live=\(live) renders=\(counts["renders"] ?? 0) core=\(core) mem=\(footprint())\(state) \(over()) \(load) phases=\(ProbeCounts.shared.phaseLine())"
    }

    /// What UIKit shows over the app's own views, so a miss names who covers a control: `over=none first=none`, or
    /// `over=UIWindow*:PresentationHostingController<AnyView>@UIView,UITextEffectsWindow first=UITextField`. Each window
    /// that presents, by its type (`*` the key one), with the view controllers presented from its root, one over another
    /// (`>`), a popover with the type of the view it points at (`@`); a window after the app's first by its type alone;
    /// and the type of the view that has the keyboard.
    static func over() -> String {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        func name(_ thing: AnyObject) -> String { String(describing: type(of: thing)).replacingOccurrences(of: " ", with: "") }
        var shown: [String] = []
        for (index, window) in windows.enumerated() {
            var chain: [String] = []
            var next = window.rootViewController?.presentedViewController
            while let controller = next {
                let source = controller.popoverPresentationController?.sourceView
                chain.append(name(controller) + (source.map { "@" + name($0) } ?? ""))
                next = controller.presentedViewController
            }
            if chain.isEmpty, index == 0 { continue }
            shown.append(name(window) + (window.isKeyWindow ? "*" : "") + (chain.isEmpty ? "" : ":" + chain.joined(separator: ">")))
        }
        func first(in view: UIView) -> UIView? {
            view.isFirstResponder ? view : view.subviews.lazy.compactMap(first(in:)).first
        }
        let typing = windows.lazy.compactMap { first(in: $0) }.first
        return "over=\(shown.isEmpty ? "none" : shown.joined(separator: ",")) first=\(typing.map(name) ?? "none")"
    }

    /// The score's screen as the UI tests assert it, empty on any other screen: ` sel=480-2400 range=480-2400 focus=0
    /// as=notes mode=select pen=0 ink=0 undo=0 stroke=0/0/0 scroll=0 across=0 key=0 closed=0 ring=none tick=480 loop=1 playing=0
    /// sounds=0-2400 panels=1`.
    /// The selection and what Play takes for it in ticks (`none` without one), Expand and whether it shows the passage as a
    /// roll, the mode, the Pen, the ink's strokes and whether the Pen's history has a step to undo, the pen's gesture
    /// (`stroke`), the page's scroll in points, down (`scroll`) and along the row of pages that turn (`across`), the key
    /// shown in semitones from the written notes, the notes «Сам» has closed (`ClosedNotes.hidden`, v1.18), the first
    /// bars ringed, where the page shows a ring (`ring`), and the sound's one cursor in ticks as the engine reports it, «Повтор», whether it plays, what it sounds and whether the panels are
    /// there (17.12, `sound`; `none` and 0 before a piece's session says them), so a walk checks the state the notes draw,
    /// not only the picture.
    static func workspace() -> String {
        guard shown == "score", let score = Self.score else { return "" }
        func span(_ from: Double?, _ to: Double?) -> String {
            guard let from, let to else { return "none" }
            return "\(Int(from))-\(Int(to))"
        }
        let range = score.focusModel.playRange?.range
        var line = " sel=\(span(score.selectionModel.selection?.onset, score.selectionModel.selection?.end)) range=\(span(range?.lowerBound, range?.upperBound))"
        line += " focus=\(score.focusModel.focused ? 1 : 0) as=\(score.focusModel.asRoll ? "roll" : "notes") mode=\(score.mode.rawValue) pen=\(score.penModel.penOn ? 1 : 0)"
        // The pen's gesture (#939): whether a stroke is being written (`down`, cleared only when its end or cancel reaches
        // the pen), the gesture's state (UIGestureRecognizer.State: 0 possible, 2 changed, 3 ended, 4 cancelled) and its
        // points. A stroke drawn and not kept: `1/2/…` its end never came, `1/0/0` the gesture was reset without its end
        // reaching the pen, `0/…` the end came and the keeping did not follow. `touch`: the stroke's touch, its phase and recognizers.
        let ink = score.ink
        line += " ink=\(score.marksModel.markCount) undo=\(score.penModel.canUndo ? 1 : 0)"
        line += " stroke=\(ink.down ? 1 : 0)/\(ink.gesture.state.rawValue)/\(ink.gesture.samples.count) touch=\(ink.gesture.trackedTouch)"
        let offset = score.webView.scrollView.contentOffset
        line += " scroll=\(Int(offset.y)) across=\(Int(offset.x))"
        line += " key=\(score.keyModel.shown) closed=\(score.closedNotes.hidden.count)"
        // Only what the page answers that it draws: places kept and not seen are none.
        let ringed = (ProbeCounts.shared.snapshot()["rings"] ?? 0) > 0 ? score.ringed.first : nil
        line += " ring=\(span(ringed?.onset, ringed?.end))"
        return line + (Self.sound?() ?? " tick=none loop=0 playing=0 sounds=none panels=0")
    }

    /// The app's own memory in MB, as the system counts it against the app (WebKit's processes not included).
    static func footprint() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint / 1_048_576) : -1
    }
}

/// The app in the part of its window the walk asked for (`ScreensHook.window`); as it is when it asked for none.
struct ScreensWindow: ViewModifier {
    let size: CGSize?

    func body(content: Content) -> some View {
        if let size {
            content
                .frame(width: size.width, height: size.height)
                .clipped()
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
        } else {
            content
        }
    }
}

/// The probe line, hidden over the whole window and read again four times a second. While it shows, the main thread is
/// timed: a wait of `tick` that ends late was held up by the main thread (ProbeCounts.stalled), such as the test's own
/// reads of the screen or a long update; the web views' files are served there too (BundleSchemeHandler).
struct ScreensProbeView: View {
    /// How often the main thread is timed, in milliseconds: shorter stalls do not matter to a switch.
    private static let tick: UInt64 = 100

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            Color.clear
                .frame(width: 2, height: 2)
                .accessibilityElement()
                .accessibilityLabel(ScreensProbe.line())
                .accessibilityIdentifier("ml-screens-probe")
        }
        .allowsHitTesting(false)
        .task {
            while !Task.isCancelled {
                let start = DispatchTime.now().uptimeNanoseconds
                try? await Task.sleep(nanoseconds: Self.tick * 1_000_000)
                let waited = (DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                ProbeCounts.shared.stalled(Int(waited) - Int(Self.tick))
            }
        }
    }
}
#endif
