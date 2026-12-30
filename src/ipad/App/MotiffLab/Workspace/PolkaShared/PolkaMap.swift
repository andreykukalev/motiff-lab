import SwiftUI

/// What the map says.
struct PolkaMapWords {
    /// Its name for VoiceOver, and what shows, with the place and the cursor.
    let name: String
    let value: String
    /// The plate over the finger: «6–18».
    let plate: String
}

/// The map of the piece over the shelf (kit rules, «Карта пьесы»; canvas NT-07, NT-08), the same for the notes, a PDF and a recording: it
/// knows only how long the piece is and what of it shows (`shown`), in any measure; what is drawn on it is its screen's (`picture`, `cursor`).
/// At rest `strip-rest` high. Under the finger it grows up to `strip` in `motion.map`, over the sheet, which keeps its size and place; over
/// the finger a plate says what shows now. The frame is taken where the finger came down on it and does not jump; touched beside it, it
/// comes there by its middle; the sheet goes with it (`lead`), and nothing else does: not the cursor, the place or the sound. Lifted, it is
/// thin again. It has no buttons and never opens by itself. The pictures are drawn once each: under the finger only the frame moves. For
/// VoiceOver one adjustable element, a step a screen.
struct PolkaMap<Picture: View & Equatable, Cursor: View>: View {
    let length: Double
    /// What of the piece shows; nil while there is nothing to show, and then it takes no touch.
    let shown: Range<Double>?
    let leading: CGFloat
    let trailing: CGFloat
    let words: PolkaMapWords
    let identifier: String
    /// The sheet is to show this stretch.
    let lead: (Range<Double>) -> Void
    /// A screen later or earlier.
    let step: (_ later: Bool) -> Void
    @ViewBuilder let picture: (_ track: PolkaMapTrack, _ grown: Bool) -> Picture
    @ViewBuilder let cursor: (_ track: PolkaMapTrack, _ grown: Bool) -> Cursor

    /// The finger on the map, across it; nil without one, a touch the system took away too.
    @GestureState private var finger: CGFloat?
    /// The frame as the finger holds it, and where it is led.
    @State private var held: (grip: PolkaGrip, window: Range<Double>)?
    @State private var plate = CGFloat.zero
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let grown = finger != nil
        GeometryReader { proxy in
            let across = proxy.size.width
            let track = PolkaMapTrack(length: length, across: across, leading: leading, trailing: trailing)
            Color.clear
                .overlay(alignment: .bottom) { sheet(track, grown: grown).allowsHitTesting(false) }
                .overlay(alignment: .topLeading) {
                    if let finger { over(finger, across: across) }
                }
                .contentShape(PolkaReach(by: .line))
                .gesture(DragGesture(minimumDistance: 0).updating($finger) { drag, finger, _ in finger = drag.location.x })
                .onChange(of: finger) { was, now in led(track, from: was, to: now) }
        }
        .frame(height: PolkaSize.stripRest)
        .allowsHitTesting(shown != nil)
        .animation(still ? nil : .easeInOut(duration: PolkaMotion.map), value: grown)
        .accessibilityElement()
        .accessibilityLabel(words.name)
        .accessibilityValue(words.value)
        .accessibilityAdjustableAction { direction in step(direction == .increment) }
        .accessibilityHidden(shown == nil)
        .accessibilityIdentifier(identifier)
    }

    /// The finger came down, moved or was lifted. Changes `held` and leads the sheet.
    private func led(_ track: PolkaMapTrack, from was: CGFloat?, to now: CGFloat?) {
        guard let now, let shown else {
            held = nil
            return
        }
        let at = track.at(now)
        let grip = held?.grip ?? PolkaGrip(at: at, window: shown, least: track.length(of: PolkaSize.mapFrameMin))
        if was == nil { PolkaSpeed.untilDrawn(PolkaSpeed.tap) }
        let window = grip.window(at: at, width: shown.upperBound - shown.lowerBound, length: length)
        held = (grip, window)
        if was != nil || !grip.inside { lead(window) }
    }

    // MARK: - What is drawn

    private func sheet(_ track: PolkaMapTrack, grown: Bool) -> some View {
        ZStack(alignment: .bottomLeading) {
            PolkaColor.paper
            PolkaMapStill(picture: picture(track, false), height: PolkaSize.stripRest).equatable().opacity(grown ? 0 : 1)
            PolkaMapStill(picture: picture(track, true), height: PolkaSize.strip).equatable().opacity(grown ? 1 : 0)
            cursor(track, grown)
            if let shown { frame(track, grown, shown) }
        }
        .frame(height: grown ? PolkaSize.strip : PolkaSize.stripRest, alignment: .bottom)
        .clipped()
        .overlay(alignment: .top) { PolkaRule(colour: PolkaColor.hair) }
        .background {
            PolkaColor.paper.shadow(color: Color(polka: PolkaShadow.cue.colour).opacity(grown ? 1 : 0),
                                    radius: PolkaMapMeasure.shadowBlur / 2, y: -PolkaMapMeasure.shadowY)
        }
    }

    /// The frame of what shows: under the finger where the finger has it, as wide as what shows now.
    private func frame(_ track: PolkaMapTrack, _ grown: Bool, _ shown: Range<Double>) -> some View {
        let start = held?.window.lowerBound ?? shown.lowerBound
        let window = start..<(start + shown.upperBound - shown.lowerBound)
        let out = PolkaMapMeasure.frameOut
        let left = track.x(window.lowerBound) - out
        let right = max(track.x(window.upperBound) + out, left + 2 * out)
        let shape = RoundedRectangle(cornerRadius: grown ? PolkaMapMeasure.frameRadius : PolkaMapMeasure.restFrameRadius)
        let height = grown ? PolkaMapMeasure.frameHeight : PolkaMapMeasure.restFrameHeight
        let foot = grown ? PolkaSize.strip - PolkaMapMeasure.frameTop - height : PolkaSize.stripRest - PolkaMapMeasure.restFrameTop - height
        return shape.fill(PolkaColor.brass.opacity(PolkaMapMeasure.frameFill))
            .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: grown ? PolkaMapMeasure.frameLine : PolkaMapMeasure.restFrameLine) }
            .frame(width: right - left, height: height)
            .offset(x: left, y: -foot)
    }

    /// The plate over the finger, whole on the screen.
    private func over(_ finger: CGFloat, across: CGFloat) -> some View {
        Text(words.plate).font(PolkaType.label.sized(PolkaMapMeasure.plateText).fixedFont).monospacedDigit().lineLimit(1)
            .foregroundStyle(PolkaColor.paper)
            .padding(.horizontal, PolkaMapMeasure.platePadding)
            .frame(height: PolkaMapMeasure.plateHeight)
            .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaMapMeasure.plateRadius))
            .fixedSize()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { plate = $0 }
            .offset(x: max(min(finger - plate / 2, across - plate - PolkaSpace.sm), PolkaSpace.sm),
                    y: PolkaSize.stripRest - PolkaSize.strip - PolkaMapMeasure.plateGap - PolkaMapMeasure.plateHeight)
            .allowsHitTesting(false)
            .transition(.identity)
    }
}

/// A picture of the map, drawn again only when it is another.
private struct PolkaMapStill<Picture: View & Equatable>: View, Equatable {
    let picture: Picture
    let height: CGFloat

    var body: some View {
        picture.frame(height: height)
    }
}

/// The one red cursor on the map, whole at the piece's ends too.
struct PolkaMapCursor: View {
    let track: PolkaMapTrack
    let at: Double
    let grown: Bool

    var body: some View {
        let top = grown ? PolkaMapMeasure.cursorTop : PolkaMapMeasure.restCursorTop
        let bottom = grown ? PolkaMapMeasure.cursorBottom : PolkaMapMeasure.restCursorBottom
        Capsule().fill(PolkaColor.playhead)
            .frame(width: PolkaMeasure.soundLine, height: bottom - top)
            .offset(x: track.x(at) - PolkaMeasure.soundLine / 2, y: bottom - (grown ? PolkaSize.strip : PolkaSize.stripRest))
    }
}
