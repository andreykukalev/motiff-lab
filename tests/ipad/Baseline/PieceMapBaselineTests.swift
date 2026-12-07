import XCTest

@testable import MotiffLab

/// MAP-01, MAP-02, MAP-03 and INS-02 (docs/ux-baseline.md; the plan of 1.15 «Путь фразы», items 2 to 4, Andrei's
/// «реализуй как понял» of 2026-12-07 18:32 UTC and his asks of 19:36–20:54 UTC; built in 1.15 by the map lanes, #959 and
/// #961): the piece map's «Знакомство», «Сыграть сразу» with the bass first, the piece's memo with the «Продолжить» line,
/// and the lens «Как сыграть», in Russian, through their words over music-core's answers as the iPad reads them. The map
/// drawn, what a tap plays and the Contents are the device's.
@MainActor
final class PieceMapBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")

    /// A map as music-core answers it for 24 bars of 3/8 in A minor, sections A (1–8) and B (9–24): one main place of work
    /// in the middle of B, a progression heard again in A, a close at bar 8, the first idea in bar 1, and the bass's three
    /// ways and the held chord found to run over A.
    private func map(chips: String = #"["v12.roots", "v12.octaves", "v12.fifth", "v2.held"]"#) throws -> DnaMap {
        let barStarts = (0...24).map { String($0 * 720) }.joined(separator: ", ")
        return try XCTUnwrap(DnaMap(answer: """
        {"firstBar": 1, "lastBar": 24, "barStarts": [\(barStarts)],
         "form": {"sections": [{"id": "section_1", "label": "A", "passage": {"onset": 0, "end": 5760, "firstBar": 1, "lastBar": 8}},
                               {"id": "section_2", "label": "B", "passage": {"onset": 5760, "end": 17280, "firstBar": 9, "lastBar": 24}}]},
         "keys": {"spans": [{"label": "ля минор", "key": {"mode": "minor"}, "passage": {"onset": 0, "end": 17280}}]},
         "meter": {"spans": [{"signature": "3/8", "firstBar": 1, "lastBar": 24}]},
         "harmony": {"main": [{"symbol": "Am", "degree": "i", "function": "tonic", "bars": [1, 2, 4]},
                              {"symbol": "E", "degree": "V", "function": "dominant", "bars": [3]}],
                     "progressions": [{"symbols": "Am → E → Am", "steps": "T → D → T", "line": "Раздел A стоит на Am → E → Am · T → D → T · 4 раза",
                                       "sections": ["section_1"], "passages": [{"onset": 0, "end": 2160, "firstBar": 1, "lastBar": 3}]}],
                     "cadences": [{"at": 5400, "kind": "half", "bar": 8, "title": "Конец первой фразы A: полукаданс"}]},
         "ideas": {"items": [{"id": "idea_1", "title": "Тема", "passage": {"onset": 0, "end": 720, "firstBar": 1, "lastBar": 1}}]},
         "playNow": {"section": "section_1", "chips": \(chips)},
         "work": {"verdict": "one", "head": "Работа собрана в одном месте:", "text": "середина раздела B.", "repeatsCounted": true,
                  "places": [{"number": 1, "passage": {"onset": 8640, "end": 11520, "firstBar": 13, "lastBar": 16}, "bars": "Такты 13–16",
                              "what": "правая бежит шестнадцатыми", "place": "Середина раздела B"}],
                  "memo": "Работа: середина B (13–16)"}}
        """))
    }

    /// MAP-01: «Знакомство» opens with «Где работа», music-core's one verdict and its main places by their role, bars
    /// after; on a guitar version none. Then the key, metre and tempo, «Ходы гармонии», «Начало», the form and «Где
    /// музыка выдыхает», each by its word, every word music-core's.
    func testMAP01GettingToKnowThePieceOnItsMap() throws {
        let map = try map()
        XCTAssertEqual(["dna.title", "map.intro", "map.work", "dna.key", "map.meterTempo", "map.progressions", "map.opening", "dna.form",
                        "map.cadences", "map.playNow", "dna.inScore", "map.slowly", "map.workBasis"].map { russian[$0] },
                       ["Карта пьесы", "Знакомство", "Где работа", "Тональность", "Размер и темп", "Ходы гармонии", "Начало", "Форма",
                        "Где музыка выдыхает", "Сыграть сразу", "В нотах", "Медленно", "Как посчитано"])
        let work = try XCTUnwrap(map.work)
        XCTAssertEqual(work.head, "Работа собрана в одном месте:", "one verdict, music-core's")
        XCTAssertEqual(work.main.map(\.number), [1])
        XCTAssertEqual(DnaWork.said(work.main[0]), "Середина раздела B: правая бежит шестнадцатыми, Такты 13–16", "its role first, its bars after")
        XCTAssertEqual(map.span(13, 16), 8640..<11_520, "«В нотах» and «Медленно» take its whole bars")
        XCTAssertEqual(PieceMemo(map: map, text: russian, guitar: true).work, "", "on a guitar version: no places, the piano's hands")
        XCTAssertEqual(map.progressions.map(\.line), ["Раздел A стоит на Am → E → Am · T → D → T · 4 раза"])
        XCTAssertEqual(map.progressions.first?.passages.first?.firstBar, 1, "heard once where it is first heard")
        XCTAssertEqual(DnaIntro.mainIdea(map)?.id, "idea_1", "«Начало»: the first idea")
        XCTAssertEqual(map.cadences.map(\.bar), [8])
        XCTAssertEqual(map.cadences.first?.title, "Конец первой фразы A: полукаданс")
        XCTAssertEqual(map.form.map(\.label), ["A", "B"])
        XCTAssertEqual(DnaIntro.shown(Array(1...5), open: false).more, 2, "three, then «ещё N»")
    }

    /// MAP-02: «Сыграть сразу» over section A, the bass first, «одна нота», «октавы», «с квинтой», then «Аккорды раздела A»,
    /// then «Главный мотив»; where the section's chords are not read surely, the motif alone and why.
    func testMAP02PlayRightAwayTheBassFirst() throws {
        let map = try map()
        let entries = DnaIntro.entries(map)
        XCTAssertEqual(entries.map(\.kind), [.bass, .bass, .bass, .chords, .motif])
        XCTAssertEqual(entries.map { DnaIntro.label($0, map, russian, short: true) },
                       ["одна нота", "октавы", "с квинтой", "Аккорды раздела A", "Главный мотив"])
        XCTAssertEqual(DnaIntro.bassName(map, russian), "Бас раздела A:")
        XCTAssertEqual(DnaIntro.label(entries[1], map, russian, short: false), "Бас: октавы", "the way's name when tried")
        XCTAssertEqual(entries.first?.range, 0..<5760, "played over section A")
        XCTAssertEqual(entries.last?.range, 0..<720, "the motif, the first idea")
        XCTAssertEqual(russian["map.together"], "Играть вместе: приложение играет мелодию")

        var unsure = try self.map(chips: "[]")
        unsure.sectionHarmony = [.init(id: "section_1", clear: false, main: [])]
        XCTAssertEqual(DnaIntro.entries(unsure).map(\.kind), [.motif], "nothing music-core cannot play over A")
        XCTAssertEqual(DnaIntro.chordsUnsure(unsure)?.label, "A")
        XCTAssertEqual(russian.format("map.chordsNotSure", "A"), "Аккорды раздела A найдены неуверенно: начните с главного мотива.")
    }

    /// MAP-03: the memo atop the Contents says the key, metre and tempo, the harmony's moves, the form and the work, with
    /// «Вся карта»; its one line is kept on this iPad by the piece's file for its «Продолжить» card, and goes with it.
    func testMAP03ThePiecesMemoAndItsLineOnTheCard() throws {
        var map = try map()
        map.tempo = MapTempo(quarterNotesPerMinute: 72)
        let memo = PieceMemo(map: map, text: russian)
        XCTAssertEqual(memo.heading, "ля минор · 3/8 · ♩ = 72")
        XCTAssertEqual(russian.format("map.memoProgressions", memo.progressions.joined(separator: "; ")), "Гармония: Am → E → Am (T → D → T)")
        XCTAssertEqual(russian.format("map.memoChords", memo.chords.joined(separator: " · ")), "Аккорды: Am T · E D",
                       "where no succession is heard again")
        XCTAssertEqual(russian.format("map.memoForm", memo.form), "Форма: A B")
        XCTAssertEqual(memo.work, "Работа: середина B (13–16)")
        XCTAssertEqual([russian["map.memo"], russian["map.whole"]], ["Памятка", "Вся карта"])

        let line = PieceMemo.line(map, russian)
        XCTAssertEqual(line, "ля минор · 3/8 · Am → E → Am")
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "piece-map-baseline-\(UUID().uuidString)"))
        let file = URL(fileURLWithPath: "/Documents", isDirectory: true).appendingPathComponent("elise.motiff.json")
        XCTAssertNil(PieceMemoLines.line(for: file, language: "ru", in: defaults), "before its map is read on this iPad")
        PieceMemoLines.keep(line, language: "ru", for: file, in: defaults)
        XCTAssertEqual(PieceMemoLines.line(for: file, language: "ru", in: defaults), line, "on its «Продолжить» card")
        PieceMemoLines.forget([file.lastPathComponent], folder: file.deletingLastPathComponent(), in: defaults)
        XCTAssertNil(PieceMemoLines.line(for: file, language: "ru", in: defaults), "a piece deleted takes its line")
    }

    /// INS-02: «Как сыграть» is the lens `howToPlay`; its rows come only from what music-core states for the selection:
    /// where it is heard again, the texture and «Упростить» on a fact; where it states none of them, no such row.
    func testINS02HowToPlayRowsAreMusicCoresFacts() throws {
        XCTAssertEqual(HowToPlay.lens, "howToPlay")
        XCTAssertEqual(russian["term.lens.howToPlay"], "Как сыграть")
        XCTAssertEqual(["howto.less", "howto.hands", "howto.leaps", "howto.fingers", "howto.slowly", "howto.keyboard", "howto.simpler"].map { russian[$0] },
                       ["Учить меньше, чем кажется", "Руки", "Прыжки", "Пальцы", "Медленно", "Где на клавиатуре", "Сначала проще"])
        let read = try XCTUnwrap(Understanding(answer: """
        {"motif": {"facts": [{"id": "melody.line", "lens": "melody", "text": "Верхний голос.", "tryChips": [{"id": "v6.simplify", "label": "Упростить"}]}]},
         "structure": {"facts": [{"id": "structure.recurrences", "lens": "structure", "text": "Звучит ещё раз.", "brief": "Звучит ещё раз.",
                                  "places": [{"label": "такты 17–20", "onset": 11520, "end": 14400}]}]},
         "character": [{"id": "character.texture", "lens": "character", "text": "Мелодия над разложенными аккордами."}],
         "harmony": {"facts": []}, "main": [], "strongest": [], "inStream": []}
        """))
        XCTAssertEqual(HowToPlay.recurrences(read)?.places.count, 1, "«Учить меньше, чем кажется», a place each")
        XCTAssertEqual(HowToPlay.texture(read)?.id, "character.texture", "«Руки»")
        XCTAssertEqual(HowToPlay.simpler(read)?.way.id, "v6.simplify", "«Сначала проще» on the fact that offers it")
        let silent = try XCTUnwrap(Understanding(answer: """
        {"motif": {"facts": []}, "structure": {"facts": []}, "character": [], "harmony": {"facts": []}, "main": [], "strongest": [], "inStream": []}
        """))
        XCTAssertNil(HowToPlay.recurrences(silent))
        XCTAssertNil(HowToPlay.texture(silent))
        XCTAssertNil(HowToPlay.leaps(silent))
        XCTAssertNil(HowToPlay.simpler(silent))
    }
}
