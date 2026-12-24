import SwiftUI

/// An icon alone on the shelf (kit rules, «Лист на пюпитре»: no words under the icons, targets `size.reach`): an icon of
/// 26 in a target of 64, `ink` on the light shelf, pressed `surface-2`. `selected` is on (the repeat, an open panel, the
/// recording's open end, what is on beside the arrows): filled `band` in an `edge` frame, read by VoiceOver as selected.
/// `dimmed`, it has nothing to do now but still takes a press, which says why (the phrase arrows with no own phrases);
/// with `unavailable` it cannot act and says why. Its name is VoiceOver's and the pointer's hover hint, unless
/// `pointerHint` gives the pointer other words («+1 перед местом», where the name says «такт») or none ("": «Отсюда»
/// and «Досюда» are words for VoiceOver alone; kit, «Такты числами»); `hint` says what a press does now. `size` and
/// `iconSize` are another target's and icon's (the cross of the place, 52×64; «Отсюда» and «Досюда», an icon of 28 in
/// the shelf's target of 64, kit «Запись: отрезок, курсор, скорость»).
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
    let action: () -> Void

    var body: some View {
        let hover = pointerHint ?? title
        let button = Button(action: action) {
            PolkaIcon(icon, size: iconSize)
        }
        .buttonStyle(PolkaShelfIconStyle(selected: selected, dimmed: dimmed, size: size))
        .polkaUnavailable(unavailable, hint: hint)
        .accessibilityLabel(title)
        .polkaSelected(selected)
        if hover.isEmpty { button } else { button.help(hover) }
    }
}

/// The icon button's colours in each state.
struct PolkaShelfIconStyle: ButtonStyle {
    let selected: Bool
    var dimmed = false
    var size = CGSize(width: PolkaSize.reach, height: PolkaSize.reach)

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(selected: selected, dimmed: dimmed, state: state, size: size) { configuration.label }
        }
    }

    static func look<Label: View>(selected: Bool, dimmed: Bool = false, state: PolkaControlState,
                                  size: CGSize = CGSize(width: PolkaSize.reach, height: PolkaSize.reach),
                                  @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xl)
        let quiet = dimmed || !state.enabled
        let lit = selected && !quiet
        return label()
            .foregroundStyle(quiet ? PolkaColor.nodata : PolkaColor.ink)
            .frame(width: size.width, height: size.height)
            .background(lit ? PolkaColor.band : state.pressed ? PolkaColor.surface2 : Color.clear, in: shape)
            .overlay { shape.strokeBorder(lit ? PolkaColor.edge : Color.clear, lineWidth: PolkaMeasure.placeEdge) }
            .contentShape(shape)
            .polkaFocusRing(state.focused, cornerRadius: PolkaRadius.xl)
    }
}

/// Play (kit rules, «Лист на пюпитре»): a circle of 76 (`play-circle`, until the shelf of
/// kit revision 143, where the sound is a target like the others), an `ink` outline with the play icon while the sound
/// stands, filled brass with the pause icon in `on-brass` while it plays. It cannot act in `nodata` with a `hair` ring,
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

struct PolkaPlayStyle: ButtonStyle {
    let playing: Bool

    func makeBody(configuration: Configuration) -> some View {
        PolkaStateReader(pressed: configuration.isPressed) { state in
            Self.look(playing: playing, state: state) { configuration.label }
        }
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
            .contentShape(Circle())
            .polkaFocusRing(state.focused, cornerRadius: PolkaMeasure.playCircle / 2)
    }
}

/// The first group of the shelf's centre (kit rules, «Лист на пюпитре»: «фраза назад», звук и остановка, «фраза
/// вперёд»): an arrow, Play and an arrow, the same on the notes' shelf (the neighbouring own phrases) and the
/// recording's (the saved segments). An arrow is always there: with nothing to go to it is `dimmed`, and its name and
/// its press say so.
struct PolkaShelfTransport: View {
    struct Arrow {
        let title: String
        var hint = ""
        var dimmed = false
        var unavailable: String?
        let perform: () -> Void

        /// Its name for VoiceOver and a pointer: dimmed, the name itself says why, «Предыдущая фраза. Своих фраз нет»
        /// (kit rules, «Ответы агенту реализации» of 22.12; canvas B-01, B-02), on the notes and on a recording alike.
        var name: String {
            dimmed && !hint.isEmpty ? "\(title). \(hint)" : title
        }
    }

    let previous: Arrow
    let next: Arrow
    let playing: Bool
    /// What Play does now.
    let playTitle: String
    var unavailable: String?
    let play: () -> Void

    var body: some View {
        HStack(spacing: PolkaSpace.md) {
            arrow(.prev, previous)
            PolkaPlayButton(playing: playing, title: playTitle, unavailable: unavailable, action: play)
            arrow(.next, next)
        }
    }

    private func arrow(_ icon: PolkaIconName, _ arrow: Arrow) -> some View {
        PolkaShelfIconButton(icon: icon, title: arrow.name, hint: arrow.dimmed ? "" : arrow.hint, dimmed: arrow.dimmed,
                             unavailable: arrow.unavailable, action: arrow.perform)
    }
}
