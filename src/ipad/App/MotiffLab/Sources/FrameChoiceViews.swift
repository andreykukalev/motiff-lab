import SwiftUI

/// «Опора ▾»: the Notes to take the bars from, or «Без опоры» where the bars can be by the recording instead.
struct FrameReferencePicker: View {
    @Binding var reference: String?
    let offered: [RecordingFrameAnswer.Offered]
    /// «Без опоры» listed: in «Распознать»; not in ⓘ, where «Такты и ритм» switched off is it.
    var offersNone = true
    let text: UIText

    var body: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Text(text["frame.reference"]).dsType(.label).foregroundStyle(Color.ds("ink-2"))
            Menu {
                ForEach(Self.choices(offered, offersNone: offersNone), id: \.self) { id in
                    if id == nil { Divider() }
                    Button { reference = id } label: {
                        if reference == id { Label(name(id), image: "ic-check") } else { Text(name(id)) }
                    }
                }
            } label: {
                HStack(spacing: CGFloat.ds("s-1")) {
                    Text(shown).dsType(.label).foregroundStyle(Color.ds("ink")).lineLimit(1)
                    Icon(name: "chevd", size: CGFloat.ds("icon-s")).foregroundStyle(Color.ds("ink-2"))
                }
                .frame(minHeight: CGFloat.ds("h-touch"))
                .contentShape(Rectangle())
            }
            .accessibilityLabel(text["frame.reference"])
            .accessibilityValue(shown)
            .accessibilityHint(text["frame.referenceHint"])
        }
    }

    /// What the menu lists: the Notes offered, then «Без опоры» (nil) when it is offered; in ⓘ never nil (E-frame-5).
    nonisolated static func choices(_ offered: [RecordingFrameAnswer.Offered], offersNone: Bool) -> [String?] {
        offered.map(\.id) + (offersNone ? [nil] : [])
    }

    private var shown: String { name(reference) }

    private func name(_ id: String?) -> String {
        offered.first { $0.id == id }?.name ?? text["frame.referenceNone"]
    }
}

/// «Размер, темп, затакт»: optional, folded until opened; empty fields mean nothing entered (0037 section 1, case 2).
struct FrameEntryFields: View {
    @Binding var entry: FrameEntry
    /// The metres music-core takes ("signatures" of the `frame` call).
    let signatures: [RecordingFrameAnswer.Signature]
    let text: UIText
    @State private var open = false
    @State private var typed = ""

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                signature
                tempo
                PageStepper(label: text["frame.pickup"], spoken: text["frame.pickup"], value: entry.pickup, range: 0...entry.longestPickup(in: signatures),
                            // E-frame-8: none is not entered, as an empty metre or tempo; it is sent so.
                            shown: entry.pickup == 0 ? text["frame.notEntered"] : text.count("frame.pickupSixteenths", entry.pickup)) { by in
                    entry.pickup = min(max(entry.pickup + by, 0), entry.longestPickup(in: signatures))
                }
            }
            .padding(.top, CGFloat.ds("s-2"))
        } label: {
            Text(text["frame.entered"]).dsType(.label).foregroundStyle(Color.ds("ink"))
        }
        .tint(Color.ds("ink-2"))
        // Entered before (the ⓘ) shows open with its values; the field shows the tempo music-core keeps.
        .onAppear {
            open = open || !entry.isEmpty
            typed = entry.quarterNotesPerMinute.map(String.init) ?? ""
        }
    }

    private var signature: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Text(text["frame.signature"]).dsType(.label).foregroundStyle(Color.ds("ink-2"))
            Menu {
                Button(text["frame.notEntered"]) { pick(nil) }
                ForEach(signatures, id: \.signature) { metre in Button(metre.signature) { pick(metre.signature) } }
            } label: {
                HStack(spacing: CGFloat.ds("s-1")) {
                    Text(entry.signature ?? text["frame.notEntered"]).dsType(.label).foregroundStyle(Color.ds("ink"))
                    Icon(name: "chevd", size: CGFloat.ds("icon-s")).foregroundStyle(Color.ds("ink-2"))
                }
                .frame(minHeight: CGFloat.ds("h-touch"))
                .contentShape(Rectangle())
            }
            .accessibilityLabel(text["frame.signature"])
            .accessibilityValue(entry.signature ?? text["frame.notEntered"])
        }
    }

    /// E-frame-3: a shorter metre shortens a pickup longer than its bar allows.
    private func pick(_ metre: String?) {
        entry.signature = metre
        entry.pickup = min(entry.pickup, entry.longestPickup(in: signatures))
    }

    private var tempo: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Text(text["frame.tempo"]).dsType(.label).foregroundStyle(Color.ds("ink-2"))
            TextField(text["frame.notEntered"], text: $typed)
                .keyboardType(.numberPad)
                .dsType(.label)
                .monospacedDigit()
                .padding(.horizontal, CGFloat.ds("s-2"))
                .frame(width: CGFloat.ds("s-8") * 2, height: CGFloat.ds("h-control"))
                .overlay(RoundedRectangle(cornerRadius: CGFloat.ds("r-s")).strokeBorder(Color.ds("hairline-strong")))
                .accessibilityLabel(text["frame.tempo"])
                .onChange(of: typed) { _, now in
                    entry.quarterNotesPerMinute = FrameEntry.tempo(typed: now)
                }
        }
    }
}
