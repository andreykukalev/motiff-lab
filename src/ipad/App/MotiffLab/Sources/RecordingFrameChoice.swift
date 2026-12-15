import Foundation

// What a recording's notes are written by (v1.8 з-6, decision record 0037 section 1): the piece's Notes their bars are
// taken from («Опора») and what the player entered (metre, tempo, pickup), as the fields of sources.notes.hear and
// sources.notes.frame; the controls that choose them in «Распознать» and in the recording notes' ⓘ are in
// FrameChoiceViews.swift. Which bars come of them is music-core's; nothing here works out bars, tempo or a frame.

/// The metre, tempo and pickup the player entered for a recording; each nil (or a pickup of 0) when not entered.
struct FrameEntry: Equatable, Sendable {
    var signature: String?
    var quarterNotesPerMinute: Int?
    /// In 16ths, as music-core takes it.
    var pickup = 0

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

    /// The longest pickup the stepper offers: a 16th short of the bar music-core gives the metre entered, else of the
    /// longest it offers, as it refuses a pickup of a bar or longer (E-frame-3).
    func longestPickup(in signatures: [RecordingFrameAnswer.Signature]) -> Int {
        let bar = signatures.first { $0.signature == signature }?.sixteenths ?? signatures.map(\.sixteenths).max() ?? 0
        return max(bar - 1, 0)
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

    /// What «Опора» is first among the Notes music-core offers (0037; lead's decisions 2 of the 1.8 plan and of з-6): the
    /// working Notes when they can be the frame, else, the working notes heard in a recording themselves, the first Notes
    /// offered (a PDF's or MusicXML); none («Без опоры») only when the piece has no Notes to offer (E-frame-1).
    static func standard(_ offered: [RecordingFrameAnswer.Offered]) -> String? {
        (offered.first(where: \.working) ?? offered.first)?.id
    }

    /// «Опора» once music-core's offer is read again: what it is first on the first read; after, the player's pick while it
    /// is still offered, «Без опоры» too (E-frame-9), and what it is first once the Notes picked left the piece (E-frame-10).
    static func kept(_ picked: String?, first: Bool, offered: [RecordingFrameAnswer.Offered]) -> String? {
        if first { return standard(offered) }
        guard let picked, !offered.contains(where: { $0.id == picked }) else { return picked }
        return standard(offered)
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
