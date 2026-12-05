import SwiftUI

/// «Инструмент» in the top strip beside the Circle (version 1.9, и-1; UX «Гитара в приложении» 1а, the mockup «Гитара на
/// пюпитре» g2): the instrument on, by its icon (the kit's `piano` or `guitar`, named as the instrument) and word, neutral
/// rather than cobalt, as the bar's other choices of how the score shows; it opens the menu under it. It shows what
/// `GuitarViewModel` holds and calls the screen's choice. While the notes show in another key (v1.10) a plum badge says the
/// move («+3»): plum, as what the app composed.
struct InstrumentButton: View {
    let menu: InstrumentMenu
    let text: UIText
    var compact = false
    @State private var open = false

    var body: some View {
        let instrument = menu.model.allowed.instrument
        let word = text["guitar.instrument.\(instrument.rawValue)"]
        let moved = KeyChoice.badge(menu.key.shown)
        Button {
            open.toggle()
        } label: {
            HStack(spacing: CGFloat.ds("s-1")) {
                Icon(name: instrument.rawValue, size: CGFloat.ds("icon-l"))
                if !compact { Text(word).dsType(.label) }
                if let moved { Tag(text: moved, kind: .saved).accessibilityHidden(true) }
            }
            .padding(.horizontal, compact ? 0 : CGFloat.ds("s-2"))
            .frame(minWidth: CGFloat.ds("h-control"), minHeight: CGFloat.ds("h-control"))
        }
        .buttonStyle(BarActionStyle())
        .accessibilityLabel(moved.map { text.format("key.instrumentLabel", word, $0) } ?? text.format("guitar.instrumentLabel", word))
        .popover(isPresented: $open) {
            ScrollView {
                menu.padding(CGFloat.ds("s-4"))
            }
            .frame(width: ScoreScreen.popoverWidth, alignment: .leading)
            .presentationCompactAdaptation(.popover)
        }
    }
}

/// The menu: «Тональность» first (v1.10, `KeyMenuRow`, the piece's own notes only), then «Фортепиано | Гитара»; for the
/// guitar what to play (the three levels), the capo, the notation and the fingering with its «Пальцы» (v1.10, free). A
/// Pro choice on an account without Pro carries the plum PRO tag and, chosen, is not applied: the menu says why instead
/// (the version plan's decision 2). The piece does not change: a line says so. «Сохранить для гитары» (Pro, v1.9 и-4)
/// keeps the version shown as a guitar draft in Sources and opens it. On a guitar draft's view only the notation and
/// «Пальцы» are chosen (the draft keeps its level, capo and fingering), with the same controls.
struct InstrumentMenu: View {
    @ObservedObject var model: GuitarViewModel
    /// «Тональность» (v1.10).
    @ObservedObject var key: KeyViewModel
    let text: UIText
    /// «Сохранить для гитары» (the screen's `saveForGuitar`, which weighs Pro); nil where the notes are not open (the PDF).
    let save: (() -> Void)?
    /// «Сохранить в этой тональности» (`ScoreWorkspace.saveInKey`); nil where the notes are not open (the PDF).
    let saveInKey: (() -> Void)?
    /// The player's change of the choice (`ScoreController.chooseGuitar`).
    let choose: ((inout GuitarChoice) -> Void) -> Void
    /// The player's key, in semitones from the written notes (`ScoreController.chooseKey`).
    let chooseKey: (Int) -> Void
    @EnvironmentObject private var account: Account

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            Text(text["guitar.instrument"]).dsType(.title).foregroundStyle(Color.ds("ink"))
            if model.draft != nil {
                display
                fingers
                Text(text["guitar.draftKeeps"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                if key.offered {
                    KeyMenuRow(model: key, text: text, choose: chooseKey, save: saveInKey)
                    Rectangle().fill(Color.ds("hairline")).frame(height: 1)
                }
                piece
            }
        }
    }

    /// The piece's own guitar view: the instrument, what to play, the capo, the notation, the fingering and «Пальцы», saving.
    @ViewBuilder private var piece: some View {
        SegmentedChoice(
            options: GuitarChoice.Instrument.allCases.map { ($0, text["guitar.instrument.\($0.rawValue)"]) },
            chosen: model.allowed.instrument, label: text["guitar.instrument"]
        ) { change { $0.instrument = $1 }($0) }
        if model.allowed.guitar {
            levels
            capo
            display
            caption("guitar.strategy")
            HStack(spacing: CGFloat.ds("s-2")) {
                SegmentedChoice(
                    options: GuitarChoice.Strategy.allCases.map { ($0, text["guitar.strategy.\($0.rawValue)"]) },
                    chosen: model.allowed.strategy, label: text["guitar.strategy"]
                ) { change { $0.strategy = $1 }($0) }
                if !model.pro { ProTag() }
            }
            fingers
            if model.proAsked {
                // As scanning says it (`Import/Scan.swift`): signed out, that an account is needed; else that it is Pro.
                HStack(alignment: .firstTextBaseline, spacing: CGFloat.ds("s-2")) {
                    ProTag()
                    Text(text[account.player == nil ? "guitar.signInPrompt" : "guitar.proPrompt"])
                        .dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Rectangle().fill(Color.ds("hairline")).frame(height: 1)
            Text(text["guitar.viewOnly"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                .fixedSize(horizontal: false, vertical: true)
            if let save {
                HStack(spacing: CGFloat.ds("s-2")) {
                    Button(text["guitar.save"], action: save)
                        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
                        .accessibilityHint(text["guitar.saveHint"])
                    if !model.pro { ProTag() }
                }
            }
        }
    }

    /// «Запись»: the notes over the tablature, the tablature alone, the notes alone (free).
    @ViewBuilder private var display: some View {
        caption("guitar.display")
        SegmentedChoice(
            options: GuitarChoice.Display.allCases.map { ($0, text["guitar.display.\($0.rawValue)"]) },
            chosen: model.allowed.display, label: text["guitar.display"]
        ) { change { $0.display = $1 }($0) }
    }

    /// «Пальцы» in «Аппликатура» (v1.10, the fingering spec item 10): the left hand's fingers by the notes and on «Гриф»;
    /// free, as the notation is. On a guitar draft's view too: a way of showing it, not what the draft keeps.
    private var fingers: some View {
        Toggle(text["guitar.fingers"], isOn: Binding(get: { model.allowed.fingers }, set: { on in change { $0.fingers = $1 }(on) }))
            .dsType(.label)
            .foregroundStyle(Color.ds("ink"))
            .tint(Color.ds("accent"))
            .accessibilityHint(text["guitar.fingersHint"])
    }

    /// «Что играть»: the three levels, each with what it plays; all but «Мелодия» Pro.
    private var levels: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            caption("guitar.level")
            ForEach(GuitarChoice.Level.allCases, id: \.self) { level in
                let on = model.allowed.level == level
                Button {
                    change { $0.level = $1 }(level)
                } label: {
                    HStack(alignment: .top, spacing: CGFloat.ds("s-2")) {
                        // The kit's radio: a ring, the chosen one cobalt with its dot (selection is cobalt).
                        ZStack {
                            Circle().strokeBorder(on ? Color.ds("accent") : Color.ds("ink-3"), lineWidth: CGFloat.ds("stroke-icon"))
                            if on { Circle().fill(Color.ds("accent")).padding(CGFloat.ds("s-1")) }
                        }
                        .frame(width: CGFloat.ds("icon-m"), height: CGFloat.ds("icon-m"))
                        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                            Text(text["guitar.level.\(level.rawValue)"]).dsType(.label).foregroundStyle(Color.ds("ink"))
                            Text(text["guitar.level.\(level.rawValue).hint"]).dsType(.caption).foregroundStyle(Color.ds("ink-2"))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        if level != .melody && !model.pro { ProTag() }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    /// «Каподастр»: «Авто» with the fret music-core chose and why, none, or a fret (Pro).
    private var capo: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
            caption("guitar.capoTitle")
            HStack(spacing: CGFloat.ds("s-2")) {
                Menu {
                    Picker(text["guitar.capoTitle"], selection: Binding(get: { model.allowed.capo ?? -1 }, set: { fret in change { $0.capo = $1 }(fret < 0 ? nil : fret) })) {
                        Text(autoCapo).tag(-1)
                        ForEach(0...GuitarChoice.maxCapo, id: \.self) { fret in
                            Text(fret == 0 ? text["guitar.noCapo"] : text.format("guitar.capoFret", String(fret))).tag(fret)
                        }
                    }
                } label: {
                    HStack {
                        Text(model.allowed.capo.map { $0 == 0 ? text["guitar.noCapo"] : text.format("guitar.capoFret", String($0)) } ?? autoCapo)
                            .dsType(.label).foregroundStyle(Color.ds("ink"))
                        Spacer(minLength: 0)
                        Icon(name: "chevd", size: CGFloat.ds("icon-s"))
                    }
                }
                .menuStyle(.button)
                .buttonStyle(DSItemStyle())
                .accessibilityLabel(text["guitar.capoTitle"])
                if !model.pro { ProTag() }
            }
            if model.allowed.capo == nil, let why = model.shown?.capoFact {
                Text(why).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// «Авто», with the fret music-core chose for the version shown.
    private var autoCapo: String {
        guard let shown = model.shown, shown.capo.auto else { return text["guitar.capoAuto"] }
        return text.format("guitar.capoAutoChosen", shown.capo.fret == 0 ? text["guitar.capoNone"] : text.format("guitar.capoFret", String(shown.capo.fret)))
    }

    /// One field of the choice changed, handed to the screen (`GuitarViewModel.choose` weighs it against what shows).
    private func change<Value>(_ set: @escaping (inout GuitarChoice, Value) -> Void) -> (Value) -> Void {
        { value in choose { set(&$0, value) } }
    }

    private func caption(_ key: String) -> some View {
        Text(text[key]).dsType(.overline).foregroundStyle(Color.ds("ink-2"))
    }
}
