import SwiftUI

/// The looks of a tool's card (kit rules 30.12, «Карточка инструмента»; canvas TL-01).
enum PolkaToolLook: Equatable {
    /// Its header alone; a touch does the tool or unfolds its settings.
    case folded
    /// Its settings under the header, nothing of it on.
    case open
    /// It does something: on `on-soft` and always unfolded; what turns it off is inside.
    case acting
    /// A touch does it at once, with nothing to unfold.
    case does
    /// It opens by itself, not in the card.
    case leads
    /// It cannot act here, and says why.
    case waits(String)

    var unfolded: Bool { self == .open || self == .acting }

    var movable: Bool { if case .waits = self { false } else { true } }
}

/// What a card says under its tool's name, on the screen and for VoiceOver.
struct PolkaToolDetail: Equatable {
    let shown: String
    let spoken: String
}

/// A tool's card in «Инструменты»: its header, a button with its icon, name and what a touch does, the `grip` at its end, and
/// what it is set by under it (`content`), each row in its `polkaToolRow`.
struct PolkaToolCard<Grip: View, Content: View>: View {
    let tool: PolkaTool
    let look: PolkaToolLook
    var detail: PolkaToolDetail?
    let text: UIText
    let press: () -> Void
    @ViewBuilder let grip: Grip
    @ViewBuilder let content: Content

    private var acting: Bool { look == .acting }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.trailing, look.movable ? PolkaSize.toolGrip : 0)
                .overlay(alignment: .trailing) { if look.movable { grip.frame(width: PolkaSize.toolGrip) } }
            if look.unfolded { content }
        }
        .background { if acting { PolkaColor.onSoft } }
        .clipShape(shape)
        .polkaFace(quiet: acting, in: shape)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var header: some View {
        if acting {
            words.accessibilityElement(children: .ignore)
                .accessibilityLabel(text[tool.title])
                .accessibilityValue(text["polkaPiece.tools.acts"])
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(id)
        } else {
            Button(action: press) { words }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
                .polkaUnavailable(why)
                .accessibilityLabel(text[tool.title])
                .accessibilityValue(value)
                .accessibilityIdentifier(id)
        }
    }

    private var id: String { "ml-tools-\(tool.rawValue)" }

    private var why: String? { if case .waits(let why) = look { why } else { nil } }

    private var value: String {
        let state: String? = switch look {
        case .folded: text["polkaPiece.tools.folded"]
        case .open: text["polkaPiece.tools.unfolded"]
        case .does, .acting, .leads, .waits: nil
        }
        return [detail?.spoken, state].compactMap { $0 }.joined(separator: ", ")
    }

    private var words: some View {
        HStack(spacing: PolkaSpace.md) {
            PolkaIcon(tool.icon, size: PolkaMeasure.iconLarge)
            VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                Text(text[tool.title]).polkaText(PolkaType.label)
                if let detail { Text(detail.shown).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted) }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            sign
        }
        .foregroundStyle(why == nil ? PolkaColor.ink : PolkaColor.nodata)
        .padding(.leading, PolkaToolMeasure.lead)
        .padding(.trailing, look.movable ? 0 : PolkaToolMeasure.lead)
        .padding(.vertical, PolkaSpace.sm)
        .frame(maxWidth: .infinity, minHeight: acting ? PolkaToolMeasure.headerActing : detail == nil ? PolkaToolMeasure.header : PolkaToolMeasure.headerTold,
               alignment: .leading)
        .contentShape(Rectangle())
    }

    /// What a touch does, or why there is none.
    @ViewBuilder private var sign: some View {
        switch look {
        case .folded: PolkaIcon(.down, size: PolkaMeasure.iconSmall)
        case .open: PolkaIcon(.up, size: PolkaMeasure.iconSmall)
        case .does: EmptyView()
        case .leads: PolkaIcon(.right, size: PolkaMeasure.iconSmall)
        case .acting:
            Text(text["polkaPiece.tools.acts"]).polkaText(PolkaType.labelSm)
                .foregroundStyle(PolkaColor.brassText)
        case .waits(let why): Text(why).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
        }
    }
}

extension View {
    /// A row inside a tool's card, under its rule.
    func polkaToolRow(least: CGFloat = PolkaToolMeasure.row) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PolkaRule(colour: PolkaColor.line)
            padding(.horizontal, PolkaToolMeasure.lead)
                .padding(.vertical, PolkaSpace.sm)
                .frame(maxWidth: .infinity, minHeight: least, alignment: .leading)
        }
    }
}

/// A row of a tool's card that does one thing at once, by its icon and words.
struct PolkaToolAction: View {
    let title: String
    let icon: PolkaIconName
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        VStack(spacing: 0) {
            PolkaRule(colour: PolkaColor.line)
            Button(action: action) {
                HStack(spacing: PolkaSpace.md) {
                    PolkaIcon(icon, size: PolkaMeasure.iconLarge)
                    Text(title).polkaText(PolkaType.label).multilineTextAlignment(.leading)
                }
                .foregroundStyle(enabled ? PolkaColor.ink : PolkaColor.nodata)
                .padding(.horizontal, PolkaToolMeasure.lead)
                .frame(maxWidth: .infinity, minHeight: PolkaToolMeasure.show, alignment: .leading)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        }
    }
}

/// A row of a tool's card that opens something else.
struct PolkaToolLink: View {
    let title: String
    var detail: String?
    let action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            PolkaRule(colour: PolkaColor.line)
            Button(action: action) {
                HStack(spacing: PolkaSpace.md) {
                    PolkaTitleAndDetail(title: title, detail: detail)
                    Spacer(minLength: 0)
                    PolkaIcon(.right, size: PolkaMeasure.iconSmall)
                }
                .padding(.horizontal, PolkaToolMeasure.lead)
                .padding(.vertical, PolkaSpace.sm)
                .frame(maxWidth: .infinity, minHeight: PolkaToolMeasure.row, alignment: .leading)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: 0))
        }
    }
}
