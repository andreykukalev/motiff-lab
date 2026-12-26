import SwiftUI

/// A line over the shelf that leafs, a PDF's (PolkaPdfStrip) or the notes' (PolkaPieceStripLine): a finger led along it has over it the pages
/// it would open, and opens them as it is lifted: none is drawn on the way (kit rules, the gestures; canvas PD-07). A finger that
/// went no further than `behavior.touch-slop` has touched the line: what that does is `touch`'s, and with none it opens the page under it too.
struct PolkaLeafedLine<Drawn: View>: View {
    /// Where the pages stand on a line as wide as this; nil before there are any.
    let map: (CGFloat) -> PolkaPagesLineMap?
    /// How far a finger goes before the line takes it: more than 0 where the touch is another's.
    var least: CGFloat = 0
    var touch: ((_ x: CGFloat, _ width: CGFloat) -> Void)?
    /// The pages that come into view with one of them, and what brings them.
    let landing: (Int) -> ClosedRange<Int>
    let go: (Int) -> Void
    /// The line itself, with where a finger only touches it.
    @ViewBuilder let drawn: (_ map: PolkaPagesLineMap?, _ touched: CGFloat?) -> Drawn
    /// The finger on the line; nil while there is none.
    @GestureState private var finger: Finger?

    private struct Finger {
        let x: CGFloat
        let leads: Bool
    }

    var body: some View {
        GeometryReader { proxy in
            let map = self.map(proxy.size.width)
            drawn(map, finger.flatMap { $0.leads ? nil : $0.x })
                .contentShape(PolkaStripReach())
                .gesture(map == nil && touch == nil ? nil : leading(map, width: proxy.size.width))
                .overlay(alignment: .topLeading) {
                    if let finger, finger.leads, let map {
                        let pages = landing(map.page(at: finger.x))
                        PolkaLeafBubble(words: PolkaPdfSession.numbers(first: pages.lowerBound, last: pages.upperBound))
                            .offset(x: PolkaLeafBubble.start(over: finger.x, width: proxy.size.width),
                                    y: -PolkaMeasure.stripBubbleHeight - PolkaSpace.sm)
                    }
                }
        }
    }

    private func leading(_ map: PolkaPagesLineMap?, width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: least)
            .updating($finger) { drag, finger, _ in finger = Finger(x: drag.location.x, leads: leads(drag)) }
            .onEnded { drag in
                if !leads(drag) {
                    touch?(drag.location.x, width)
                } else if let map {
                    go(map.page(at: drag.location.x))
                }
            }
    }

    private func leads(_ drag: DragGesture.Value) -> Bool {
        touch == nil || hypot(drag.translation.width, drag.translation.height) > PolkaBehavior.touchSlop
    }
}

/// The pages a finger on the line would open, over the finger (canvas PD-07).
struct PolkaLeafBubble: View {
    let words: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        Text(words).font(PolkaType.labelSm.bolder.sized(PolkaMeasure.stripBubbleNumber).fixedFont).monospacedDigit()
            .foregroundStyle(PolkaColor.ink)
            .frame(width: PolkaMeasure.stripBubbleWidth, height: PolkaMeasure.stripBubbleHeight)
            .background { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.cue) }
            .overlay { shape.strokeBorder(PolkaColor.hair, lineWidth: PolkaSize.lineWidth) }
            .allowsHitTesting(false)
    }

    /// Where it starts for its middle to be over `x`, whole on a line as wide as this.
    nonisolated static func start(over x: CGFloat, width: CGFloat) -> CGFloat {
        let half = PolkaMeasure.stripBubbleWidth / 2
        return max(min(x - half, width - PolkaMeasure.stripBubbleWidth - PolkaSpace.sm), PolkaSpace.sm)
    }
}
