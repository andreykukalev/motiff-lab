import SwiftUI

/// The recording's wave (kit rules, «Запись: подбор на слух»; canvas ZV-01, ZV-04, ZV-05): the whole recording in rows one under another
/// (`RecordingWaveLayout`), right from under the top bar, in one scroll with its strip always at the right. It scrolls four ways, by a
/// finger on the wave, by the strip, by the map and by itself after the playing sound, and none of them moves the cursor, the segment or
/// the sound. A touch puts the cursor there; a finger along a row draws a segment, or drags the cursor or an edge (PolkaRecordingTouches);
/// two fingers make the wave closer or farther about the moment between them. While the sound plays the row it enters comes to the top,
/// until the musician moves the wave by hand; the next Play sets it going again (PolkaRecordingSheet). Over the segment stand its signs
/// (PolkaRecordingSigns), over one sound its length, and at the wave's foot the plate of one sound (PolkaRecordingSoundViews.swift). Under the wave a
/// line only for what stands in the way of the sound (`PolkaRecordingSession.hint`). Until the recording's length is known (its sound
/// still being opened, or not to be had) there is no wave, only the line.
struct PolkaRecordingWaveView: View {
    @ObservedObject var session: PolkaRecordingSession

    var body: some View {
        VStack(spacing: 0) {
            if session.player.length > 0 {
                PolkaRecordingRows(session: session, sheet: session.sheet)
                    .overlay { PolkaScrollStrip(watch: session.sheet.scrolling) }
                    .overlay(alignment: .bottom) { PolkaRecordingSoundPlate(session: session, sounds: session.sounds) }
            } else {
                Color.clear
            }
            hint
            if session.sound == .missing { PolkaRecordingMissingSound(session: session) }
        }
        .background(PolkaColor.paper)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-wave")
        .task(id: session.player.state == .playing) { await follow() }
    }

    /// While the sound plays: a few times a second the wave is brought to the row it has entered (the player reports no position), and
    /// with each look VoiceOver's words for the sound's place are made true. Ends with the playing.
    private func follow() async {
        while !Task.isCancelled, session.player.state == .playing {
            try? await Task.sleep(for: .seconds(RecordingWaveRows.followEvery))
            guard !Task.isCancelled else { return }
            session.publishChange(forVoiceOver: UIAccessibility.isVoiceOverRunning)
            session.sheet.goes(with: session.player.heard)
        }
    }

    @ViewBuilder private var hint: some View {
        if let hint = session.hint {
            HStack(alignment: .top, spacing: PolkaSpace.sm) {
                PolkaIcon(.info)
                Text(hint).polkaText(PolkaType.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaRecordMeasure.margin)
            .padding(.vertical, PolkaSpace.md)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ml-recording-hint")
        }
    }
}

/// The wave's rows in their scroll, laid out anew for each width, height and scale (`PolkaRecordingSheet.laid`).
private struct PolkaRecordingRows: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var sheet: PolkaRecordingSheet
    /// The two fingers on the wave; nil without them, also as the system takes them away.
    @GestureState private var fingers: Fingers?

    private struct Fingers: Equatable {
        let spread: CGFloat
        let from: CGPoint
    }

    var body: some View {
        GeometryReader { proxy in
            let layout = RecordingWaveLayout(length: session.player.length, across: proxy.size.width, height: proxy.size.height, closer: sheet.closer,
                                             foot: session.sounds.open ? PolkaRecordingSoundPlate.room : 0)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(0..<layout.rows.count, id: \.self) { row in
                        PolkaRecordingRow(session: session, layout: layout, row: row, look: PolkaRecordingRow.Look(layout.rows))
                            .frame(height: PolkaRecordMeasure.waveStep, alignment: .top)
                    }
                }
                .padding(.top, layout.top(of: 0))
                .padding(.leading, layout.margin)
                .frame(width: layout.margin + layout.rows.width, height: layout.content, alignment: .top)
                .modifier(PolkaRecordingTouches(session: session, rows: layout.rows))
                .overlay(alignment: .topLeading) { PolkaRecordingSigns(session: session, bookmarks: session.bookmarks, layout: layout) }
                .overlay(alignment: .topLeading) { PolkaRecordingSoundLabel(session: session, sounds: session.sounds, layout: layout) }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { PolkaRecordingScroll(sheet: sheet).accessibilityHidden(true) }
            }
            .onChange(of: layout, initial: true) { _, now in sheet.laid(now, cursor: session.player.heard) }
            .simultaneousGesture(MagnifyGesture().updating($fingers) { pinch, fingers, _ in
                fingers = Fingers(spread: pinch.magnification, from: pinch.startLocation)
            })
            .onChange(of: fingers) { _, now in
                guard let now else { return sheet.endPinch() }
                // Two fingers zoom: what the first of them began to draw, scrub or move is taken back (E-reccursor-13).
                if session.drawing != nil { session.endDraw(cancelled: true) }
                sheet.pinch(by: now.spread, about: now.from)
            }
        }
    }
}

/// Laid under the rows: tells the sheet the scroll view it is in.
private struct PolkaRecordingScroll: UIViewRepresentable {
    let sheet: PolkaRecordingSheet

    func makeUIView(context: Context) -> Finder { Finder(sheet) }

    func updateUIView(_ finder: Finder, context: Context) {}

    final class Finder: UIView {
        private let sheet: PolkaRecordingSheet

        init(_ sheet: PolkaRecordingSheet) {
            self.sheet = sheet
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            sequence(first: self as UIView) { $0.superview }.lazy.compactMap { $0 as? UIScrollView }.first.map(sheet.watch)
        }
    }
}

/// What shows where the sound is (the wave's line, the map's, the words of a segment whose end is open): drawn anew
/// with each frame while the sound plays, and while it stands once for each change the session counts (`moves`). The
/// player publishes no position, so nothing else on the screen is drawn again as the sound moves. Under the library the screen
/// is disabled (PolkaLibraryRoot) and no frame is drawn, though the sound goes on.
struct PolkaRecordingFollowing<Content: View>: View {
    @ObservedObject var session: PolkaRecordingSession
    @Environment(\.isEnabled) private var enabled
    @ViewBuilder let content: (_ heard: Int) -> Content

    var body: some View {
        TimelineView(.animation(paused: session.player.state != .playing || !enabled)) { frame in
            content(session.heard(at: frame.date))
        }
    }
}
