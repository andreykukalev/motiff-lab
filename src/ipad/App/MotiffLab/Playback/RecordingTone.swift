/// Which of a recording's sounds stand out, the low or the high («EQ», brief 4.13.11; canvas ZV-16): one number from −100,
/// the bass, to 100, the high notes, 0 as recorded. It only makes the other side quieter, never one side louder, so
/// nothing ever sounds distorted; and the other side is still there at the very end.
struct RecordingTone: Equatable, Sendable {
    static let range = -100...100
    /// How far VoiceOver's one swipe moves it.
    static let step = 20
    static let asRecorded = RecordingTone(0)
    /// How much quieter the other side is at the end of the slider, in decibels.
    static let most: Float = 24
    /// Where the low side ends and the high begins, in Hz: a little over middle C.
    static let middle: Float = 330

    let value: Int

    /// The nearest in the range.
    init(_ value: Int) {
        self.value = min(Self.range.upperBound, max(Self.range.lowerBound, value))
    }

    /// What the low side and the high side lose, in decibels: 0 or less.
    var low: Float { value > 0 ? -Self.most * Float(value) / 100 : 0 }
    var high: Float { value < 0 ? Self.most * Float(value) / 100 : 0 }
}
