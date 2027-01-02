import SwiftUI

/// The touches and gestures «Что делает касание» lists, in the canvas's order (B-70; kit rules, «Зоны касания и жесты»):
/// the ones that act on the piece screen now, each with B-70's sign (`sign`, tools/polka/canvas-signs.json). A line
/// never says what the screen does not do: the arrows turn the
/// pages, as a pedal does, and Space plays and stops (answer 5 of 18.12, `TurningWebView`). Nothing differs by the
/// stylus: it does what a finger does until the pencil is on (`InputRules`).
enum PolkaTouch: String, CaseIterable, Identifiable {
    case tapPaper, tapNote, dragSound, doubleTapBar, holdAndDrag, dragHandle, tapNumber, loop, swipe, pinch, pedal

    var id: String { rawValue }
    /// The words' keys of the touch's name and of what it does.
    var name: String { "polkaPiece.touches.\(rawValue)" }
    var does: String { "polkaPiece.touches.\(rawValue)Does" }

    /// B-70's sign at the line's start.
    var sign: PolkaSignName {
        switch self {
        case .tapPaper: .touchTapPaper
        case .tapNote: .touchTapNote
        case .dragSound: .touchDragSound
        case .doubleTapBar: .touchDoubleTapBar
        case .holdAndDrag: .touchHoldAndDrag
        case .dragHandle: .touchDragHandle
        case .tapNumber: .touchTapNumber
        case .loop: .touchRepeat
        case .swipe: .touchSwipe
        case .pinch: .touchPinch
        case .pedal: .touchKeyboard
        }
    }
}

/// «Что делает касание» (brief 4.2.15 and 6.8.6; canvas B-70), opened from «Ещё» (the owner's answer 10 of 7.22): a
/// dialog over the piece screen with a line for each touch, its name and what it does, each read by VoiceOver as one
/// element, and under them the map, the stylus and how the place is cleared. «Закрыть» (the kit's words beat B-70's «Готово», answer 3 of 18.12),
/// a touch outside and VoiceOver's escape close it. Each line starts with its gesture's sign (answer 5 of 18.12).
struct PolkaTouchGuide: View {
    let text: UIText
    let close: () -> Void
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.dynamicTypeSize) private var typeSize
    /// The words under the lines scroll with them where they would take the lines' room: a narrow window, the largest text (E-pupitr-rest-4).
    private var footScrolls: Bool { width == .compact || typeSize.isAccessibilitySize }

    var body: some View {
        PolkaDialog(title: text["polkaPiece.more.touches"], width: PolkaTouchMeasure.guideWidth, close: close) {
            Button(text["polkaPiece.touches.close"], action: close).buttonStyle(.polka(.text))
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(PolkaTouch.allCases) { touch in
                    if touch != PolkaTouch.allCases.first { PolkaRule() }
                    line(touch)
                }
                if footScrolls {
                    PolkaRule()
                    foot
                }
            }
        } footer: {
            if !footScrolls { foot.padding(.horizontal, PolkaSpace.xl).overlay(alignment: .top) { PolkaRule() } }
        }
    }

    /// The map, the stylus and how the place is cleared (B-70).
    private var foot: some View {
        Text(text["polkaPiece.touches.clearing"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, PolkaSpace.md)
    }

    /// A touch's line: its sign, its name in a column and what it does beside it (B-70); in a narrow window (Split
    /// View, Slide Over) the name over what it does, so neither is squeezed into a few letters a line (E-pupitr-rest-4).
    private func line(_ touch: PolkaTouch) -> some View {
        let name = Text(text[touch.name]).polkaText(PolkaType.label)
        let does = Text(text[touch.does]).polkaText(PolkaType.body).frame(maxWidth: .infinity, alignment: .leading)
        return HStack(spacing: PolkaSpace.lg) {
            PolkaSign(touch.sign, size: CGSize(width: PolkaTouchMeasure.signWidth, height: PolkaTouchMeasure.signHeight))
            if width == .compact {
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    name
                    does
                }
            } else {
                name.frame(width: PolkaTouchMeasure.guideNameColumn, alignment: .leading)
                does
            }
        }
        .foregroundStyle(PolkaColor.ink)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, PolkaSpace.xs)
        .frame(minHeight: PolkaTouchMeasure.guideRow)
        .accessibilityElement(children: .combine)
    }
}
