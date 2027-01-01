import SwiftUI

/// The line over the shelf of the whole piece: that the musician has no sections yet, with the two ways to have them (canvas B-16), and while they mark them
/// what to do, or the section chosen, in the panel at the foot (PolkaFootPanel; VP-05…VP-09).
struct PolkaWholeFoot: View {
    let session: PolkaPieceSession
    @Binding var panel: PolkaPieceScreen.Panel?
    @ObservedObject var structure: PolkaStructure
    @ObservedObject var own: PolkaOwnReading
    @ObservedObject var marking: PolkaSectionMarking
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.dynamicTypeSize) private var typeSize

    init(session: PolkaPieceSession, panel: Binding<PolkaPieceScreen.Panel?>) {
        self.session = session
        _panel = panel
        structure = session.offers.structure
        own = session.offers.structure.own
        marking = session.offers.structure.marking
    }

    private var text: UIText { session.text }

    var body: some View {
        if marking.on {
            marks.polkaAboveKeyboard()
        } else if panel == nil, structure.answer != nil, own.sections.isEmpty {
            line(HStack(spacing: PolkaSpace.lg) {
                PolkaMissingLine(words: text["polkaPiece.sections.none"])
                PolkaSectionWays(session: session, panel: $panel, place: .screen, signs: true)
                Spacer(minLength: 0)
            })
        }
    }

    /// The panel of the marking (canvas VP-05): what it is, its line, and its own steps and ×. In a narrow window, and with the largest texts, the line
    /// has a row of its own (kit rules, «Панель карандаша»: «В узком окне два ряда»).
    private var marks: some View {
        PolkaFootPanel {
            if width == .compact || typeSize.isAccessibilitySize {
                HStack(spacing: PolkaSpace.md) {
                    sign
                    Spacer(minLength: 0)
                    steps
                }
                .frame(minHeight: PolkaSize.reach)
                sections.padding(.horizontal, PolkaSpace.sm).frame(minHeight: PolkaSize.reach)
            } else {
                HStack(spacing: PolkaSpace.md) {
                    sign
                    sections
                    steps
                }
                .frame(minHeight: PolkaSize.reach)
            }
        }
        .accessibilityLabel(text["polkaPiece.sections"])
        .accessibilityIdentifier("ml-sections-panel")
    }

    private var sign: some View {
        HStack(spacing: PolkaSpace.sm) {
            PolkaIcon(.section, size: PolkaMeasure.iconMedium)
            Text(text["polkaPiece.sections"]).polkaText(PolkaType.label).lineLimit(1)
        }
        .foregroundStyle(PolkaColor.ink)
        .padding(.leading, PolkaSpace.sm)
        .accessibilityHidden(true)
    }

    private var sections: some View {
        PolkaSectionLine(marking: marking, own: own, session: session).frame(maxWidth: .infinity)
    }

    private var steps: some View {
        HStack(spacing: 0) {
            PolkaCapsuleSteps(undo: .init(can: own.canUndo) { marking.step(redo: false) }, redo: .init(can: own.canRedo) { marking.step(redo: true) }, text: text)
            PolkaCapsuleButton(icon: .x, title: text["polkaPiece.sections.done.spoken"], action: marking.end).accessibilityIdentifier("ml-sections-done")
        }
    }

    private func line(_ content: some View) -> some View {
        content
            .padding(.horizontal, PolkaSpace.xxxl)
            .frame(maxWidth: .infinity, minHeight: PolkaMeasure.wholeFoot, alignment: .leading)
            .background(PolkaColor.paper)
            .polkaCatches()
    }
}

/// How the musician comes by sections of their own: they mark them, or look at the app's version, where there is one (canvas VP-01, VP-17, B-16).
struct PolkaSectionWays: View {
    let session: PolkaPieceSession
    @Binding var panel: PolkaPieceScreen.Panel?
    @ObservedObject var structure: PolkaStructure
    let place: PolkaButtonStyle.Place
    let signs: Bool

    init(session: PolkaPieceSession, panel: Binding<PolkaPieceScreen.Panel?>, place: PolkaButtonStyle.Place, signs: Bool = false) {
        self.session = session
        _panel = panel
        structure = session.offers.structure
        self.place = place
        self.signs = signs
    }

    var body: some View {
        PolkaFlow(spacing: PolkaSpace.sm, lineSpacing: PolkaSpace.sm) {
            button(structure.own.sections.isEmpty ? "polkaPiece.sections.mark" : "polkaPiece.sections.change", .section, mark)
                .accessibilityIdentifier("ml-sections-mark")
            if structure.guess != nil {
                button("polkaPiece.sections.guess", .spark) { panel = .sectionGuess }.accessibilityIdentifier("ml-sections-guess")
            }
        }
    }

    private func button(_ title: String, _ icon: PolkaIconName, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            HStack(spacing: PolkaSpace.sm) {
                if signs { PolkaIcon(icon, size: PolkaMeasure.iconMedium).accessibilityHidden(true) }
                Text(session.text[title]).lineLimit(1)
            }
        }
        .buttonStyle(.polka(.normal, place: place))
    }

    /// The marking begins, with the panel closed and the bars round the notes there.
    private func mark() {
        guard session.piece.triesChange() else { return }
        panel = nil
        session.tools.panels.bringBack()
        structure.marking.begin()
    }
}

/// The line of the marking: what to touch, or the chosen section with its name and its way out, or the name being written.
private struct PolkaSectionLine: View {
    @ObservedObject var marking: PolkaSectionMarking
    /// The addresses and the names are its sections', which a step back changes too.
    @ObservedObject var own: PolkaOwnReading
    let session: PolkaPieceSession
    @FocusState private var writing: Bool

    private var text: UIText { session.text }

    var body: some View {
        if let section = marking.section, let stands = marking.stands {
            HStack(spacing: PolkaSpace.md) {
                if marking.name != nil {
                    address(stands, section)
                    naming
                } else if let edge = marking.edge, !edge.led {
                    self.edge(edge)
                } else {
                    address(stands, section)
                    Button(action: marking.startNaming) {
                        HStack(spacing: PolkaSpace.sm) {
                            PolkaIcon(.pencil, size: PolkaMeasure.iconMedium).accessibilityHidden(true)
                            Text(text["polkaPiece.sections.name"]).lineLimit(1)
                        }
                    }
                    .buttonStyle(.polka(.normal))
                    .accessibilityIdentifier("ml-section-name")
                    Button(text["polkaPiece.sections.remove"], action: marking.remove).buttonStyle(.polka(.normal)).accessibilityIdentifier("ml-section-remove")
                    Spacer(minLength: 0)
                }
            }
        } else {
            Text(text["polkaPiece.sections.hint"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                .frame(maxWidth: .infinity)
        }
    }

    private func address(_ stands: Range<Double>, _ section: OwnReadingAnswer.Section) -> some View {
        let bars = session.player.barBeats.address(of: stands)
        return Text(bars?.text ?? section.address).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.ink).lineLimit(1).fixedSize()
            .accessibilityLabel(bars?.words(text) ?? section.addressSpoken)
    }

    /// The edge touched: the sections at its two sides, and the buttons that move it a note, for whom the drag is not.
    private func edge(_ edge: PolkaSectionMarking.Edge) -> some View {
        let sides = marking.sides(of: edge.from)
        return HStack(spacing: PolkaSpace.md) {
            step(.left, "polkaPiece.sections.edge.earlier", -1, from: edge.from)
            Text([sides.before?.text, sides.after?.text].compactMap { $0 }.joined(separator: " | ")).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.ink)
                .lineLimit(1)
                .accessibilityLabel([sides.before, sides.after].compactMap { $0?.words(text) }.joined(separator: ", "))
            step(.right, "polkaPiece.sections.edge.later", 1, from: edge.from)
            Spacer(minLength: 0)
        }
    }

    private func step(_ icon: PolkaIconName, _ title: String, _ by: Int, from tick: Double) -> some View {
        Button { marking.move(edge: tick, by: by, over: notes) } label: {
            PolkaIcon(icon, size: PolkaMeasure.iconMedium)
        }
        .buttonStyle(.polka(.normal, sides: PolkaSpace.md))
        .accessibilityLabel(text[title])
        .help(text[title])
    }

    private var notes: [Double] { session.tools.acts.beside?.picture.drawn?.bars.moments ?? [] }

    @ViewBuilder private var naming: some View {
        TextField(text["polkaPiece.sections.unnamed"], text: Binding(get: { marking.name ?? "" }, set: { marking.name = $0 }))
            .polkaText(PolkaType.handMark)
            .foregroundStyle(PolkaColor.pencil)
            .submitLabel(.done)
            .focused($writing)
            .onSubmit { marking.finishNaming() }
            .padding(.horizontal, PolkaSpace.lg)
            .polkaField(focused: writing, height: PolkaSize.field)
            .frame(maxWidth: PolkaMeasure.wholeNameField)
            .onAppear { writing = true }
            .accessibilityLabel(text["polkaPiece.sections.name.field"])
            .accessibilityIdentifier("ml-section-name-field")
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: PolkaSpace.sm) {
                ForEach(marking.names, id: \.self) { name in
                    Button { marking.finishNaming(name) } label: {
                        Text(name).polkaText(PolkaType.handMark.sized(PolkaMeasure.phraseName)).foregroundStyle(PolkaColor.pencil).lineLimit(1)
                            .padding(.horizontal, PolkaSpace.lg)
                            .frame(minHeight: PolkaSize.control)
                            .overlay { Capsule().strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
                    }
                    .buttonStyle(PolkaPressStyle(cornerRadius: PolkaSize.control / 2))
                    .accessibilityHint(text["polkaPiece.sections.name.again"])
                }
            }
        }
        .polkaScrollsInBar()
        Spacer(minLength: 0)
        Button(text["polkaPiece.sections.name.done"]) { marking.finishNaming() }.buttonStyle(.polka(.normal)).accessibilityIdentifier("ml-section-name-done")
    }
}
