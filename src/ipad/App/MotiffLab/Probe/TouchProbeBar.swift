import SwiftUI

/// The trial's line under every screen: the way, the two limits, and what came of the last touches.
struct TouchProbeBar: View {
    @ObservedObject private var probe = TouchProbe.shared

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            HStack(spacing: PolkaSpace.lg) {
                Picker("Способ", selection: $probe.way) {
                    ForEach(TouchProbe.Way.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .frame(width: PolkaSize.touchMin * 3)
                limit("Предел", $probe.slop, step: 2, in: 10...48)
                limit("Скорость", $probe.speed, step: 50, in: 50...1000)
                Spacer(minLength: 0)
                Button("Снова") { probe.again() }.frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.touchMin)
            }
            Text(words).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .polkaText(PolkaType.labelSm)
        .foregroundStyle(PolkaColor.ink)
        .padding(.horizontal, PolkaSpace.lg)
        .padding(.vertical, PolkaSpace.xs)
        .background(PolkaColor.surface3)
    }

    private func limit(_ name: String, _ value: Binding<CGFloat>, step: CGFloat, in range: ClosedRange<CGFloat>) -> some View {
        HStack(spacing: 0) {
            Text(name)
            button("−") { value.wrappedValue = max(value.wrappedValue - step, range.lowerBound) }
            Text("\(Int(value.wrappedValue))").monospacedDigit()
            button("+") { value.wrappedValue = min(value.wrappedValue + step, range.upperBound) }
        }
    }

    private func button(_ sign: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(sign).frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin).contentShape(Rectangle())
        }
    }

    private var words: String {
        guard let last = probe.touches.last else { return "Касайтесь строк в библиотеке, «Инструментах» и «Фразах»" }
        let slips = probe.touches.map(\.slip)
        let acted = probe.touches.filter(\.acted).count
        let usual = slips.sorted()[slips.count / 2]
        return "Сработало \(acted) из \(slips.count) · сдвиг обычно \(Int(usual)), самый большой \(Int(slips.max() ?? 0)) · "
            + "сейчас: \(last.list), сдвиг \(Int(last.slip)), скорость \(Int(last.speed)), "
            + (last.acted ? "сработало" : last.tap ? "касание не сработало" : "принято за прокрутку")
    }
}
