import SwiftUI

/// The pencil's capsule in the top bar while its lens is on (kit rules, «Лист на пюпитре»; canvas B-17, B-71…B-74): on
/// `surface-3`, «Карандаш», its tools, one on at a time (on: `paper` in an `edge` frame): on the notes the phrases' boundary (a
/// touch of the notes sets a boundary, of a boundary takes it away, a drag moves it), the pencil with the marker in it, the fill, «Заметка», which begins a note in words and is never on (ST-13),
/// the musician's own finger digits (canvas B-93: a touch of a note, then a digit of the row in the map's place, PolkaFingersRow) and
/// the eraser; on a PDF's pages the pencil, the marker and the eraser. Then «Отменить» and «Вернуть» for the tool that is on, and ×,
/// which puts the pencil away. Tools the app has not got are not shown. Each
/// tool is drawn 44×40 in a touch target of 44. In a narrow window the word «Карандаш» gives way first (its name
/// stays the capsule's for VoiceOver), then the room between the tools, and in a third of the screen the tools are led sideways, so the
/// capsule keeps to the title's room with its targets whole; «Отменить», «Вернуть» and × are always there (E-shelf26-11).
struct PolkaPencilCapsule: View {
    /// A step of the tool that is on: whether there is one, and what takes it.
    struct Step {
        let can: Bool
        let act: () -> Void
    }

    let text: UIText
    let tools: [PolkaPencilTool]
    /// The tool that is on, and another chosen.
    let chosen: PolkaPencilTool
    /// Why nothing can be drawn here; nil where it can.
    var refused: String?
    let choose: (PolkaPencilTool) -> Void
    /// «Заметка»; nil on a PDF's pages.
    var note: (() -> Void)?
    let undo: Step
    let redo: Step
    let done: () -> Void

    /// The tools on the notes, the pencil's button with the marker in it, as last written with `hand`.
    static func onNotes(writing hand: PenState.Hand) -> [PolkaPencilTool] {
        [.boundary, .draw(hand), .draw(.fill), .fingers, .draw(.eraser)]
    }

    /// Those on a PDF's pages, which have no bars.
    static let onPages: [PolkaPencilTool] = [.draw(.pencil), .draw(.marker), .draw(.eraser)]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            capsule(named: true)
            capsule(named: false)
            capsule(named: false, tight: true)
            capsule(named: false, tight: true, led: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.pencil"])
        .accessibilityIdentifier("ml-pencil-capsule")
    }

    /// One of its forms, for the body and for the test of the narrowest; `led`: the tools move under a finger, the rest stays.
    func capsule(named: Bool, tight: Bool = false, led: Bool = false) -> some View {
        HStack(spacing: tight ? 0 : PolkaSpace.xs) {
            if named {
                Text(text["polkaPiece.pencil"]).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, PolkaSpace.sm)
                    .accessibilityHidden(true)
            }
            if led {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 0) { buttons } }
                        .polkaScrollsInBar()
                        .onChange(of: chosen, initial: true) { _, chosen in proxy.scrollTo(chosen) }
                }
            } else {
                buttons
            }
            step(.undo, "polkaPiece.pencil.undo", undo, else: "polkaPiece.pencil.nothingToUndo").accessibilityIdentifier("ml-pencil-undo")
            step(.redo, "polkaPiece.pencil.redo", redo, else: "polkaPiece.pencil.nothingToRedo").accessibilityIdentifier("ml-pencil-redo")
            button(.x, text["polkaPiece.pencil.done.spoken"], action: done).accessibilityIdentifier("ml-pencil-done")
        }
        .padding(.horizontal, tight ? 0 : PolkaSpace.xs)
        .frame(height: PolkaSize.controlCompact)
        .background(PolkaColor.surface3, in: Capsule())
    }

    private var buttons: some View {
        ForEach(tools, id: \.self) { tool in
            button(icon(tool), title(tool), hint: hint(tool), selected: chosen == tool) { choose(tool) }
                .polkaUnavailable(draws(tool) ? refused : nil, hint: hint(tool))
                .accessibilityIdentifier(identifier(tool))
            if tool == .draw(.fill), let note {
                button(.note, text["polkaPiece.note"], action: note).polkaUnavailable(refused).accessibilityIdentifier("ml-pencil-note")
            }
        }
    }

    private func step(_ icon: PolkaIconName, _ title: String, _ step: Step, else nothing: String) -> some View {
        button(icon, text[title], action: step.act).polkaUnavailable(step.can ? nil : text[nothing])
    }

    private func button(_ icon: PolkaIconName, _ title: String, hint: String = "", selected: Bool = false, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.sm)
        return Button(action: action) {
            PolkaIcon(icon, size: PolkaMeasure.iconLarge)
                .frame(width: PolkaSize.touchMin, height: PolkaMeasure.capsuleToolHeight)
                .background(selected ? PolkaColor.paper : Color.clear, in: shape)
                .overlay { if selected { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.capsuleToolBorder) } }
                .frame(minHeight: PolkaSize.touchMin)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .accessibilityLabel(title)
        .help(hint.isEmpty ? title : hint)
        .polkaSelected(selected)
    }

    // MARK: - What each tool is called

    /// The notes' one button for the pencil and the marker.
    private var writesWithEither: Bool { tools.contains(.boundary) }

    private func draws(_ tool: PolkaPencilTool) -> Bool {
        if case .draw = tool { true } else { false }
    }

    private func icon(_ tool: PolkaPencilTool) -> PolkaIconName {
        switch tool {
        case .boundary: .phrase
        case .fingers: .hand
        case .draw(.marker) where writesWithEither: .pencil
        case .draw(let hand): hand.icon
        }
    }

    private func title(_ tool: PolkaPencilTool) -> String {
        switch tool {
        case .boundary: text["polkaPiece.pencil.tool"]
        case .fingers: text["polkaPiece.fingers.tool"]
        case .draw(.pencil) where writesWithEither, .draw(.marker) where writesWithEither: text["polkaPiece.pencil.draw"]
        case .draw(let hand): text[hand.words]
        }
    }

    private func hint(_ tool: PolkaPencilTool) -> String {
        switch tool {
        case .boundary: text["polkaPiece.pencil.tool.hint"]
        case .fingers: text["polkaPiece.fingers.tool.detail"]
        case .draw: ""
        }
    }

    private func identifier(_ tool: PolkaPencilTool) -> String {
        switch tool {
        case .boundary: "ml-pencil-phrase"
        case .fingers: "ml-pencil-fingers"
        case .draw(.pencil) where writesWithEither, .draw(.marker) where writesWithEither: "ml-pencil-draw"
        case .draw(let hand): "ml-pencil-\(hand.rawValue)"
        }
    }
}
