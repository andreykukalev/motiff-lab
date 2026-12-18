import Foundation

/// What the overview strip says (kit rules, «Курсор звука, место и что звучит», «Полоса всей пьесы»; canvas C-01…C-08;
/// brief 6.8.4 item 13), from the bars alone, so it is tested without a screen (PolkaStripWordsTests). At its left the
/// place with its bar count («Место · такты 10–13 · 4 такта») and what sounds of it: the place round or once, the bars
/// that sound with «Такт до места» («Звучит по кругу · такты 9–13 · 5 тактов»), or where the cursor stands to them
/// («Курсор за местом, повтор ждёт»); at its right the cursor's bar of the piece's («такт 9», «из 106 тактов»); for
/// VoiceOver the bars on screen («На экране такты 1–29 из 106»).
struct PolkaStripWords {
    /// A line of the words at the strip's left: what it names, quiet, and the bars it names, strong; or words alone.
    struct Line: Equatable {
        var name: String
        var bars: String?
    }

    /// Where the one cursor stands to what sounds.
    enum Cursor: Equatable {
        case inside, before, after

        /// The cursor at `tick` to what sounds (`sounding`, the playback model's selection: the place, with the bar
        /// before it while «Такт до места» is on); inside with nothing chosen, where the whole piece sounds.
        static func of(_ tick: Double, in sounding: Range<Double>?) -> Cursor {
            guard let sounding, !sounding.contains(tick) else { return .inside }
            return tick < sounding.lowerBound ? .before : .after
        }
    }

    var place: Line
    var sound: Line
    /// What sounds starts before the place: «Такт до места» on (the second line's hatched swatch).
    var leads: Bool
    /// The right slot: the cursor's bar («такт 9», «затакт», E-strip-5) and the piece's bars («из 106 тактов»); nil before the
    /// beats are read (E-strip-2).
    var cursorBar: String?
    var ofBars: String?
    /// The bars on screen of the piece's, VoiceOver's value; nil before the pages and the beats are read.
    var inView: String?
    /// Under the track: its first bar and its last.
    var ends: (first: String, last: String)?

    /// The words for the place of bars `place` (nil: none chosen, E-strip-1), what sounds of it when it starts before the
    /// place (`sounds`, «Такт до места»), whether it repeats, where the `cursor` stands to what sounds and the bar it is
    /// in, the bars on screen (`inView`) and the piece's bars (`piece`, nil before the beats are read).
    init(place: ClosedRange<Int>?, sounds: ClosedRange<Int>?, repeating: Bool, cursor: Cursor, cursorBar: Int?,
         inView: ClosedRange<Int>?, piece: ClosedRange<Int>?, text: UIText) {
        func span(_ bars: ClosedRange<Int>) -> String {
            text.format("polkaPiece.strip.span", barsText(bars.lowerBound, bars.upperBound, text), text.count("polkaPiece.barCount", bars.count))
        }
        if let place {
            self.place = Line(name: text["polkaPiece.strip.place"], bars: span(place))
            sound = Self.sound(sounds.map(span), repeating: repeating, cursor: cursor, text: text)
        } else {
            self.place = Line(name: text["polkaPiece.strip.noPlace"])
            sound = Line(name: text["polkaPiece.strip.piece"])
        }
        leads = place != nil && sounds != nil && cursor == .inside
        self.cursorBar = cursorBar.map { barsText($0, $0, text) }
        ofBars = piece.map { text.count("polkaPiece.strip.of", $0.upperBound) }
        if let inView, let piece {
            self.inView = text.format("polkaPiece.strip.inView", barsText(inView.lowerBound, inView.upperBound, text), String(piece.upperBound))
        }
        ends = piece.map { (first: String(max($0.lowerBound, 1)), last: String($0.upperBound)) }
    }

    /// What sounds of a place: the cursor outside it says what Play does from there (round: the repeat waits behind
    /// the cursor or takes it in; once: it sounds from the cursor), inside it the place round or once, with the bars
    /// that sound when they are more than the place (`sounds`).
    private static func sound(_ sounds: String?, repeating: Bool, cursor: Cursor, text: UIText) -> Line {
        switch (cursor, repeating) {
        case (.before, true):
            return Line(name: text["polkaPiece.strip.before"])
        case (.after, true):
            return Line(name: text["polkaPiece.strip.after"])
        case (.before, false), (.after, false):
            return Line(name: text["polkaPiece.strip.outside"])
        case (.inside, _):
            guard let sounds else { return Line(name: text[repeating ? "polkaPiece.strip.roundPlace" : "polkaPiece.strip.oncePlace"]) }
            return Line(name: text[repeating ? "polkaPiece.strip.round" : "polkaPiece.strip.once"], bars: sounds)
        }
    }
}
