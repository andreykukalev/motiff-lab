import SwiftUI

// What a recording's notes are written by (v1.8 з-6, decision record 0037 section 1): the piece's Notes their bars are
// taken from («Опора») and what the player entered (metre, tempo, pickup), as the fields of sources.notes.hear and
// sources.notes.frame, and the controls that choose them in «Распознать» and in the recording notes' ⓘ. Which bars come
// of them is music-core's; nothing here works out bars, tempo or a frame.

/// The metre, tempo and pickup the player entered for a recording; each nil (or a pickup of 0) when not entered.
struct FrameEntry: Equatable, Sendable {
    var signature: String?
    var quarterNotesPerMinute: Int?
    /// In 16ths, as music-core takes it.
    var pickup = 0

    /// The metres music-core lays a recording's bars in (`BarGrid.Signatures`, the "signature" it accepts).
    static let signatures = ["2/4", "3/4", "4/4", "3/8", "6/8"]

    init(signature: String? = nil, quarterNotesPerMinute: Int? = nil, pickup: Int = 0) {
        self.signature = signature
        self.quarterNotesPerMinute = quarterNotesPerMinute
        self.pickup = pickup
    }

    /// As music-core answered it ("frame"'s "entered"; null for nothing entered).
    init(_ entered: RecordingFrameAnswer.Frame.Entered?) {
        self.init(signature: entered?.signature, quarterNotesPerMinute: entered?.quarterNotesPerMinute, pickup: entered?.pickup ?? 0)
    }

    var isEmpty: Bool { signature == nil && quarterNotesPerMinute == nil && pickup == 0 }

    /// "entered" ({"signature", "quarterNotesPerMinute", "pickup"}), each field only when entered; {} for nothing.
    var fields: [String: Any] {
        var fields: [String: Any] = [:]
        if let signature { fields["signature"] = signature }
        if let quarterNotesPerMinute { fields["quarterNotesPerMinute"] = quarterNotesPerMinute }
        if pickup > 0 { fields["pickup"] = pickup }
        return fields
    }

    /// The longest pickup: a 16th less than a bar of the metre entered, else of 4/4 (E-frame-3).
    var longestPickup: Int {
        let parts = (signature ?? "4/4").split(separator: "/").compactMap { Int($0) }
        guard parts.count == 2, parts[1] > 0 else { return 15 }
        return max(parts[0] * 16 / parts[1] - 1, 0)
    }

    /// The tempo typed: digits only, nil when empty or 0 (E-frame-2: not entered).
    static func tempo(typed: String) -> Int? {
        Int(String(typed.filter { $0.isASCII && $0.isNumber }.prefix(3))).flatMap { $0 > 0 ? $0 : nil }
    }
}

/// «Опора» and what was entered, for a recording heard (sources.notes.hear).
struct FrameChoice: Equatable, Sendable {
    /// The piece's Notes the bars are taken from; nil for «Без опоры».
    var reference: String?
    var entered = FrameEntry()

    /// The Notes that can be the frame before a recording is heard: the piece's Notes that are not heard in a recording nor a
    /// version, by the name the sheet shows them under, the working ones first (music-core's `frame` answers them as
    /// "offered" only for Notes already heard, so the sheet lists them from the sources).
    static func offered(_ layers: SourceLayers, text: UIText) -> [RecordingFrameAnswer.Frame.Offered] {
        let all = layers.notes
            .filter { $0.role != "version" && !$0.isHeard }
            .map { RecordingFrameAnswer.Frame.Offered(id: $0.id, name: layers.title(of: $0, text), working: $0.isWorking) }
        return all.filter(\.working) + all.filter { !$0.working }
    }

    /// What «Опора» is first (0037; lead's decision 2 of the 1.8 plan): the working Notes when they can be the frame;
    /// none when the working notes are heard themselves or the piece has none (E-frame-1).
    static func standard(_ offered: [RecordingFrameAnswer.Frame.Offered]) -> String? {
        offered.first(where: \.working)?.id
    }

    /// The fields sources.notes.hear takes beside the recording's: "reference" when Notes are chosen and "entered" when
    /// anything is; none for «Без опоры» with nothing entered, the bars guessed as before (0016).
    var fields: [String: Any] {
        var fields: [String: Any] = [:]
        if let reference { fields["reference"] = reference }
        if !entered.isEmpty { fields["entered"] = entered.fields }
        return fields
    }
}

/// «Опора ▾»: the Notes to take the bars from, or «Без опоры».
struct FrameReferencePicker: View {
    @Binding var reference: String?
    let offered: [RecordingFrameAnswer.Frame.Offered]
    let text: UIText

    var body: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Text(text["frame.reference"]).dsType(.label).foregroundStyle(Color.ds("ink-2"))
            Menu {
                ForEach(offered) { notes in
                    Button { reference = notes.id } label: {
                        if reference == notes.id { Label(notes.name, image: "ic-check") } else { Text(notes.name) }
                    }
                }
                Divider()
                Button { reference = nil } label: {
                    if reference == nil { Label(text["frame.referenceNone"], image: "ic-check") } else { Text(text["frame.referenceNone"]) }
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

    private var shown: String {
        offered.first { $0.id == reference }?.name ?? text["frame.referenceNone"]
    }
}

/// «Размер, темп, затакт»: optional, folded until opened; empty fields mean nothing entered (0037 section 1, case 2).
struct FrameEntryFields: View {
    @Binding var entry: FrameEntry
    let text: UIText
    @State private var open = false
    @State private var typed = ""

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                signature
                tempo
                PageStepper(label: text["frame.pickup"], spoken: text["frame.pickup"], value: entry.pickup, range: 0...entry.longestPickup,
                            shown: entry.pickup == 0 ? text["frame.pickupNone"] : text.count("frame.pickupSixteenths", entry.pickup)) { by in
                    entry.pickup = min(max(entry.pickup + by, 0), entry.longestPickup)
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
                ForEach(FrameEntry.signatures, id: \.self) { metre in Button(metre) { pick(metre) } }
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
        entry.pickup = min(entry.pickup, entry.longestPickup)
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
