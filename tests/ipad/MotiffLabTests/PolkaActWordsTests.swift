import XCTest

@testable import MotiffLab

/// The app's own line of what it did by the musician's words (canvas B-24e), in both languages and for VoiceOver, and the
/// rule of what goes back (PolkaActChanges).
final class PolkaActWordsTests: XCTestCase {
    private let theme = PolkaActPlace(name: PlaceName(name: "тема", bars: "1–8", own: true), spokenBars: "такты 1–8")
    private let bars = PolkaActPlace(name: PlaceName(name: "5–8", bars: "", own: false), spokenBars: "такты 5–8")

    private func line(_ deeds: [PolkaDeed], _ sounding: PolkaActWords.Sounding? = nil, language: String = "ru") -> SaidWords? {
        PolkaActWords(text: UIText(language: language)).line(deeds, sounding: sounding)
    }

    /// The tempo as the piece of ♪ = 144 says it.
    private func tempo(_ beats: Int, _ share: String) -> SaidWords {
        SaidWords(shown: "♪ = \(beats) (\(share)×)", spoken: "восьмая \(beats) в минуту, \(share) от темпа пьесы")
    }

    func testWhatSoundsIsOneSentence() {
        let asked: [PolkaDeed] = [.chose(theme), .setTempo(tempo(86, "0.6")), .setRepeat(true), .played]
        XCTAssertEqual(line(asked, .init(place: theme, repeats: true)),
                       SaidWords(shown: "Тема, 1–8, звучит по кругу, ♪ = 86 (0.6×).",
                                 spoken: "Тема, такты 1–8, звучит по кругу, восьмая 86 в минуту, 0.6 от темпа пьесы."))
        XCTAssertEqual(line([.setHands(.right), .setRepeat(false), .played], .init(place: bars, repeats: false)),
                       SaidWords(shown: "Звучит: 5–8 без повтора, правая рука.", spoken: "Звучит: такты 5–8 без повтора, правая рука."))
        XCTAssertEqual(line([.setTempo(tempo(115, "0.8"))], .init(place: nil, repeats: false))?.shown, "Звучит, ♪ = 115 (0.8×).")
        XCTAssertEqual(line(asked, .init(place: bars, repeats: true), language: "en")?.shown, "Playing: 5–8 on repeat, ♪ = 86 (0.6×).")
    }

    func testInSilenceEachChangeIsSaidOnceAsItWasLeft() {
        XCTAssertEqual(line([.setTempo(tempo(101, "0.7")), .chose(bars), .setTempo(tempo(86, "0.6"))])?.shown, "Место: 5–8. Темп: ♪ = 86 (0.6×).")
        XCTAssertEqual(line([.stopped])?.shown, "Звук остановлен.")
    }

    /// A mark says nothing of the sound that happens to play.
    func testAMarkIsSaidByItself() {
        let sounding = PolkaActWords.Sounding(place: theme, repeats: true)
        XCTAssertEqual(line([.labelled("сексты", bars)], sounding), SaidWords(shown: "Метка «сексты»: 5–8.", spoken: "Метка «сексты»: такты 5–8."))
        XCTAssertEqual(line([.bookmarked("трудно", bars)], sounding), SaidWords(shown: "Закладка «трудно»: 5–8.", spoken: "Закладка «трудно»: такты 5–8."))
        XCTAssertEqual(line([.bookmarked(nil, bars)])?.shown, "Закладка: 5–8.")
        XCTAssertEqual(line([.couldNot(.notBookmarked)])?.shown, "Закладка не поставлена.")
        XCTAssertEqual(line([.bounded(BarBeat(bar: 9, beat: 1))], sounding), SaidWords(shown: "Граница фразы: 9.", spoken: "Граница фразы: такт 9."))
        XCTAssertEqual(line([.bounded(BarBeat(bar: 6, beat: 2))])?.shown, "Граница фразы: 6.2.")
        XCTAssertEqual(line([.bounded(nil)])?.shown, "Граница фразы: конец пьесы.")
        XCTAssertNil(line([], sounding))
    }

    func testWhatCouldNotBeDoneSaysWhyAfterWhatWas() {
        XCTAssertEqual(line([.setTempo(tempo(86, "0.6")), .couldNot(.handsTogether)])?.shown,
                       "Темп: ♪ = 86 (0.6×). Одну руку не включить: в этих нотах руки не разделены.")
        let long = PolkaActPlace(name: PlaceName(name: "1–60", bars: "", own: false), spokenBars: "такты 1–60")
        XCTAssertEqual(line([.couldNot(.tooLong(long))])?.spoken, "Не выбрано: такты 1–60. Самое длинное место: 32 такта.")
    }

    /// Every trouble has words in both languages.
    func testEveryTroubleHasItsWords() {
        let troubles: [PolkaActTrouble] = [
            .unknown, .recordingOpen, .othersOpen, .sightReading, .windowOpen, .noPlaceToRepeat, .soundWaits("…"), .away, .notPlayed, .silent,
            .fastest(tempo(180, "1.25")), .slowest(tempo(14, "0.1")), .handsTogether, .tooLong(bars), .notChosen(bars), .notLabelled("x"), .noBoundary,
        ]
        for language in ["ru", "en"] {
            for trouble in troubles {
                let said = line([.couldNot(trouble)], language: language)?.shown ?? ""
                XCTAssertFalse(said.isEmpty || said.contains("olkaPiece."), "\(trouble) in \(language): \(said)")
            }
        }
    }

    // MARK: - What goes back

    private func changes(_ steps: [(from: [PolkaActPart: PolkaActValue], to: [PolkaActPart: PolkaActValue])],
                         cursorAsked: Bool = false) -> PolkaActChanges {
        var changes = PolkaActChanges()
        for step in steps {
            changes.note(PolkaActNow(values: step.from, cursor: 0), PolkaActNow(values: step.to, cursor: 0), cursor: 480, cursorAsked: cursorAsked)
        }
        return changes
    }

    func testWhatStandsAsItWasLeftGoesBack() {
        let made = changes([([.speed: .tempo(1.0)], [.speed: .tempo(0.6)]), ([.sound: .sound(false)], [.sound: .sound(true)])])
        XCTAssertTrue(made.any)
        XCTAssertEqual(made.toPutBack([.speed: .tempo(0.6), .sound: .sound(true)]), [.speed: .tempo(1.0), .sound: .sound(false)])
        XCTAssertEqual(made.toPutBack([.speed: .tempo(0.6), .sound: .sound(false)]), [.speed: .tempo(1.0)], "stopped by the musician already")
        XCTAssertNil(made.toPutBack([.speed: .tempo(0.7), .sound: .sound(true)]), "another tempo since")
        XCTAssertFalse(changes([([.speed: .tempo(0.6)], [.speed: .tempo(0.6)])]).any, "asked for what already was")
    }

    func testAChangeBetweenTwoActionsOfOneRequestKeepsAll() {
        let made = changes([([.speed: .tempo(1.0)], [.speed: .tempo(0.6)]), ([.speed: .tempo(0.8)], [.speed: .tempo(0.7)])])
        XCTAssertNil(made.toPutBack([.speed: .tempo(0.7)]))
    }

    /// «Покажи 12», then «сыграй» after the music ended by itself: the first left the sound as it was, so what the second
    /// changed goes back.
    func testAPartAnActionLeftAsItWasIsNoneOfItsOwn() {
        let made = changes([([.sound: .sound(true), .hands: .hands(.both)], [.sound: .sound(true), .hands: .hands(.right)]),
                            ([.sound: .sound(false)], [.sound: .sound(true)])])
        XCTAssertEqual(made.toPutBack([.sound: .sound(true), .hands: .hands(.right)]), [.sound: .sound(false), .hands: .hands(.both)])
    }

    /// Once the piece plays its cursor moves by itself, also until the musician paused it; a new place brings it back.
    func testTheCursorOfAPlayingPieceIsNoChangeOfTheMusicians() {
        let jumped = changes([([.cursor: .cursor(0, playing: true)], [.cursor: .cursor(2880, playing: true)])])
        XCTAssertTrue(jumped.any)
        XCTAssertEqual(jumped.toPutBack([.cursor: .cursor(3400, playing: true)]), [.cursor: .cursor(0, playing: true)])
        XCTAssertEqual(jumped.toPutBack([.cursor: .cursor(3400, playing: false)]), [.cursor: .cursor(0, playing: true)])
        let shown = changes([([.cursor: .cursor(0, playing: false)], [.cursor: .cursor(2880, playing: false)])], cursorAsked: true)
        XCTAssertNil(shown.toPutBack([.cursor: .cursor(480, playing: false)]), "the musician put it elsewhere")
        let shownAndPlayed = changes([([.cursor: .cursor(0, playing: false)], [.cursor: .cursor(2880, playing: false)]),
                                      ([.sound: .sound(false), .cursor: .cursor(2880, playing: false)], [.sound: .sound(true), .cursor: .cursor(2890, playing: true)])])
        XCTAssertEqual(shownAndPlayed.toPutBack([.sound: .sound(true), .cursor: .cursor(3400, playing: true)]),
                       [.sound: .sound(false), .cursor: .cursor(0, playing: false)])
        let chosen = changes([([.place: .place(nil), .sound: .sound(false), .cursor: .cursor(0, playing: false)],
                               [.place: .place(SelectionSpan(onset: 480, end: 960)), .sound: .sound(true), .cursor: .cursor(480, playing: true)])])
        XCTAssertEqual(chosen.toPutBack([.place: .place(SelectionSpan(onset: 480, end: 960)), .sound: .sound(true), .cursor: .cursor(700, playing: true)]),
                       [.place: .place(nil), .sound: .sound(false)], "the cursor goes back with the place")
    }

    /// «Включи повтор» takes the cursor to the place's start; the musician then plays: only the repeat goes back.
    func testACursorThatOnlyWentAlongKeepsNothingFromGoingBack() {
        let repeats = changes([([.repeats: .repeats(false), .cursor: .cursor(0, playing: false)], [.repeats: .repeats(true), .cursor: .cursor(2880, playing: false)])])
        XCTAssertEqual(repeats.toPutBack([.repeats: .repeats(true), .cursor: .cursor(3400, playing: false)]), [.repeats: .repeats(false)])
        XCTAssertEqual(repeats.toPutBack([.repeats: .repeats(true), .cursor: .cursor(2880, playing: false)]),
                       [.repeats: .repeats(false), .cursor: .cursor(0, playing: false)])
    }
}
