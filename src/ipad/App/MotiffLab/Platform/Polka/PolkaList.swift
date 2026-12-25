import SwiftUI

// The drop-down list of the kit «Полка» where the system's menu cannot say what a row needs (canvas NE-31): a line under
// its name, or why it cannot be chosen.

/// A choice of a list: its name, the line under it, and for one that cannot be chosen why, in the place of that line.
struct PolkaListOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var detail: String?
    var unavailable: String?
    /// VoiceOver's words where the title is a bare numeral.
    var spoken: String?

    var id: Value { value }
}

/// The closed list (canvas NE-31): the value that stands in an outline with the list's sign, which a touch opens. VoiceOver
/// reads the list's name and the value.
struct PolkaListButton<Value: Hashable>: View {
    let name: String
    let options: [PolkaListOption<Value>]
    let selection: Value?
    let choose: (Value) -> Void
    @State private var open = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            open.toggle()
        } label: {
            HStack(spacing: PolkaSpace.sm) {
                Text(chosen?.title ?? "").polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                PolkaIcon(.updown, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
            }
            .padding(.horizontal, PolkaSpace.md)
            .frame(minWidth: PolkaMeasure.listButtonWidth, minHeight: PolkaSize.touchMin)
            .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
            .contentShape(shape)
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
        .accessibilityLabel(name)
        .accessibilityValue(chosen.map { $0.spoken ?? $0.title } ?? "")
        .anchorPreference(key: PolkaListKey.self, value: .bounds) { source in
            guard open else { return nil }
            return PolkaListItem(source: source, close: { open = false }, content: AnyView(PolkaList(options: options, selection: selection) { value in
                open = false
                choose(value)
            }))
        }
        .preference(key: PolkaListOpenKey.self, value: open)
    }

    private var chosen: PolkaListOption<Value>? { options.first { $0.value == selection } }
}

/// The open list (canvas NE-31; kit rules: rows of 44, the chosen one ticked on `surface-3`, one that cannot be chosen pale,
/// saying why).
struct PolkaList<Value: Hashable>: View {
    let options: [PolkaListOption<Value>]
    let selection: Value?
    let choose: (Value) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(options) { option in row(option) }
        }
    }

    private func row(_ option: PolkaListOption<Value>) -> some View {
        let chosen = option.value == selection
        return Button { choose(option.value) } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.check, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.ink)
                    .opacity(chosen ? 1 : 0)
                PolkaTitleAndDetail(title: option.title, detail: option.unavailable ?? option.detail, enabled: option.unavailable == nil)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, PolkaSpace.sm)
            .padding(.vertical, PolkaSpace.xs)
            .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
            .background(chosen ? PolkaColor.surface3 : Color.clear, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
        }
        .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.sm))
        .disabled(option.unavailable != nil)
        .accessibilityLabel(option.spoken ?? option.title)
        .accessibilityValue(option.unavailable ?? option.detail ?? "")
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// A list open: where its button is, how it closes and what it holds.
struct PolkaListItem {
    let source: Anchor<CGRect>
    let close: () -> Void
    let content: AnyView
}

struct PolkaListKey: PreferenceKey {
    static var defaultValue: PolkaListItem? { nil }

    static func reduce(value: inout PolkaListItem?, nextValue: () -> PolkaListItem?) { value = value ?? nextValue() }
}

/// Whether a list is open, for what it lies over: VoiceOver reads the list alone then.
struct PolkaListOpenKey: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension View {
    /// Where a list opened inside this view is drawn, over it: under its button and to its end, or as high as it must be
    /// to show whole; a touch outside closes the list alone.
    func polkaListHost() -> some View {
        overlayPreferenceValue(PolkaListKey.self) { item in
            if let item {
                GeometryReader { proxy in
                    PolkaListLayer(item: item, source: proxy[item.source], room: proxy.size)
                }
            }
        }
    }
}

struct PolkaListLayer: View {
    let item: PolkaListItem
    let source: CGRect
    let room: CGSize
    @State private var height: CGFloat = 0

    private var width: CGFloat { min(PolkaMeasure.listWidth, room.width - 2 * PolkaSpace.sm) }
    private var shown: CGFloat { min(height, room.height - 2 * PolkaSpace.sm - 2 * PolkaSpace.xs) }

    var body: some View {
        let place = Self.place(under: source, size: CGSize(width: width, height: shown + 2 * PolkaSpace.xs), room: room)
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle())
                .onTapGesture(perform: item.close)
                .accessibilityHidden(true)
            plate.offset(x: place.x, y: place.y)
        }
        .frame(width: room.width, height: room.height, alignment: .topLeading)
    }

    /// Where a list of `size` stands: its end at its button's, under it by the kit's smallest spacing, moved up as far as
    /// the room's foot needs, over the button too.
    static func place(under source: CGRect, size: CGSize, room: CGSize) -> CGPoint {
        CGPoint(x: min(max(source.maxX - size.width, PolkaSpace.sm), room.width - size.width - PolkaSpace.sm),
                y: max(min(source.maxY + PolkaSpace.xs, room.height - size.height - PolkaSpace.sm), PolkaSpace.sm))
    }

    private var plate: some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        return ScrollView {
            item.content
                .frame(width: width - 2 * PolkaSpace.xs)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: width - 2 * PolkaSpace.xs, height: shown)
        .padding(PolkaSpace.xs)
        .background { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.popover) }
        .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, item.close)
        .opacity(height == 0 ? 0 : 1)
    }
}
