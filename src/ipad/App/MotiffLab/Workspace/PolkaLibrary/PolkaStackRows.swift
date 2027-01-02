import SwiftUI

/// The stack's rows in the musician's order, which a grip at a row's end changes (canvas SP-01): the row goes with the finger under its
/// shadow and the others make room for it.
struct PolkaStackRows<Row: View>: View {
    @ObservedObject var stack: LibraryStack
    let text: UIText
    /// What a change of the order came to.
    let done: (StackEdit) -> Void
    /// A piece's row, with its grip.
    @ViewBuilder let row: (LibraryEntry, AnyView) -> Row
    @State private var heights: [URL: CGFloat] = [:]
    @State private var drag: PolkaRowDrag<URL>?
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        VStack(spacing: 0) {
            ForEach(stack.rows) { placed($0) }
        }
        // The rows are others under the finger: where they stand is not known to the drag.
        .onChange(of: stack.rows.map(\.url)) { _, _ in drag = nil }
        .onChange(of: heights) { _, _ in drag = nil }
    }

    private func placed(_ entry: LibraryEntry) -> some View {
        let lifted = drag?.row == entry.url
        return row(entry, AnyView(grip(entry)))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[entry.url] = $0 }
            .background { if lifted { Rectangle().fill(PolkaColor.raised).polkaShadow(PolkaShadow.cue) } }
            .offset(y: drag?.shift(of: entry.url) ?? 0)
            .animation(lifted || drag == nil || still ? nil : .easeOut(duration: PolkaMotion.reorder), value: drag?.order)
            .zIndex(lifted ? 1 : 0)
    }

    private func grip(_ entry: LibraryEntry) -> some View {
        PolkaRowGrip(icon: .drag, label: text.format("polkaPiece.tools.move", entry.title), up: text["polkaStack.up"], down: text["polkaStack.down"],
                  canRise: entry != stack.rows.first, canSink: entry != stack.rows.last,
                  step: { step(entry, by: $0) }, drag: { dragged(entry, $0, $1) })
            .frame(width: PolkaSize.toolGrip)
    }

    private func dragged(_ entry: LibraryEntry, _ phase: PolkaGripTouch.Phase, _ finger: CGFloat) {
        switch phase {
        case .began: if drag == nil { drag = PolkaRowDrag(entry.url, in: stack.rows.map(\.url), heights: heights, finger: finger) }
        case .moved: if drag?.row == entry.url { drag?.move(to: finger) }
        case .ended, .cancelled:
            guard let made = drag, made.row == entry.url else { return }
            let next = made.order.drop { $0 != entry.url }.dropFirst().first
            // The rows stand where the finger left them already.
            var atOnce = Transaction()
            atOnce.disablesAnimations = true
            withTransaction(atOnce) {
                drag = nil
                guard phase == .ended else { return }
                done(stack.move(entry, before: next.flatMap { next in stack.rows.first { $0.url == next } }))
            }
        }
    }

    /// One place up or down, by VoiceOver or a keyboard, which hears where it came to.
    private func step(_ entry: LibraryEntry, by step: Int) {
        guard drag == nil, let at = stack.rows.firstIndex(of: entry), stack.rows.indices.contains(at + step) else { return }
        let before = step < 0 ? at + step : at + step + 1
        let edit = stack.move(entry, before: before < stack.rows.count ? stack.rows[before] : nil)
        done(edit)
        guard case .done = edit else { return }
        UIAccessibility.post(notification: .announcement, argument: text.format("polkaPiece.tools.moved", entry.title, String(at + step + 1), String(stack.rows.count)))
    }
}
