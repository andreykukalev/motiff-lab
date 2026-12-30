import SwiftUI

/// An icon alone on the shelf (kit rules, «Лист на пюпитре»: no words under the icons, targets `size.reach`): an icon of
/// 26 in a target of 64, `ink` on the light shelf, pressed `surface-2`. `selected` is on (the sound while it plays, the
/// repeat, the metronome, an open panel, the recording's open end): filled `band` in an `edge` frame, read by VoiceOver as selected.
/// `dimmed`, it has nothing to do now but still takes a press, which says why («Повтор» with no place): in `control-border`,
/// not in what cannot act's `nodata` (kit rules, PD-20);
/// with `unavailable` it cannot act and says why. Its name is VoiceOver's and the pointer's hover hint, unless
/// `pointerHint` gives the pointer other words («+1 перед местом», where the name says «такт») or none ("": «Отсюда»
/// and «Досюда» are words for VoiceOver alone; kit, «Такты числами»); `hint` says what a press does now. `size` and
/// `iconSize` are another target's and icon's (the edge's, 52×64; «Отсюда» and «Досюда», an icon of 28 in the shelf's
/// target of 64, kit «Запись: отрезок, курсор, скорость»). `quiet`, its icon is `text-muted` until it is selected (the
/// edge's); not `saysSelected`, its look alone tells that it is on (the sound, whose name changes with it).
struct PolkaShelfIconButton: View {
    let icon: PolkaIconName
    let title: String
    var hint = ""
    var selected = false
    var dimmed = false
    var unavailable: String?
    var pointerHint: String?
    var size = CGSize(width: PolkaSize.reach, height: PolkaSize.reach)
    var iconSize = PolkaMeasure.iconShelf
    var quiet = false
    var saysSelected = true
    let action: () -> Void

    var body: some View {
        let hover = pointerHint ?? title
        let button = Button(action: action) {
            if quiet, !selected, unavailable == nil {
                PolkaIcon(icon, size: iconSize).foregroundStyle(PolkaColor.textMuted)
            } else {
                PolkaIcon(icon, size: iconSize)
            }
        }
        .buttonStyle(PolkaShelfIconStyle(selected: selected, dimmed: dimmed ? PolkaColor.controlBorder : nil, size: size))
        .polkaUnavailable(unavailable, hint: hint)
        .accessibilityLabel(title)
        .polkaSelected(selected && saysSelected)
        if hover.isEmpty { button } else { button.help(hover) }
    }
}

/// The icon button's colours in each state.
struct PolkaShelfIconStyle: PolkaPressable {
    let selected: Bool
    /// The colour of one with nothing to do now; nil for one that has.
    var dimmed: Color?
    var size = CGSize(width: PolkaSize.reach, height: PolkaSize.reach)
    /// How narrow it goes where its row has not the room (an arrow beside the place); nil: always `size`.
    var least: CGFloat?

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        Self.look(selected: selected, dimmed: dimmed, state: state, size: size, least: least) { label }
    }

    static func look<Label: View>(selected: Bool, dimmed: Color? = nil, state: PolkaControlState,
                                  size: CGSize = CGSize(width: PolkaSize.reach, height: PolkaSize.reach), least: CGFloat? = nil,
                                  @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        let quiet = state.enabled ? dimmed : PolkaColor.nodata
        let lit = selected && quiet == nil
        return label()
            .foregroundStyle(quiet ?? PolkaColor.ink)
            .frame(minWidth: least ?? size.width, idealWidth: size.width, maxWidth: size.width)
            .frame(height: size.height)
            .background(lit ? PolkaColor.band : state.pressed ? PolkaColor.surface2 : Color.clear, in: shape)
            .overlay { shape.strokeBorder(lit ? PolkaColor.edge : Color.clear, lineWidth: PolkaMeasure.placeEdge) }
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.xl)
    }
}

/// The round Play of a dialog (canvas B-152, «Звук из видео»; on the shelf the sound is a target like the others,
/// PolkaShelfIconButton): a circle of `play-circle`, an `ink` outline with the play icon while the sound stands, filled brass with the pause icon in `on-brass` while it plays. It cannot act in `nodata` with a `hair` ring,
/// as the kit's «Недоступное» says for any control; while the finger is on it, it takes `surface-2`, playing
/// `state.play-pressed` («Нажатие и включение»).
struct PolkaPlayButton: View {
    let playing: Bool
    /// What it does now, the caller's words: «Слушать место», «Пауза».
    let title: String
    var unavailable: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PolkaIcon(playing ? .pause : .play, size: PolkaMeasure.iconShelf)
        }
        .buttonStyle(PolkaPlayStyle(playing: playing))
        .polkaUnavailable(unavailable)
        .help(title)
        .accessibilityLabel(title)
    }
}

struct PolkaPlayStyle: PolkaPressable {
    let playing: Bool

    func face(_ label: Configuration.Label, _ state: PolkaControlState) -> some View {
        Self.look(playing: playing, state: state) { label }
    }

    static func look<Label: View>(playing: Bool, state: PolkaControlState, @ViewBuilder label: () -> Label) -> some View {
        let sounding = playing && state.enabled
        let pressed = sounding ? PolkaColor.statePlayPressed : PolkaColor.surface2
        let fill = state.pressed && state.enabled ? pressed : sounding ? PolkaColor.brass : Color.clear
        let ring = !state.enabled ? PolkaColor.hair : sounding ? Color.clear : PolkaColor.ink
        return label()
            .foregroundStyle(!state.enabled ? PolkaColor.nodata : sounding ? PolkaColor.onBrass : PolkaColor.ink)
            .frame(width: PolkaMeasure.playCircle, height: PolkaMeasure.playCircle)
            .background(fill, in: Circle())
            .overlay { Circle().strokeBorder(ring, lineWidth: PolkaMeasure.selectedBorder) }
            .polkaFocusRing(state.focused, cornerRadius: PolkaMeasure.playCircle / 2)
    }
}

/// An arrow beside the place in the shelf's middle (kit rules, «Полка „Место в центре“»; canvas NT-02, R-01):
/// 66 wide, on a PDF alone `size.shelf-step`, and down to 50 where the shelf's middle has less room (NE-27); a chevron and, on the place's side of it, the pencil number of the phrase it leads to; plain on a
/// recording; on a PDF the number of the page, `printed` (canvas PS-09). An arrow is always there: with nothing to go to it is dimmed, with no number, and its name and its press
/// say `why`.
struct PolkaShelfArrow: View {
    enum Way {
        case back, forward
    }

    let way: Way
    let title: String
    /// The number it shows, «3» or «3б», and what VoiceOver hears it leads to; nil for none.
    var leads: (number: String, spoken: String)?
    /// Why it leads nowhere: dimmed, the name itself says it, «Предыдущая фраза. Своих фраз нет» (kit rules, «Ответы
    /// агенту реализации» of 22.12; canvas B-01, B-02), on the notes and on a recording alike.
    var why: String?
    var unavailable: String?
    /// The number is a printed page's, not the musician's own phrase's.
    var printed = false
    /// What stands under a page's number where the arrows may lead to phrases too, «стр.» (canvas IN-20); nil for the number alone.
    var caption: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: PolkaSpace.xs) {
                if way == .back { PolkaIcon(.left, size: PolkaMeasure.iconShelf) }
                VStack(spacing: PolkaSpace.xs) {
                    let shown = why == nil && unavailable == nil ? leads?.number : nil
                    Text(shown ?? "").polkaText(numberStyle).foregroundStyle(numberColour)
                    if let caption, shown != nil { Text(caption).polkaText(PolkaType.pageNumber).foregroundStyle(PolkaColor.textMuted) }
                }
                .lineLimit(1)
                .fixedSize()
                // The number's room stays without one and the target keeps its width, so nothing moves.
                .frame(minWidth: PolkaShelfMeasure.stepNumber)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                if way == .forward { PolkaIcon(.right, size: PolkaMeasure.iconShelf) }
            }
        }
        .buttonStyle(PolkaShelfIconStyle(selected: false, dimmed: why != nil ? PolkaColor.nodata : nil,
                                         size: CGSize(width: width, height: PolkaSize.reach),
                                         least: PolkaShelfMeasure.arrowLeast))
        .polkaUnavailable(unavailable)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityValue(why == nil ? leads?.spoken ?? "" : "")
    }

    /// With a `caption` as wide as a phrase's arrow, whose place it takes, so the shelf stays still as the step changes.
    private var width: CGFloat { printed && caption == nil ? PolkaSize.shelfStep : PolkaShelfMeasure.arrow }

    private var numberStyle: PolkaTextStyle {
        guard printed else { return PolkaType.handMark }
        let page = PolkaType.label.sized(PolkaShelfMeasure.pageNumber)
        return caption == nil ? page : page.bolder
    }

    private var numberColour: Color {
        guard printed else { return PolkaColor.pencil }
        return caption == nil ? PolkaColor.textMuted : PolkaColor.ink
    }

    private var name: String { Self.name(title, why: why) }

    /// Its name for VoiceOver and a pointer.
    nonisolated static func name(_ title: String, why: String?) -> String {
        why.map { "\(title). \($0)" } ?? title
    }
}
