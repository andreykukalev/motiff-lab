import SwiftUI

/// The open strip's one line (kit rules, «Лист на пюпитре»: «одна строка (имя места, такты, такт курсора)»): the
/// place's name as the musician wrote it, what the place is, and where the cursor stands with the page in view.
struct PolkaStripLine: Equatable {
    /// The place's name by hand; nil for a place without one.
    var name: String?
    /// The place: «1–4», a recording's «0:12–0:25»; nil with none chosen.
    var place: String?
    /// The cursor: «курсор 3.1 из 106».
    var cursor: String?
    /// What VoiceOver says of the place and of the cursor where they are numerals on the screen («такты 1–4», «курсор:
    /// такт 3, доля 1»; kit, «Такты числами»); nil: what is shown.
    var placeSpoken: String?
    var cursorSpoken: String?

    /// The line whole, for VoiceOver.
    var spoken: String {
        [name, placeSpoken ?? place, cursorSpoken ?? cursor].compactMap { $0 }.joined(separator: ", ")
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

/// The open strip's way back to the cursor (canvas F-03): the kit's capsule (`size.cue`) in the line's place, with
/// what VoiceOver and a pointer are told beside its words.
struct PolkaStripCue {
    let title: String
    let spoken: String
    var hint = ""
    let perform: () -> Void
}

/// An action of the open strip's right slot (kit rules, «Знак своей фразы» and «Части фразы»; canvas F-01, F-08,
/// F-11): «Выбрать фразу 2», «Разделить здесь» with what it makes under its name, «Продолжить с фразы 4» with «С
/// начала» beside it. A button a touch target high, its sign of 20 before its words.
struct PolkaStripAction {
    enum Look {
        /// `paper` in a `control-border` frame.
        case outline
        /// The one the strip opened for: `brass` in an `edge` frame.
        case main
        /// Words alone, beside the main one.
        case quiet
    }

    enum Symbol {
        case icon(PolkaIconName)
        case sign(PolkaSignName)
    }

    let title: String
    /// What it makes, under its name («станет 5а 20–21 и 5б 22–23»).
    var detail: String?
    /// The same for VoiceOver where the screen writes bars in numerals («станет 5а такты 20–21 и 5б такты 22–23»).
    var detailSpoken: String?
    /// What VoiceOver says where that is more than the words («Выбрать фразу 2, такты 5–8»).
    var spoken: String?
    var symbol: Symbol?
    var look = Look.outline
    let perform: () -> Void
}

/// The whole-piece strip of a piece screen (kit rules, «Лист на пюпитре» and «Весь холст в виде «Лист на пюпитре»»;
/// canvas PS-01…PS-03, R-01, P-01; brief 6.8.4 item 13), the notes' and the recording's alike: thin at rest,
/// `strip-rest` high, with no words and no buttons, only its `track`; a touch opens it upward to `strip`: the same
/// track with its marks larger, over it one line (or the way back to the cursor in its place), the pages in view and
/// the actions of its right slot. It closes by a touch beside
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
    /// The action that stands before the line («К списку» while a label is walked, canvas T-04).
    var leading: PolkaStripAction?
    var pages: PolkaStripPages?
    var cue: PolkaStripCue?
    var actions: [PolkaStripAction] = []
    /// The action that always ends the line, after the pages («Фразы», canvas C-07).
    var last: PolkaStripAction?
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

    /// The line at the left (after `leading`, where there is one), or the way back to the cursor in its place (canvas
    /// F-03); the pages and the actions at the right, a touch target high. In a narrow window or at a large text size
    /// the line gives way first (the right slot is laid out before it), then what an action makes under its name
    /// (VoiceOver keeps it as the value), then the pages' words (the notes' value keeps them); an action's name is
    /// never cut.
    private var row: some View {
        HStack(spacing: PolkaSpace.md) {
            if let leading { button(leading, detailed: true) }
            if let cue {
                capsule(cue)
            } else {
                ViewThatFits(in: .horizontal) {
                    words(line)
                    words(PolkaStripLine(name: nil, place: nil, cursor: line.cursor ?? line.place))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(line.spoken)
            }
            Spacer(minLength: 0)
            ViewThatFits(in: .horizontal) {
                slot(details: true, pageWords: true)
                slot(details: false, pageWords: true)
                slot(details: false, pageWords: false)
            }
            .layoutPriority(1)
        }
        .frame(minHeight: PolkaSize.touchMin)
    }

    /// The right slot: the actions about the phrases, then the pages in view right before the slot's last button
    /// («Фразы»; kit rules, «Лист на пюпитре»: the page's number stands before «Фразы»), with or without what each
    /// action makes and the pages' words.
    private func slot(details: Bool, pageWords: Bool) -> some View {
        HStack(spacing: PolkaSpace.md) {
            ForEach(actions.indices, id: \.self) { button(actions[$0], detailed: details) }
            if let pages { turner(pages, words: pageWords) }
            if let last { button(last, detailed: details) }
        }
    }

    /// An action of the right slot: its sign and its words, never cut (the line beside it gives way).
    private func button(_ action: PolkaStripAction, detailed: Bool) -> some View {
        Button(action: action.perform) {
            HStack(spacing: PolkaSpace.sm) {
                switch action.symbol {
                case .icon(let name)?: PolkaIcon(name, size: PolkaMeasure.stripActionIcon)
                case .sign(let name)?: PolkaSign(name, size: CGSize(width: PolkaMeasure.stripActionIcon, height: PolkaMeasure.stripActionIcon))
                case nil: EmptyView()
                }
                VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                    Text(action.title).polkaText(PolkaType.label).lineLimit(1)
                    if detailed, let detail = action.detail {
                        Text(detail).polkaText(PolkaType.shelfSub).monospacedDigit().lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, PolkaSpace.md)
            .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaStripActionStyle(look: action.look))
        .fixedSize()
        .accessibilityLabel(action.spoken ?? action.title)
        .accessibilityValue(action.detailSpoken ?? action.detail ?? "")
        .help(action.spoken ?? action.title)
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
    private func turner(_ pages: PolkaStripPages, words: Bool) -> some View {
        HStack(spacing: 0) {
            if pages.turns { turn(.left, pages.previous, enabled: pages.hasPrevious) }
            if words {
                Text(pages.words).polkaText(PolkaType.pageNumber).foregroundStyle(PolkaColor.textMuted).monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityIdentifier("ml-page")
            }
            if pages.turns { turn(.right, pages.next, enabled: pages.hasNext) }
        }
    }

    private func turn(_ icon: PolkaIconName, _ action: PolkaAction, enabled: Bool) -> some View {
        Button(action: action.perform) {
            PolkaIcon(icon, size: PolkaMeasure.iconSmall).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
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
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.cueRadius))
        .background(PolkaColor.paper, in: Capsule())
        .overlay { Capsule().strokeBorder(PolkaColor.playhead, lineWidth: PolkaSize.cueBorder) }
        .fixedSize()
        .accessibilityLabel(cue.spoken)
        .accessibilityHint(cue.hint)
        .help(cue.hint.isEmpty ? cue.spoken : cue.hint)
    }
}

/// An action of the strip's right slot in each state: `paper` in a `control-border` frame, `brass` in an `edge` frame
/// for the one the strip opened for, words alone for the quiet one beside it; pressed, `surface-2` (the main one keeps
/// its `brass`, its frame says the press).
struct PolkaStripActionStyle: ButtonStyle {
    let look: PolkaStripAction.Look

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
            configuration.label
                .foregroundStyle(state.enabled ? (look == .main ? PolkaColor.onBrass : PolkaColor.ink) : PolkaColor.nodata)
                .background(fill(state), in: shape)
                .overlay { shape.strokeBorder(border(state), lineWidth: look == .main ? PolkaMeasure.stripActionMainBorder : PolkaMeasure.controlBorderWidth) }
                .contentShape(shape)
                .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.md)
        }
    }

    private func fill(_ state: PolkaControlState) -> Color {
        switch look {
        case .main: PolkaColor.brass
        case .outline: state.pressed ? PolkaColor.surface2 : PolkaColor.paper
        case .quiet: state.pressed ? PolkaColor.surface2 : Color.clear
        }
    }

    private func border(_ state: PolkaControlState) -> Color {
        switch look {
        case .main: state.pressed ? PolkaColor.ink : PolkaColor.edge
        case .outline: PolkaColor.controlBorder
        case .quiet: Color.clear
        }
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
