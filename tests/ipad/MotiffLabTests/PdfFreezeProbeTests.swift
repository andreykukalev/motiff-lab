import Darwin
import PDFKit
import XCTest

@testable import MotiffLab

/// Looks from a thread of its own whether the main thread answers, and where every thread is while it does not.
final class MainWatch: @unchecked Sendable {
    private let lock = NSLock()
    private var said: [String] = []
    private var gaps: [Double] = []
    private var stopped = false
    private var pinged = DispatchTime.now().uptimeNanoseconds
    private var answered = true
    private let frames = UnsafeMutablePointer<UInt>.allocate(capacity: 64 * 48)

    func start() {
        let thread = Thread { [self] in run() }
        thread.stackSize = 1 << 20
        thread.start()
    }

    func stop() {
        lock.lock()
        stopped = true
        lock.unlock()
    }

    func take() -> (gaps: String, stacks: [String]) {
        lock.lock()
        defer {
            (gaps, said) = ([], [])
            lock.unlock()
        }
        let long = gaps.sorted(by: >)
        return ("main away: most \(long.prefix(5).map { String(format: "%.2f", $0) }) s, over 0.1 s \(long.filter { $0 > 0.1 }.count), all \(String(format: "%.1f", long.reduce(0, +))) s", said)
    }

    private func run() {
        var looked = false
        while true {
            usleep(5_000)
            lock.lock()
            let (stop, answered, away) = (self.stopped, self.answered, Double(DispatchTime.now().uptimeNanoseconds - pinged) / 1e9)
            let full = said.count > 2
            lock.unlock()
            if stop { return }
            if answered {
                looked = false
                lock.lock()
                self.answered = false
                pinged = DispatchTime.now().uptimeNanoseconds
                lock.unlock()
                DispatchQueue.main.async { [self] in
                    lock.lock()
                    self.answered = true
                    let gap = Double(DispatchTime.now().uptimeNanoseconds - pinged) / 1e9
                    if gap > 0.02 { gaps.append(gap) }
                    lock.unlock()
                }
            } else if away > 0.3, !looked, !full {
                looked = true
                let stacks = look()
                lock.lock()
                said.append("AWAY \(String(format: "%.2f", away)) s\n\(stacks)")
                lock.unlock()
            } else if away > 40 {
                print("FREEZE of \(away) s\n\(look())")
                fflush(stdout)
                abort()
            }
        }
    }

    private func look() -> String {
        var threads: thread_act_array_t?
        var count: mach_msg_type_number_t = 0
        guard task_threads(mach_task_self_, &threads, &count) == KERN_SUCCESS, let threads else { return "no threads" }
        let me = mach_thread_self()
        var text = ""
        for index in 0..<min(Int(count), 64) where threads[index] != me {
            let base = frames + index * 48
            var depth = 0
            guard thread_suspend(threads[index]) == KERN_SUCCESS else { continue }
            var state = arm_thread_state64_t()
            var size = mach_msg_type_number_t(MemoryLayout<arm_thread_state64_t>.size / 4)
            let got = withUnsafeMutablePointer(to: &state) { pointer in
                pointer.withMemoryRebound(to: natural_t.self, capacity: Int(size)) { thread_get_state(threads[index], 6, $0, &size) }
            }
            if got == KERN_SUCCESS {
                base[0] = UInt(state.__pc)
                base[1] = UInt(state.__lr)
                depth = 2
                var frame = UInt(state.__fp)
                while depth < 48, frame != 0, frame % 8 == 0 {
                    var pair: (UInt, UInt) = (0, 0)
                    var read: vm_size_t = 0
                    let done = withUnsafeMutablePointer(to: &pair) { vm_read_overwrite(mach_task_self_, vm_address_t(frame), 16, vm_address_t(UInt(bitPattern: $0)), &read) }
                    guard done == KERN_SUCCESS, pair.1 != 0, pair.0 > frame else { break }
                    base[depth] = pair.1
                    depth += 1
                    frame = pair.0
                }
            }
            thread_resume(threads[index])
            let names = (0..<depth).map { name(base[$0]) }
            guard index == 0 || names.contains(where: { $0.contains("PDF") || $0.contains("CGContext") || $0.contains("Ink") }) else { continue }
            text += "  thread \(index):\n    " + names.joined(separator: "\n    ") + "\n"
        }
        return text
    }

    private func name(_ address: UInt) -> String {
        var info = Dl_info()
        guard dladdr(UnsafeRawPointer(bitPattern: address), &info) != 0 else { return String(address, radix: 16) }
        let image = info.dli_fname.map { URL(fileURLWithPath: String(cString: $0)).lastPathComponent } ?? "?"
        return image + " " + (info.dli_sname.map { String(cString: $0) } ?? String(address, radix: 16))
    }
}

/// Temporary (not to be merged): how long the main thread is away while long strokes are written on a PDF of photographs and rubbed out.
@MainActor
final class PdfFreezeProbeTests: XCTestCase {
    private var report: [String] = []

    private func photos(_ size: CGSize) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let big = CGSize(width: 2_480, height: 3_508)
        let photo = UIGraphicsImageRenderer(size: big, format: format).image { context in
            UIColor(white: 0.93, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: big))
            UIColor.black.setFill()
            for line in stride(from: 200, to: 3_400, by: 22) { context.fill(CGRect(x: 200, y: line, width: 2_080, height: 3)) }
        }
        let jpeg = UIImage(data: photo.jpegData(compressionQuality: 0.9)!)!
        return UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size)).pdfData { context in
            for _ in 0..<4 {
                context.beginPage()
                jpeg.draw(in: CGRect(origin: .zero, size: size))
            }
        }
    }

    private func probe(_ title: String, _ page: CGSize, strokes: Int, zoom: Double, differs: Bool = false, one: Bool = false) async throws {
        (InkProbe.differs, InkProbe.one) = (differs, one)
        let saved = PenMemory.saved()
        defer { PenMemory.keep(saved) }
        PenMemory.keep(PenState())
        let piece = try await OpenPiece.open(fileName: "Photos.pdf", data: photos(page), language: "ru").get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let session = PolkaPdfSession(piece: piece)
        await session.appeared()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 834, height: 1_194))
        window.windowScene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let view = BarPdfView(frame: CGRect(x: 0, y: 100, width: 834, height: 900))
        window.addSubview(view)
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        view.apply(PageViewSettings.Shown(turning: .pages, size: .page))
        view.document = session.pdf.document
        view.showView(1)
        session.pdf.view = view
        session.pdf.attachTurns(to: view)
        session.pdf.attach(to: view)
        session.pdf.shown(first: 1, last: 1)
        session.stylus.away = false
        try await Task.sleep(for: .seconds(1))
        let watch = MainWatch()
        watch.start()
        defer { watch.stop() }
        func say(_ what: String) {
            let (gaps, stacks) = watch.take()
            report.append("\(title) \(what): \(gaps); \(InkProbe.take())")
            report += stacks.prefix(1)
        }
        let on = try XCTUnwrap(view.currentPage)
        let box = view.convert(on.bounds(for: .cropBox), from: on)
        for stroke in 0..<strokes {
            // A dense scribble of five seconds, 240 points a second, to and fro across the page.
            let points = (0..<1_200).map { index -> InkSample in
                let across = 0.5 + 0.4 * sin(Double(index) / 40), down = 0.25 + 0.01 * Double(stroke) + 0.15 * Double(index) / 1_200
                return InkSample(CGPoint(x: box.minX + across * box.width, y: box.minY + down * box.height), pressure: 0.4 + 0.2 * sin(Double(index) / 15))
            }
            session.pdf.ink.ended(points)
            await session.stylus.writes.keepLast()
            try await Task.sleep(for: .milliseconds(30))
        }
        try await Task.sleep(for: .seconds(1))
        say("\(strokes) strokes, \(memory())")
        if zoom > 1 {
            view.scaleFactor *= zoom
            try await Task.sleep(for: .seconds(2))
            say("zoomed in \(zoom), \(memory())")
        }
        let start = ContinuousClock.now
        var most = 0
        for press in 0..<8 where ContinuousClock.now - start < .seconds(60) {
            let began = ContinuousClock.now
            // Rubbed to and fro over the scribble, a fifth of the page in one frame.
            for move in 0..<40 {
                let from = CGPoint(x: move % 2 == 0 ? 150 : 650, y: 300 + 20 * CGFloat(press % 4) + 5 * CGFloat(move))
                session.stylus.writes.rub([from, CGPoint(x: 400, y: from.y + 2)], reach: 6, lifted: false)
                try await Task.sleep(for: .milliseconds(8))
                most = max(most, footprint())
            }
            let shown = session.pdf.shown(session.pdf.strokes).count
            session.stylus.writes.rub([], reach: 6, lifted: true)
            let lifted = ContinuousClock.now
            await session.stylus.writes.keepLast()
            try await Task.sleep(for: .milliseconds(8))
            say("press \(press): \(shown) pieces, 40 moves in \(lifted - began), kept in \(ContinuousClock.now - lifted), most \(most) MB")
        }
        try await Task.sleep(for: .seconds(3))
        say("rest, \(memory())")
    }

    private func memory() -> String { "\(footprint()) MB" }

    private func footprint() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let got = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        return got == KERN_SUCCESS ? Int(info.phys_footprint >> 20) : -1
    }

    /// The whole app: a PDF of photographs opened from the library beside «Распознать ноты», drawn on, rubbed, left for the library, back.
    func testTheAppItselfDrawnOnAndLeft() async throws {
        InkProbe.opensNotes = true
        defer { InkProbe.opensNotes = false }
        for _ in 0..<100 where InkProbe.library == nil { try await Task.sleep(for: .milliseconds(100)) }
        let library = try XCTUnwrap(InkProbe.library)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let picked = folder.appendingPathComponent("Two Trees probe.pdf")
        try photos(CGSize(width: 595, height: 842)).write(to: picked)
        let watch = MainWatch()
        watch.start()
        defer { watch.stop() }
        func say(_ what: String) {
            let (gaps, stacks) = watch.take()
            print("PROBE-LINE \(what), \(memory()): \(gaps); \(InkProbe.take())")
            stacks.prefix(2).forEach { print("PROBE-STACK \($0)") }
            fflush(stdout)
        }
        await library.open(.success(picked))
        let piece = try XCTUnwrap(library.piece), file = try XCTUnwrap(piece.file)
        try await Task.sleep(for: .seconds(3))
        say("opened")
        for round in 0..<4 {
            let pdf = try XCTUnwrap(ScreensProbe.pdf), view = try XCTUnwrap(pdf.view as? BarPdfView)
            let stylus = try XCTUnwrap(view.pageKeys.steps.keeper as? PdfStylus)
            print("PROBE-LINE round \(round): view \(view.bounds.size), window \(view.window?.bounds.size ?? .zero), scale \(view.scaleFactor), white \(view.white), beside \(view.pair.beside), open \(stylus.writes.penOn)")
            stylus.writes.draw(with: .pencil)
            if round == 2 { view.scaleFactor *= 2.5 }
            try await Task.sleep(for: .milliseconds(500))
            say("round \(round) pencil taken")
            let on = try XCTUnwrap(view.currentPage), box = view.convert(on.bounds(for: .cropBox), from: on)
            for stroke in 0..<10 {
                let points = (0..<1_000).map { index -> InkSample in
                    let across = 0.5 + 0.35 * sin(Double(index) / 40), down = 0.2 + 0.03 * Double(stroke) + 0.15 * Double(index) / 1_000
                    return InkSample(CGPoint(x: box.minX + across * box.width, y: box.minY + down * box.height), pressure: 0.5)
                }
                pdf.ink.hold(true, pencil: true)
                let style = try XCTUnwrap(stylus.writes.liveStyle(at: points[0].point))
                for end in stride(from: 100, through: 1_000, by: 100) {
                    pdf.ink.live.show(Array(points.prefix(end)), style: style)
                    try await Task.sleep(for: .milliseconds(8))
                }
                pdf.ink.live.finish()
                pdf.ink.ended(points)
                pdf.ink.hold(false, pencil: true)
                try await Task.sleep(for: .milliseconds(100))
            }
            say("round \(round) drawn, strokes \(pdf.strokes.count), white \(view.white), scale \(view.scaleFactor)")
            stylus.writes.draw(with: .eraser)
            pdf.ink.hold(true, pencil: true)
            var gone: [InkSample] = []
            for move in 0..<100 {
                let at = CGPoint(x: box.minX + (0.2 + 0.006 * Double(move)) * box.width, y: box.minY + (0.4 + 0.05 * sin(Double(move) / 4)) * box.height)
                gone.append(InkSample(at))
                pdf.ink.rubbed([at], 6, false, gone)
                try await Task.sleep(for: .milliseconds(8))
            }
            if round != 3 {
                pdf.ink.rubbed([], 6, true, gone)
                pdf.ink.hold(false, pencil: true)
            }
            say("round \(round) rubbed, strokes \(pdf.strokes.count), white \(view.white), scale \(view.scaleFactor)")
            InkProbe.leave(piece)
            try await Task.sleep(for: .seconds(4))
            say("round \(round) left for the library")
            await library.openProject(file)
            try await Task.sleep(for: .seconds(2))
            say("round \(round) back, strokes \(ScreensProbe.pdf?.strokes.count ?? -1)")
        }
        await library.closeOpen()
        try? FileManager.default.removeItem(at: file)
        XCTFail("PROBE is over")
    }
}
