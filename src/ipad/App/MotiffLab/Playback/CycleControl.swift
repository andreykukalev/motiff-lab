import SwiftUI

/// Цикл on the shelf with the selection's bars (finding 22: its icon and the bars, the word VoiceOver's and the pointer's
/// tip), and since v1.13 its menu: a tap turns it on or off as before (on, the position goes to the selection's start and
/// it repeats; off, playback goes on past its end); held, it opens «Постепенно ускорять» with its numbers, as a long press
/// on a shelf element opens its own settings (docs/ui-conventions.md, the metronome's hold). While the ramp runs it shows
/// the pace it has come to («такты 9–12 · 75 %»), so the shelf shows the pace where the tempo is in «⋯». It shows what
/// the player and the tempo say and sends the presses to them; the ramp's rule is `TempoSetting`'s.
struct CycleControl: View {
    @ObservedObject var player: Player
    /// The pace and the ramp, observed apart from the player as the shelf's tempo is (#511 section 17).
    @ObservedObject var tempo: TempoSetting
    /// The selection's bars, «такты 9–12».
    let bars: String
    let text: UIText
    /// The shelf with no room (E-shelf-6): the icon alone, the words VoiceOver's.
    let short: Bool

    var body: some View {
        Menu {
            rampItems
        } label: {
            HStack(spacing: CGFloat.ds("s-2")) {
                Icon(name: "loop")
                if !short {
                    Text(bars).monospacedDigit()
                    if tempo.ramp != nil { pace }
                }
            }
        } primaryAction: {
            player.apply(.cycle)
        }
        .menuStyle(.button)
        .buttonStyle(DSItemStyle(on: player.cycle))
        .accessibilityLabel(label)
        .accessibilityShowsLargeContentViewer()
        .accessibilityAddTraits(player.cycle ? .isSelected : [])
        .accessibilityHint(text["pill.cycleHint"] + " " + text["ramp.holdHint"])
        // VoiceOver's double tap is Цикл's; the ramp is one action away, as the menu is one hold away (E-ramp-9).
        .accessibilityAction(named: text[tempo.ramp == nil ? "ramp.turnOn" : "ramp.turnOff"]) { toggleRamp(tempo.ramp == nil) }
        .help(label)
    }

    /// «Цикл · такты 9–12», with the ramp under way «, постепенно ускоряется: 75 % из 100 %».
    private var label: String {
        let cycle = text.format("pill.cycle", bars)
        guard let ramp = tempo.ramp else { return cycle }
        return text.format("ramp.cycleLabel", cycle, String(tempo.percent), String(ramp.ramp.target))
    }

    /// The pace the ramp has come to, at the width of the widest it can read, so a step never changes the shelf's size.
    private var pace: some View {
        ZStack(alignment: .leading) {
            Text(verbatim: text.format("ramp.pace", "888")).hidden()
            Text(verbatim: text.format("ramp.pace", String(tempo.percent)))
        }
        .monospacedDigit()
    }

    /// «Постепенно ускорять» with its numbers in words, then the numbers, each a choice of its own.
    @ViewBuilder private var rampItems: some View {
        let numbers = tempo.rampNumbers
        Toggle(isOn: Binding(get: { tempo.ramp != nil }, set: { toggleRamp($0) })) {
            Text(text["ramp.title"])
            Text(numbers.words(text))
        }
        Picker(text["ramp.from"], selection: choice(\.from)) {
            ForEach(TempoRamp.fromChoices, id: \.self) { Text(text.format("ramp.percent", String($0))).tag($0) }
        }
        .pickerStyle(.menu)
        Picker(text["ramp.to"], selection: choice(\.to)) {
            ForEach(numbers.toOffered, id: \.self) { Text(text.format("ramp.percent", String($0))).tag($0) }
        }
        .pickerStyle(.menu)
        Picker(text["ramp.step"], selection: choice(\.step)) {
            ForEach(TempoRamp.stepChoices, id: \.self) { Text(text.format("ramp.stepValue", String($0))).tag($0) }
        }
        .pickerStyle(.menu)
        Picker(text["ramp.often"], selection: choice(\.every)) {
            ForEach(TempoRamp.everyChoices, id: \.self) { Text(text.count("ramp.every", $0)).tag($0) }
        }
        .pickerStyle(.menu)
    }

    /// One of the numbers as a choice, read from and written to the numbers kept; a start at or above the target raises the
    /// target (E-ramp-7).
    private func choice(_ number: WritableKeyPath<TempoRamp, Int>) -> Binding<Int> {
        Binding(get: { tempo.rampNumbers[keyPath: number] }, set: { value in
            var next = tempo.rampNumbers
            next[keyPath: number] = value
            tempo.rampNumbers = number == \TempoRamp.from ? tempo.rampNumbers.starting(at: value) : next
        })
    }

    private func toggleRamp(_ on: Bool) {
        if on { player.startRamp() } else { tempo.endRamp() }
    }
}
