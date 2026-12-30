import SwiftUI

/// The whole recording over the bar (kit rules, «Карта пьесы» and «Запись: подбор на слух»; canvas ZV-01, ZV-40): the shared PolkaMap with
/// the recording in milliseconds. Its wave thin in the line's place, the bookmarks as pencil brackets, a mark as a flag, the segment as an
/// `edge` line, the frame of what shows and the one red cursor; under the finger it grows and the brackets have their numbers, the wave
/// its times, and the plate says where the wave starts. Led, it moves the wave alone (PolkaRecordingSheet).
struct PolkaRecordingMap: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var sheet: PolkaRecordingSheet
    /// The wave tells where it stands as it is scrolled.
    @ObservedObject var scrolling: PolkaScrollWatch

    init(session: PolkaRecordingSession) {
        self.session = session
        sheet = session.sheet
        scrolling = session.sheet.scrolling
    }

    var body: some View {
        let length = session.player.length
        PolkaMap(length: Double(max(length, 1)), shown: sheet.shown, leading: PolkaMapMeasure.inset, trailing: PolkaMapMeasure.inset,
                 words: words, identifier: "ml-map", lead: { sheet.lead(to: $0.lowerBound) }, step: { sheet.turn(later: $0) }) { track, grown in
            PolkaRecordingMapPicture(track: track, grown: grown, length: length, wave: session.wave, segment: session.wholeSegment, sections: sections)
        } cursor: { track, grown in
            PolkaRecordingFollowing(session: session) { heard in
                PolkaMapCursor(track: track, at: Double(heard), grown: grown)
            }
        }
    }

    private var sections: PolkaMapPicture.What {
        let entries = session.bookmarks.entries
        return PolkaMapPicture.What(sections: Self.sections(entries), hand: true, over: true, flags: entries.filter(\.isMark).map { Double($0.startMs) })
    }

    /// The bookmarks that are segments, with their numbers in the recording's order, the marks counted.
    nonisolated static func sections(_ saved: [RecordingWorkAnswer.Segment]) -> [PolkaMapPicture.Section] {
        saved.enumerated().compactMap { index, segment in
            segment.endMs.map { .init(number: index + 1, name: segment.name ?? "", span: Double(segment.startMs)..<Double($0)) }
        }
    }

    private var words: PolkaMapWords {
        let text = session.text
        let shown = sheet.shown.map { Int($0.lowerBound)..<Int($0.upperBound) }
        let inView = shown.map {
            text.format("polkaRecording.map.inView", SourceLayers.duration($0.lowerBound), SourceLayers.duration($0.upperBound),
                        SourceLayers.duration(session.player.length))
        }
        return PolkaMapWords(name: text["polkaRecording.strip"], value: [inView, session.placeWords?.spoken].compactMap { $0 }.joined(separator: ". "),
                             plate: shown.map { SourceLayers.duration($0.lowerBound) } ?? "")
    }
}

/// What is drawn of a recording on its map and does not move with it. Equal while all of it is, so it is drawn once.
struct PolkaRecordingMapPicture: View, Equatable {
    let track: PolkaMapTrack
    let grown: Bool
    let length: Int
    let wave: RecordingWave?
    let segment: Range<Int>?
    let sections: PolkaMapPicture.What

    var body: some View {
        Canvas { context, _ in draw(in: &context) }
            .overlay { PolkaMapPicture(track: track, grown: grown, what: sections) }
    }

    private func draw(in context: inout GraphicsContext) {
        let line = grown ? PolkaRecordMeasure.mapLineGrown : PolkaRecordMeasure.mapLine
        let high = grown ? PolkaRecordMeasure.mapWaveGrown : PolkaRecordMeasure.mapWave
        if let wave {
            let step = PolkaMeasure.stripWaveStep, width = PolkaMeasure.stripWaveBar
            let look = PolkaRecordingRow.Look(height: high, barStep: step, barWidth: width)
            let bars = PolkaRecordingBarsShape(heights: wave.columns(Int(track.width / step), from: 0, to: length), look: look)
            context.fill(bars.path(in: CGRect(x: track.from, y: line - high / 2, width: track.width, height: high)), with: .color(PolkaColor.controlBorder))
        }
        if let segment {
            let height = grown ? PolkaMapMeasure.place : PolkaMapMeasure.restPlace
            let from = track.x(Double(segment.lowerBound))
            let bar = CGRect(x: from, y: line - height / 2, width: max(track.x(Double(segment.upperBound)) - from, height), height: height)
            context.fill(Path(roundedRect: bar, cornerRadius: height / 2), with: .color(PolkaColor.edge))
        }
        if grown { times(in: &context) }
    }

    /// The round times under the grown wave, from the recording's start.
    private func times(in context: inout GraphicsContext) {
        let row = RecordingWaveRows(length: length, width: Double(track.width), stretch: length, from: 0)
        for moment in row.labels(of: 0) {
            let words = context.resolve(Text(SourceLayers.duration(moment)).font(PolkaType.pageNumber.sized(PolkaMapMeasure.barNumber).fixedFont)
                .foregroundStyle(PolkaColor.textMuted))
            let size = words.measure(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude))
            let x = track.x(Double(moment))
            guard x + size.width <= track.end else { return }
            context.draw(words, at: CGPoint(x: x, y: PolkaMapMeasure.barBase - words.firstBaseline(in: size)), anchor: .topLeading)
        }
    }
}
