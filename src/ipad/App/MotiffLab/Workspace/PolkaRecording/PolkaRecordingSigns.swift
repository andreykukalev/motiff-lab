import SwiftUI

/// The signs over the segment (kit rules, «Значки над участком»; canvas ZV-29): the flag that keeps it as a bookmark or takes the bookmark
/// out, and the cross that takes the segment off, and between them the way to listen by one sound, on a plate over the segment's part in its first row. They are away while the segment
/// sounds, until it is touched, and while a finger draws or the bookmark is named. Where no sound
/// starts in the segment the middle is empty and the two others stand where they stood (ZV-15).
struct PolkaRecordingSigns: View {
    @ObservedObject var session: PolkaRecordingSession
    @ObservedObject var bookmarks: PolkaRecordingBookmarks
    let layout: RecordingWaveLayout

    private var shows: Bool {
        !session.sounds.open && session.drawing?.drew != true && bookmarks.naming == nil && (!session.sounding || session.signsCalled) && !session.turns.recording
    }

    var body: some View {
        if shows, let whole = session.wholeSegment {
            let width = PolkaRecordMeasure.signsWidth
            let at = layout.stands(over: whole, width: width, height: PolkaRecordMeasure.signsRise)
            plate(tail: at.middle - at.x, sounds: session.sounds.start(in: whole))
                .frame(width: width, height: PolkaRecordMeasure.signs)
                .offset(x: at.x, y: at.y)
        }
    }

    private func plate(tail: Double, sounds: Bool) -> some View {
        let text = session.text
        let shape = PolkaRecordingPlate(tail: tail)
        let kept = bookmarks.current != nil
        return HStack(spacing: 0) {
            sign(text[kept ? "polkaRecording.bookmark.remove" : "polkaRecording.bookmark.add"], kept ? .save1 : .saveplus, bookmarks.toggle)
                .polkaUnavailable(bookmarks.flagWaits)
                .accessibilityIdentifier("ml-signs-flag")
            if sounds {
                rule
                sign(text["polkaRecording.sound.open"], .soundloop, session.turns.listenByOne)
                    .polkaUnavailable(session.soundWaits)
                    .accessibilityIdentifier("ml-signs-sound")
            } else {
                Color.clear.frame(width: PolkaRecordMeasure.signsZone).accessibilityHidden(true)
            }
            rule
            sign(text["polkaRecording.segment.clear"], .x, session.clearSegment)
                .accessibilityIdentifier("ml-signs-clear")
        }
        .background { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.cue) }
        .overlay { shape.stroke(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth).allowsHitTesting(false) }
        .accessibilityElement(children: .contain)
    }

    private var rule: some View {
        Rectangle().fill(PolkaColor.line).frame(width: PolkaSize.lineWidth, height: PolkaRecordMeasure.signsRule).accessibilityHidden(true)
    }

    private func sign(_ title: String, _ icon: PolkaIconName, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            PolkaIcon(icon, size: PolkaRecordMeasure.iconStep).frame(width: PolkaRecordMeasure.signsZone).frame(maxHeight: .infinity)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRecordMeasure.buttonRadius))
        .accessibilityLabel(title)
        .help(title)
    }
}

/// The signs' plate: round corners, and a small tail down to the segment at `tail` along it.
private struct PolkaRecordingPlate: Shape {
    let tail: Double

    func path(in rect: CGRect) -> Path {
        let radius = PolkaRecordMeasure.buttonRadius, half = PolkaRecordMeasure.signsTail
        let at = min(max(rect.minX + tail, rect.minX + radius + half), rect.maxX - radius - half)
        return Path(roundedRect: rect, cornerRadius: radius).union(Path { path in
            path.move(to: CGPoint(x: at - half, y: rect.maxY))
            path.addLine(to: CGPoint(x: at, y: rect.maxY + half))
            path.addLine(to: CGPoint(x: at + half, y: rect.maxY))
            path.closeSubpath()
        })
    }
}
