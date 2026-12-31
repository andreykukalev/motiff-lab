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
            let full = said.count > 6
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

    private func probe(_ title: String, _ page: CGSize, clips: Bool, differs: Bool) async throws {
        (InkProbe.clips, InkProbe.differs) = (clips, differs)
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
            report += stacks.prefix(3)
        }
        let on = try XCTUnwrap(view.currentPage)
        let box = view.convert(on.bounds(for: .cropBox), from: on)
        var worst = 0.0
        for stroke in 0..<25 {
            // A scribble of five seconds, 240 points a second, to and fro across the page.
            let points = (0..<1_200).map { index -> InkSample in
                let across = 0.5 + 0.4 * sin(Double(index) / 40), down = 0.05 + 0.03 * Double(stroke) + 0.15 * Double(index) / 1_200
                return InkSample(CGPoint(x: box.minX + across * box.width, y: box.minY + down * box.height), pressure: 0.4 + 0.2 * sin(Double(index) / 15))
            }
            let began = ContinuousClock.now
            session.pdf.ink.live.show(points, style: try XCTUnwrap(session.stylus.writes.liveStyle(at: points[0].point)))
            session.pdf.ink.live.finish()
            session.pdf.ink.ended(points)
            await session.stylus.writes.keepLast()
            worst = max(worst, Double((ContinuousClock.now - began).components.attoseconds) / 1e18 + Double((ContinuousClock.now - began).components.seconds))
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertEqual(session.pdf.strokes.count, 25)
        say("25 strokes, the longest kept in \(worst)")
        try await Task.sleep(for: .seconds(2))
        say("rest")
        for zoom in [1.0, 3.0] {
            if zoom > 1 {
                view.scaleFactor *= zoom
                try await Task.sleep(for: .seconds(2))
                say("zoomed in")
            }
            let began = ContinuousClock.now
            for move in 0..<150 {
                let at = CGPoint(x: 100 + 4 * CGFloat(move), y: 350 + 60 * sin(CGFloat(move) / 10))
                session.stylus.writes.rub([at], reach: 6, lifted: false)
                try await Task.sleep(for: .milliseconds(8))
            }
            session.stylus.writes.rub([], reach: 6, lifted: true)
            await session.stylus.writes.keepLast()
            say("eraser at zoom \(zoom), 150 moves in \(ContinuousClock.now - began), strokes now \(session.pdf.strokes.count)")
            try await Task.sleep(for: .seconds(2))
            say("rest")
        }
    }

    func testTheMainThreadWhileLongStrokesAreRubbedOut() async throws {
        let small = CGSize(width: 595, height: 842), large = CGSize(width: 2_480, height: 3_508)
        try await probe("as it is, A4", small, clips: false, differs: false)
        try await probe("as it is, large", large, clips: false, differs: false)
        try await probe("clipped, A4", small, clips: true, differs: false)
        try await probe("differing, A4", small, clips: false, differs: true)
        try await probe("both, A4", small, clips: true, differs: true)
        print("PROBE-BEGIN\n" + report.joined(separator: "\n") + "\nPROBE-END")
        XCTFail("PROBE " + report.filter { !$0.hasPrefix("AWAY") }.joined(separator: " ## "))
    }
}
