import SwiftUI

/// A card (kit rules, «Компоненты и состояния»): `paper` in a `line` frame, corners `radius.lg`, inside 16, no shadow;
/// a `row` card holds one row of a panel (B-44, B-48: «Отсчёт»), 8 over and under it.
/// In a window it is the window's white under a field's shadow, with no frame.
/// Selected, the kit's selected look on paper (an `ink` frame of 2 on `surface-selected`), read as selected.
struct PolkaCard<Content: View>: View {
    let selected: Bool
    let row: Bool
    let content: Content
    @Environment(\.polkaWindowTones) private var window

    init(selected: Bool = false, row: Bool = false, @ViewBuilder content: () -> Content) {
        self.selected = selected
        self.row = row
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        content
            .padding(.horizontal, PolkaSpace.lg)
            .padding(.vertical, row ? PolkaSpace.sm : PolkaSpace.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if window {
                    shape.fill(PolkaColor.raised).polkaShadow(PolkaShadow.field)
                } else {
                    shape.fill(selected ? PolkaColor.surfaceSelected : PolkaColor.paper)
                }
            }
            .overlay {
                shape.strokeBorder(selected ? PolkaColor.ink : window ? Color.clear : PolkaColor.line,
                                   lineWidth: selected ? PolkaMeasure.selectedBorder : PolkaSize.lineWidth)
            }
            .polkaSelected(selected)
    }
}

/// How sure the app is of what a card says.
enum PolkaGround: Sendable { case determined, assumed, missing }

/// A card whose 4 pt stripe on its left says how sure the app is (kit rules, «Компоненты и состояния»): solid `ink` for what it
/// determined, dashed `app` for what it assumes, `nodata` where data is missing.
struct PolkaStripeCard<Content: View>: View {
    let ground: PolkaGround
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.lg)
        content
            .padding(.leading, PolkaMeasure.answerStripe)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(PolkaColor.paper)
            .overlay(alignment: .leading) { stripe }
            .clipShape(shape)
            .overlay { shape.strokeBorder(PolkaColor.line, lineWidth: PolkaSize.lineWidth) }
            .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var stripe: some View {
        switch ground {
        case .determined:
            Rectangle().fill(PolkaColor.ink).frame(width: PolkaMeasure.answerStripe)
        case .missing:
            Rectangle().fill(PolkaColor.nodata).frame(width: PolkaMeasure.answerStripe)
        case .assumed:
            PolkaVerticalLine()
                .stroke(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaMeasure.answerStripe, lineCap: PolkaSize.guessDashCap,
                                                          dash: PolkaSize.guessDash))
                .frame(width: PolkaMeasure.answerStripe)
        }
    }
}

/// The app's answer (kit rules, «Компоненты и состояния»; canvas B-03): a card with the stripe of how sure the app is; its title in `overline`
/// (in `app` when assumed), its main sentence in `lead`,
/// what it rests on in `caption`, its actions under them. The words are the caller's (an assumption says «Похоже»).
struct PolkaAnswerCard<Actions: View>: View {
    let ground: PolkaGround
    let title: String
    let lead: String
    let basis: String?
    let actions: Actions

    init(_ ground: PolkaGround, title: String, lead: String, basis: String? = nil, @ViewBuilder actions: () -> Actions) {
        self.ground = ground
        self.title = title
        self.lead = lead
        self.basis = basis
        self.actions = actions()
    }

    var body: some View {
        PolkaStripeCard(ground: ground) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    PolkaCardTitle(title: title, ground: ground)
                    Text(lead).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.ink)
                    if let basis {
                        Text(basis).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    }
                }
                .padding(PolkaSpace.lg)
                actions
            }
        }
    }
}

/// The title of a card with a stripe, in `overline`.
struct PolkaCardTitle: View {
    let title: String
    let ground: PolkaGround

    var body: some View {
        Text(title).polkaText(PolkaType.overline)
            .foregroundStyle(ground == .assumed ? PolkaColor.app : PolkaColor.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A line down the middle of its frame, for a dashed stripe.
struct PolkaVerticalLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
    }
}
