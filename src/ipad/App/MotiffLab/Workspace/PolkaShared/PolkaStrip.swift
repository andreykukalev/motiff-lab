import SwiftUI

/// The open strip's one line (kit rules, «Лист на пюпитре»: «одна строка (имя места, такты, такт курсора)»): the
/// place's name as the musician wrote it, what the place is, and where the cursor stands with the page in view.
struct PolkaStripLine: Equatable {
    /// The place's name by hand; nil for a place without one.
    var name: String?
    /// The place: «такты 1–4», a recording's «0:12–0:25»; nil with none chosen.
    var place: String?
    /// The cursor: «курсор в такте 3 из 106».
    var cursor: String?

    /// The line whole, for VoiceOver.
    var spoken: String {
        [name, place, cursor].compactMap { $0 }.joined(separator: ", ")
    }
}

/// The pages in view in the open strip («стр. 1 из 4»), with the buttons that turn them where the pages turn (kit
/// rules, «Обязательно для реализации»: «кроме смахивания и педали есть видимые кнопки»).
struct PolkaStripPages {
    let words: String
    /// Whether the pages turn, so the buttons stand there: off at an end, never gone, so nothing jumps.
    let turns: Bool
    /// «Предыдущая страница» and «Следующая страница», and whether there is a page on that side.
    let previous: PolkaAction
    let next: PolkaAction
    let hasPrevious: Bool
    let hasNext: Bool
}

/// The open strip's one action (kit rules: «не больше одного действия»): the kit's capsule (`size.cue`), with what
/// VoiceOver and a pointer are told beside its words.
struct PolkaStripCue {
    let title: String
    let spoken: String
    var hint = ""
    let perform: () -> Void
}

/// The whole-piece strip of a piece screen (kit rules, «Лист на пюпитре» and «Весь холст в виде «Лист на пюпитре»»;
/// canvas PS-01…PS-03, R-01, P-01; brief 6.8.4 item 13), the notes' and the recording's alike: thin at rest,
/// `strip-rest` high, with no words and no buttons, only its `track`; a touch opens it upward to `strip`: the same
/// track with its marks larger, over it one line, the pages in view and at most one action. It closes by a touch beside
/// it (watched without being taken, so that touch still acts: the notes scroll, Play plays) or the kit's time without a
/// touch (PolkaStripModel). The frame lays it over the content's foot (PolkaPieceFrame), so the content keeps its size.
/// For VoiceOver the thin strip is one element that opens it; open, its line, its buttons and its track, which closes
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
    var pages: PolkaStripPages?
    var cue: PolkaStripCue?
    /// VoiceOver's step along the piece: a screen later or earlier.
    var step: ((_ later: Bool) -> Void)?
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
            if open {
                TouchesBegan { place in model.take(frame.contains(place) ? .touch : .outside) }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    // MARK: - The track

    /// The track as VoiceOver has it, and the thin one as the button it is: a touch anywhere on it, and a little over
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
            .accessibilityAdjustableAction { direction in step?(direction == .increment) }
        if open {
            element
                .accessibilityAction(.escape) { model.take(.outside) }
                .accessibilityAction(named: close) { model.take(.outside) }
        } else {
            element
                .contentShape(PolkaStripReach())
                .onTapGesture { model.take(.touch) }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(hint)
                .accessibilityAction { model.take(.touch) }
                .help(hint)
        }
    }

    // MARK: - The line over the track

    /// The line at the left, the pages and the one action at the right, a touch target high.
    private var row: some View {
        HStack(spacing: PolkaSpace.md) {
            ViewThatFits(in: .horizontal) {
                words(line)
                words(PolkaStripLine(name: nil, place: nil, cursor: line.cursor ?? line.place))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(line.spoken)
            Spacer(minLength: 0)
            if let pages { turner(pages) }
            if let cue { capsule(cue) }
        }
        .frame(minHeight: PolkaSize.touchMin)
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

    /// The pages in view between the buttons that turn them.
    private func turner(_ pages: PolkaStripPages) -> some View {
        HStack(spacing: 0) {
            if pages.turns { turn(.left, pages.previous, enabled: pages.hasPrevious) }
            Text(pages.words).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .accessibilityIdentifier("ml-page")
            if pages.turns { turn(.right, pages.next, enabled: pages.hasNext) }
        }
    }

    private func turn(_ icon: PolkaIconName, _ action: PolkaAction, enabled: Bool) -> some View {
        Button(action: action.perform) {
            PolkaIcon(icon, size: PolkaMeasure.iconSmall).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.md))
        .disabled(!enabled)
        .accessibilityLabel(action.title)
        .help(action.title)
    }

    /// The kit's capsule (`size.cue`): `paper` in a `playhead` frame, its red mark, the words in `label-cue`. Its
    /// action's name is never cut: the line beside it gives way.
    private func capsule(_ cue: PolkaStripCue) -> some View {
        Button(action: cue.perform) {
            HStack(spacing: PolkaSize.cueGap) {
                RoundedRectangle(cornerRadius: PolkaSize.cueMarkRadius).fill(PolkaColor.playhead)
                    .frame(width: PolkaSize.cueMarkWidth, height: PolkaSize.cueMarkHeight)
                Text(cue.title).polkaText(PolkaType.labelCue).lineLimit(1)
            }
            .padding(.horizontal, PolkaSize.cuePaddingX)
            .frame(minHeight: PolkaSize.cueHeight)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaSize.cueRadius))
        .background(PolkaColor.paper, in: Capsule())
        .overlay { Capsule().strokeBorder(PolkaColor.playhead, lineWidth: PolkaSize.cueBorder) }
        .fixedSize()
        .accessibilityLabel(cue.spoken)
        .accessibilityHint(cue.hint)
        .help(cue.hint.isEmpty ? cue.spoken : cue.hint)
    }
}

/// What a touch of the thin strip reaches: its own height and, over it, what a touch target lacks (the strip is
/// `strip-rest` high, a target `touch-min`): the page's own margin under the last system, never the shelf under it.
private struct PolkaStripReach: Shape {
    func path(in rect: CGRect) -> Path {
        let height = max(rect.height, PolkaSize.touchMin)
        return Path(CGRect(x: rect.minX, y: rect.maxY - height, width: rect.width, height: height))
    }
}
