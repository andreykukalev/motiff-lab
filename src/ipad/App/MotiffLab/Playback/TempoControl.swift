import SwiftUI

// The tempo's views (the old interface, v2.0 stage 0, docs/v20-kept-layer.md): the pill's tempo, its item in «⋯» and its
// popover. The tempo and the piece's tempo they show are Tempo.swift, their words PlaybackWords.swift.

/// The pill's tempo (#511 section 17; version 0.5.5, #521 section 12): the piece tempo, with the playback pace beside it
/// when it is not 100 % ("♩ = 92 · 80%"), and in its popover two separate sections: the piece tempo, typed by a tap on its
/// number, which the score's mark shows; and the playback pace, a percentage with its own − slider + (by 1 %, held to
/// repeat) and coarse steps, which changes only the speed heard (tempo × pace). It observes only the tempo, so it stays
/// open and works while playing; it closes with ✕ or a tap on the notes.
struct TempoControl: View, Equatable {
    @ObservedObject private var tempo: TempoSetting
    private let text: UIText
    /// The piece tempo the player typed, in quarter notes a minute, or nil to clear theirs.
    private let setPiece: (Int?) -> Void
    /// What the pill's drawing compares (`.equatable()`): the same tempo in the same language is not drawn again.
    private let identity: ObjectIdentifier
    private let language: String
    @State private var open = false

    init(tempo: TempoSetting, text: UIText, setPiece: @escaping (Int?) -> Void) {
        _tempo = ObservedObject(wrappedValue: tempo)
        self.text = text
        self.setPiece = setPiece
        identity = ObjectIdentifier(tempo)
        language = text.language
    }

    nonisolated static func == (lhs: TempoControl, rhs: TempoControl) -> Bool {
        lhs.identity == rhs.identity && lhs.language == rhs.language
    }

    var body: some View {
        Button {
            open.toggle()
        } label: {
            HStack(spacing: 6) {
                // The dial (docs/ui-conventions.md): the kit's `tempo`, a triangle with a stroke, read as a warning beside
                // the metronome's own triangle (v1.11 plan item 3).
                Icon(name: "dial")
                // The widest it can read, «♩ = 888 · 888 %», holds the width, as the place's «888.88» does: a pace or a tempo
                // set in its popover never changes the pill's size, so the pill keeps its room and the popover stays.
                Text(verbatim: widest)
                    .monospacedDigit()
                    .hidden()
                    .overlay(alignment: .leading) {
                        Text(label).monospacedDigit()
                    }
            }
        }
        .buttonStyle(DSItemStyle(on: open || tempo.percent != 100))
        .accessibilityLabel(tempo.spoken(text))
        .tempoPopover(isPresented: $open, tempo: tempo, text: text, setPiece: setPiece)
    }

    /// The piece tempo as the score marks it («♩ = 92», with the pace «· 80 %»); with no piece tempo, the pace named as the
    /// tempo («Темп 100 %», v1.13: a bare «100%» beside the dial said nothing of what it is).
    private var label: String {
        tempo.reading?.pillText(at: tempo.percent, text) ?? text.format("pill.tempoPace", String(tempo.percent))
    }

    /// The widest `label` can be: three digits for the piece tempo and for the pace (TempoReading.canSet, percentRange).
    private var widest: String {
        tempo.reading.map { text.format("tempoControl.reading", $0.pieceText(beats: "888"), "888") } ?? text.format("pill.tempoPace", "888")
    }
}

/// The tempo as an item of the pill's «⋯» while the pill has no room for it (finding 22): its words with the piece tempo
/// and the pace; a press opens the tempo's popover at «⋯».
struct TempoMenuItem: View {
    @ObservedObject var tempo: TempoSetting
    let text: UIText
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            Label(tempo.spoken(text), image: "ic-dial")
        }
    }
}

extension View {
    /// The tempo's popover under this view: the pill's tempo, or its «⋯» while the tempo is in it (finding 22). It closes
    /// with its ✕ or a tap on the notes.
    func tempoPopover(isPresented: Binding<Bool>, tempo: TempoSetting, text: UIText, setPiece: @escaping (Int?) -> Void) -> some View {
        stripPopover(isPresented: isPresented) {
            TempoPanel(tempo: tempo, text: text, setPiece: setPiece) { isPresented.wrappedValue = false }
                .padding(CGFloat.ds("s-4"))
                .frame(width: 420, alignment: .leading)
                .presentationCompactAdaptation(.popover)
        }
    }
}

/// The popover's content: the piece tempo, then the playback pace, each a section of its own.
private struct TempoPanel: View {
    private enum Typing { case piece, pace }

    @ObservedObject var tempo: TempoSetting
    let text: UIText
    let setPiece: (Int?) -> Void
    let close: () -> Void
    @State private var typing: Typing?
    @State private var typed = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-3")) {
            HStack {
                Text(text["tempoControl.title"]).dsType(.heading).foregroundStyle(Color.ds("ink"))
                Spacer()
                Button(action: close) { Icon(name: "close") }
                    .buttonStyle(DSIconItemStyle())
                    .accessibilityLabel(text["tempoControl.close"])
            }
            if let reading = tempo.reading {
                pieceSection(reading)
                Divider().overlay(Color.ds("hairline"))
            }
            paceSection
        }
    }

    /// «Темп пьесы»: the musical tempo, the score's mark; a tap on the number types a new one.
    private func pieceSection(_ reading: TempoReading) -> some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text["tempoControl.pieceTempo"]).overline()
            if typing == .piece {
                pieceEntry(reading)
            } else {
                bigNumber(Text(verbatim: reading.pieceText), caption: reading.pieceCaption(text),
                          label: text["tempoControl.typePiece"]) { start(.piece) }
            }
        }
    }

    /// «Скорость игры»: the percentage of the piece tempo heard, with its slider and steps; the piece tempo stays.
    private var paceSection: some View {
        VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            Text(text["tempoControl.pace"]).overline()
            if typing == .pace {
                paceEntry
            } else {
                bigNumber(Text(verbatim: String(tempo.percent)) + Text(verbatim: "%").font(DSType.title.token.font).foregroundStyle(Color.ds("ink-2")),
                          caption: tempo.reading?.heardText(at: tempo.percent).map { text.format("tempoControl.paceHeard", $0) }
                              ?? text["tempoControl.percentCaption"],
                          label: text["tempoControl.typePercent"]) { start(.pace) }
            }
            // E-ramp-3: the pace moves by itself while the loop speeds up, and a change here ends that; say so before it.
            if let ramp = tempo.ramp {
                Text(text.format("ramp.panelNote", String(ramp.ramp.target)))
                    .dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
            }
            fine
            coarse
        }
    }

    private func bigNumber(_ value: Text, caption: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-1")) {
                value.font(DesignTokens.font(weight: 600, size: DSType.display.token.size, relativeTo: .largeTitle))
                    .monospacedDigit().foregroundStyle(Color.ds("ink"))
                Text(caption).dsType(.caption).foregroundStyle(Color.ds("ink-2")).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CGFloat.ds("s-3"))
            .padding(.vertical, CGFloat.ds("s-2"))
            .background(Color.ds("surface"), in: RoundedRectangle(cornerRadius: CGFloat.ds("r-m")))
            .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-m")).strokeBorder(Color.ds("hairline")))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(caption)
    }

    private func field(_ label: String) -> some View {
        TextField("", text: $typed)
            .keyboardType(.numberPad)
            .font(DSType.title.token.font)
            .monospacedDigit()
            .focused($focused)
            .onSubmit(enter)
            .padding(.horizontal, CGFloat.ds("s-2"))
            .frame(height: CGFloat.ds("h-control"))
            .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-s")).strokeBorder(Color.ds("hairline-strong")))
            .accessibilityLabel(label)
            .onAppear { focused = true }
            // A tap beside the field puts the keyboard away (Typing): the number typed is taken as Done takes it and the
            // number shows again, so a tap on it brings a field with its keyboard back (v1.7.2: a field left without
            // the keyboard showed only its cursor, and Done raced the keyboard going away).
            .onChange(of: focused) { _, now in
                guard !now, typing != nil else { return }
                enter()
                typing = nil
            }
    }

    /// The piece tempo typed in beats a minute ("♩ = 92"; dotted quarters in 6/8), kept with the piece and marked on the
    /// score; the pace stays, so the speed heard follows it. The player's own can be cleared back to the piece's.
    private func pieceEntry(_ reading: TempoReading) -> some View {
        let value = Int(typed.trimmingCharacters(in: .whitespaces))
        return VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
            HStack(spacing: CGFloat.ds("s-2")) {
                Text("\(reading.note) =").foregroundStyle(Color.ds("ink-2"))
                field(reading.beatsCaption(text))
                Button(text["tempoControl.done"], action: enter)
                    .buttonStyle(DSButtonStyle(kind: .primary, compact: true))
                    .disabled(value.map { !reading.canSet($0) } ?? true)
                Button(text["tempoControl.cancel"]) { typing = nil }
                    .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
            }
            if let own = reading.ownBeats {
                Button(text.format("tempoControl.resetTo", reading.note, String(own))) {
                    typing = nil
                    setPiece(nil)
                }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
            }
        }
        .keepsTyping()
    }

    private var paceEntry: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            field(text["tempoControl.percent"])
            Text(verbatim: "%").dsType(.caption).foregroundStyle(Color.ds("ink-2"))
            Button(text["tempoControl.done"], action: enter).buttonStyle(DSButtonStyle(kind: .primary, compact: true))
        }
        .keepsTyping()
    }

    /// − slider + in 1 % steps; a held − or + steps again and again. Only the pace.
    private var fine: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            stepButton("−", by: -1, label: text["tempoControl.slower"],
                       disabled: tempo.percent <= TempoReading.percentRange.lowerBound)
            Slider(value: Binding(get: { Double(tempo.percent) }, set: { tempo.percent = Int($0.rounded()) }),
                   in: Double(TempoReading.percentRange.lowerBound)...Double(TempoReading.percentRange.upperBound), step: 1)
                .tint(Color.ds("accent"))
                .accessibilityLabel(text["tempoControl.percent"])
            stepButton("+", by: 1, label: text["tempoControl.faster"],
                       disabled: tempo.percent >= TempoReading.percentRange.upperBound)
        }
    }

    private func stepButton(_ sign: String, by step: Int, label: String, disabled: Bool) -> some View {
        Button { tempo.percent += step } label: {
            Text(sign)
                .font(DSType.title.token.font)
                .foregroundStyle(Color.ds("ink"))
                .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
                .background(Color.ds("surface-2"), in: Circle())
                .overlay(Circle().strokeBorder(Color.ds("hairline-strong")))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .buttonRepeatBehavior(.enabled)
        .disabled(disabled)
        .opacity(disabled ? 0.38 : 1)
        .accessibilityLabel(label)
    }

    private var coarse: some View {
        HStack(spacing: CGFloat.ds("s-1")) {
            ForEach(TempoReading.steps, id: \.self) { step in
                Button(String(step)) { tempo.percent = step }
                    .buttonStyle(DSChipStyle(on: tempo.percent == step))
                    .accessibilityAddTraits(tempo.percent == step ? .isSelected : [])
            }
            Text("%").dsType(.caption).foregroundStyle(Color.ds("ink-3")).accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["tempoControl.steps"])
    }

    private func start(_ kind: Typing) {
        typed = kind == .pace ? String(tempo.percent) : tempo.reading.map { String($0.startBeats) } ?? ""
        typing = kind
    }

    /// The pace typed is kept within 25 to 150 %; the piece tempo typed is set when music-core takes it (20 to 300
    /// quarter notes a minute) and differs from the one in force.
    private func enter() {
        let kind = typing
        guard let value = Int(typed.trimmingCharacters(in: .whitespaces)), value > 0 else { return }
        switch kind {
        case .piece:
            guard let reading = tempo.reading, reading.canSet(value) else { return }
            typing = nil
            if value != reading.startBeats { setPiece(reading.quarterNotes(value)) }
        case .pace:
            typing = nil
            tempo.percent = value
        case nil:
            break
        }
    }
}
