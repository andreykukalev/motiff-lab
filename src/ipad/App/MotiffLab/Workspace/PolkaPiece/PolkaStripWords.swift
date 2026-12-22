import Foundation

/// What the whole-piece strip says (kit rules, «Лист на пюпитре»; canvas PS-03; brief 6.8.4 item 13, 4.4.3), from the
/// bars alone, so it is tested without a screen (PolkaStripWordsTests). Thin, the strip has no words. Open, one line
/// in numerals (kit, «Такты числами»): the place («10–13») and the cursor's position of the piece's bars («курсор 9.1
/// из 106»). For VoiceOver, whatever the strip's state, its value in words: the bars on screen («На экране такты 1–29
/// из 106»), the place with its bar count («Место, такты 10–13 · 4 такта») and what sounds of it: the place round or
/// once, the bars that sound with «+1 перед местом» («Звучит по кругу, такты 9–13 · 5 тактов»), or where the cursor
/// stands to them («Курсор за местом, повтор ждёт»), then the cursor's position and the pages in view.
struct PolkaStripWords {
    /// A part of VoiceOver's value: what it names and the bars it names; or words alone.
    struct Line: Equatable {
        var name: String
        var bars: String?
    }

    /// Where the one cursor stands to what sounds.
    enum Cursor: Equatable {
        case inside, before, after

        /// The cursor at `tick` to what sounds (`sounding`, the playback model's selection: the place, with the bar
        /// before it while «+1 перед местом» is on); inside with nothing chosen, where the whole piece sounds.
        static func of(_ tick: Double, in sounding: Range<Double>?) -> Cursor {
            guard let sounding, !sounding.contains(tick) else { return .inside }
            return tick < sounding.lowerBound ? .before : .after
        }
    }

    var place: Line
    var sound: Line
    /// The open strip's line: the place's bars and the cursor's position of the piece's bars («курсор 9.1 из 106», in
    /// a pickup «курсор 0.3 из 106», E-strip-5), with VoiceOver's words of both; the cursor's nil before the beats
    /// are read (E-strip-2).
    var line: PolkaStripLine
    /// The bars on screen of the piece's, first in VoiceOver's value; nil before the pages and the beats are read.
    var inView: String?

    /// The words for the place of bars `place` (nil: none chosen, E-strip-1), what sounds of it when it starts before the
    /// place (`sounds`, «+1 перед местом»), whether it repeats, where the `cursor` stands to what sounds and the beat it
    /// is at (`cursorAt`), the bars on screen (`inView`), the piece's bars (`piece`, nil before the beats are read)
    /// and the beat its pickup starts on (`pickupBeat`, for a place from the pickup: «0.3–4»).
    init(place: ClosedRange<Int>?, sounds: ClosedRange<Int>?, repeating: Bool, cursor: Cursor, cursorAt: BarBeat?,
         inView: ClosedRange<Int>?, piece: ClosedRange<Int>?, pickupBeat: Int?, text: UIText) {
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
        line = PolkaStripLine(name: nil, place: place.map { barsSpan($0.lowerBound, $0.upperBound, pickupBeat: pickupBeat) },
                              placeSpoken: place.map { barsText($0.lowerBound, $0.upperBound, text) })
        if let cursorAt, let piece {
            line.cursor = text.format("polkaPiece.strip.cursor", cursorAt.text, String(piece.upperBound))
            line.cursorSpoken = text.format("polkaPiece.strip.cursor.spoken", cursorAt.words(text), String(piece.upperBound))
        }
        if let inView, let piece {
            self.inView = text.format("polkaPiece.strip.inView", barsText(inView.lowerBound, inView.upperBound, text), String(piece.upperBound))
        }
    }

    /// VoiceOver's value of the strip: the bars on screen, the place and what sounds, the cursor's position, the `pages`
    /// in view.
    func spoken(pages: String) -> String {
        let lines = [place, sound].map { line in [line.name, line.bars].compactMap { $0 }.joined(separator: ", ") }
        return ([inView] + lines + [line.cursorSpoken, pages]).compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ". ")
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
