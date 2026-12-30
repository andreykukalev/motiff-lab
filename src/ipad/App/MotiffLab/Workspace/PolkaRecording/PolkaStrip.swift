import SwiftUI

/// The open strip's one line (kit rules, «Лист на пюпитре»: «одна строка (имя места, такты, такт курсора)»): the
/// place's name as the musician wrote it, what the place is, and where the cursor stands.
struct PolkaStripLine: Equatable {
    /// The place's name by hand; nil for a place without one.
    var name: String?
    /// The place, «0:12–0:25»; nil with none chosen.
    var place: String?
    /// The cursor's moment of the recording's length.
    var cursor: String?

    /// The line whole, for VoiceOver.
    var spoken: String {
        [name, place, cursor].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The whole strip of a recording's screen (kit rules, «Лист на пюпитре»; canvas R-01; brief 6.8.4 item 13), until the recording
/// takes the piece's map (PolkaMap) with its new screen: thin at rest,
/// `strip-rest` high, with no words and no buttons, only its `track`; a touch opens it upward to `strip`: the same
/// track with its marks larger, over it one line. It closes by a touch beside
/// it (watched without being taken, so that touch still acts: the rows scroll, Play plays) or the kit's time without a
/// touch (PolkaStripModel). The frame lays it over the content's foot
/// (PolkaPieceFrame), so the content keeps its size.
/// For VoiceOver the thin strip is one element that opens it; open, its line and its track, which closes
/// it by the escape. What the track draws and what a touch of it does are the screen's.
struct PolkaStrip<Track: View>: View {
    @ObservedObject var model: PolkaStripModel
    /// VoiceOver's name of the strip, what it holds now, and what a touch of the thin one does.
    let name: String
    let value: String
    let hint: String
    /// VoiceOver's action that closes the open strip.
    let close: String
    let line: PolkaStripLine
    /// VoiceOver's step along the recording: a screen later or earlier.
    let step: (_ later: Bool) -> Void
    @ViewBuilder let track: (_ open: Bool) -> Track
    /// Where the strip is in the window, for the touches beside it.
    @State private var frame = CGRect.zero

    var body: some View {
        let open = model.isOpen
        VStack(spacing: 0) {
            if open { row }
            spoken(track(open), open: open)
        }
        .padding(.horizontal, PolkaSpace.xxl)
        .frame(maxWidth: .infinity)
        .frame(minHeight: open ? PolkaSize.strip : PolkaSize.stripRest)
        .fixedSize(horizontal: false, vertical: true)
        .background(PolkaColor.paper)
        .overlay(alignment: .top) { if open { PolkaRule(colour: PolkaColor.hair) } }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
        .background {
            // E-pupitr-strip-1: a touch beside the open strip closes it and still does what it does.
            TouchesBegan { place, _ in model.touchBegan(beside: !frame.contains(place)) }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: - The track

    /// The track as VoiceOver has it, and the thin one as the button it is: a touch anywhere on it, and `line-catch` over
    /// it, opens the strip.
    @ViewBuilder
    private func spoken(_ track: Track, open: Bool) -> some View {
        let element = track
            .frame(height: open ? nil : PolkaSize.stripRest)
            .frame(minHeight: open ? PolkaSize.strip - PolkaSize.touchMin : nil)
            .accessibilityElement()
            .accessibilityLabel(name)
            .accessibilityValue(value)
            .accessibilityIdentifier("ml-strip")
            .accessibilityAdjustableAction { direction in step(direction == .increment) }
        if open {
            element
                .accessibilityAction(.escape) { model.take(.dismissed) }
                .accessibilityAction(named: close) { model.take(.dismissed) }
        } else {
            element
                .contentShape(PolkaReach(by: .line))
                .onTapGesture { model.take(.touch) }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(hint)
                .accessibilityAction { model.take(.touch) }
                .help(hint)
        }
    }

    // MARK: - The line over the track

    /// The line at the left, a touch target high; in a narrow window or at a large text size the cursor's words alone.
    private var row: some View {
        ViewThatFits(in: .horizontal) {
            words(line)
            words(PolkaStripLine(cursor: line.cursor ?? line.place))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.spoken)
        .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
    }

    private func words(_ line: PolkaStripLine) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.sm) {
            if let name = line.name {
                Text(name).polkaText(PolkaType.handMark).foregroundStyle(PolkaColor.pencil)
            }
            if let place = line.place {
                Text(place).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).monospacedDigit()
            }
            if let cursor = line.cursor {
                Text(cursor).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
            }
        }
        .lineLimit(1)
    }
}
