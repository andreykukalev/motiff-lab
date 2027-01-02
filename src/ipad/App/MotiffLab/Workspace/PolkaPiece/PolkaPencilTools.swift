import SwiftUI

/// What the pencil's panel holds (kit rules, «Панель карандаша»; canvas PS-05, B-17, B-71…B-74): its tools, each a sign over its word, one on at a
/// time, or that only act («Раздел», «Заметка»); the `settings` of the one in hand; «Отменить» and «Вернуть»; «Меню» while the shelf is away, which
/// brings the rest back (ST-13); and ×, which puts the pencil away. Tools the app has not got on a sheet are not shown. In one row, in two where
/// that is too narrow (P-04), and where the tools are wider than the panel itself they are led sideways, the steps and × staying whole (E-shelf26-11).
struct PolkaPencilTools<Settings: View>: View {
    let text: UIText
    let tools: [PolkaPencilTool]
    /// The tool that is on.
    let chosen: PolkaPencilTool
    /// Why nothing can be drawn here; nil where it can.
    var refused: String?
    /// What takes another tool, and × with nil.
    let choose: (PolkaPencilTool?) -> Void
    /// «Раздел» and «Заметка»; nil on a PDF's pages.
    var section: (() -> Void)?
    var note: (() -> Void)?
    let steps: PolkaPencilSteps
    /// «Меню»; nil while the shelf is there.
    var menu: (() -> Void)?
    @ViewBuilder let settings: Settings

    var body: some View {
        ViewThatFits(in: .horizontal) {
            row
            row.environment(\.polkaPencilGap, PolkaSpace.xs)
            VStack(spacing: PolkaSpace.xs) {
                HStack(spacing: 0) { hands }
                HStack(spacing: 0) {
                    set
                    ends
                }
                .fixedSize(horizontal: true, vertical: false)
            }
            led
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaPiece.pencil"])
        .accessibilityIdentifier("ml-pencil-capsule")
    }

    private var row: some View {
        HStack(spacing: 0) {
            hands
            PolkaPencilGap()
            set
            ends
        }
    }

    /// Its narrowest form, for the body and for the test of it: what does not fit moves under a finger.
    var led: some View {
        VStack(spacing: PolkaSpace.xs) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 0) { hands } }
                    .polkaScrollsInBar()
                    .onChange(of: chosen, initial: true) { _, chosen in proxy.scrollTo(chosen) }
            }
            HStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 0) { set } }.polkaScrollsInBar()
                ends
            }
        }
    }

    /// The settings and the line after them; the eraser has none.
    @ViewBuilder private var set: some View {
        if chosen != .draw(.eraser) {
            settings
            PolkaPencilGap()
        }
    }

    @ViewBuilder private var ends: some View {
        PolkaCapsuleSteps(undo: steps.undo, redo: steps.redo, text: text)
        if let menu {
            PolkaFootTool(icon: .up, title: text["polkaPiece.pencil.menu"], spoken: text["polkaPiece.panels.show"], action: menu)
                .accessibilityIdentifier("ml-pencil-menu")
        }
        PolkaCapsuleButton(icon: .x, title: text["polkaPiece.pencil.done.spoken"]) { choose(nil) }.accessibilityIdentifier("ml-pencil-done")
    }

    private var hands: some View {
        ForEach(tools, id: \.self) { tool in
            PolkaFootTool(icon: icon(tool), title: text[words(tool)], spoken: spoken(tool), chosen: chosen == tool) { choose(tool) }
                .polkaUnavailable(draws(tool) ? refused : nil, hint: hint(tool))
                .accessibilityIdentifier(identifier(tool))
            if tool == .boundary, let section {
                PolkaFootTool(icon: .section, title: text["polkaPiece.pencil.section"], action: section).accessibilityIdentifier("ml-pencil-section")
            }
            if tool == .draw(.fill), let note {
                PolkaFootTool(icon: .text, title: text["polkaPiece.note"], action: note).polkaUnavailable(refused).accessibilityIdentifier("ml-pencil-note")
            }
        }
    }

    // MARK: - What each tool is called

    private func draws(_ tool: PolkaPencilTool) -> Bool {
        if case .draw = tool { true } else { false }
    }

    private func icon(_ tool: PolkaPencilTool) -> PolkaIconName {
        switch tool {
        case .boundary: .phrase
        case .fingers: .hand
        case .draw(let hand): hand.icon
        }
    }

    private func words(_ tool: PolkaPencilTool) -> String {
        switch tool {
        case .boundary: "polkaPiece.pencil.phrase"
        case .fingers: "polkaPiece.pencil.fingers"
        case .draw(let hand): hand.words
        }
    }

    private func spoken(_ tool: PolkaPencilTool) -> String? {
        switch tool {
        case .boundary: text["polkaPiece.pencil.tool"]
        case .fingers: text["polkaPiece.fingers.tool"]
        case .draw: nil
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
        case .draw(let hand): "ml-pencil-\(hand.rawValue)"
        }
    }
}

/// «Отменить» and «Вернуть» of the tool in hand, which the panel has, and while it is closed the circles over the pencil's sign.
struct PolkaPencilSteps {
    let undo: PolkaCapsuleSteps.Step
    let redo: PolkaCapsuleSteps.Step
}

/// The line between two groups of the panel, in the room the row leaves it: least of all with «Меню» on the 11-inch iPad (`polkaPencilGap`; canvas ST-13).
struct PolkaPencilGap: View {
    @Environment(\.polkaPencilGap) private var least

    var body: some View {
        Spacer(minLength: least)
        PolkaUpright(height: PolkaMeasure.footGroupRule)
        Spacer(minLength: least)
    }
}

private struct PolkaPencilGapLeast: EnvironmentKey {
    static let defaultValue = PolkaSpace.sm
}

extension EnvironmentValues {
    /// The least room at each side of the line between two groups.
    var polkaPencilGap: CGFloat {
        get { self[PolkaPencilGapLeast.self] }
        set { self[PolkaPencilGapLeast.self] = newValue }
    }
}
