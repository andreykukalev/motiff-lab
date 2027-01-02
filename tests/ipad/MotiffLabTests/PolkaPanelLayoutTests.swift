import XCTest
@testable import MotiffLab

/// Where a panel stands (kit rules, «Боковая панель и страница» and «Другие iPad», 25.12; PolkaPiecePanelLayout): at the
/// side while the notes keep 90 mm of the screen's glass, else a window over the whole width; and what the notes' screen
/// opens by a button of the shelf (PolkaOpenPanel).
final class PolkaPanelLayoutTests: XCTestCase {
    /// A screen by its width in points, its short side in pixels and its pixels to a point.
    private func side(_ width: CGFloat, short: CGFloat, scale: CGFloat = 2) -> CGFloat? {
        PolkaPiecePanelLayout(room: CGSize(width: width, height: 900), landscape: false,
                              density: ScreenDensity.of(shortSide: short, scale: scale)).side
    }

    func testThePanelStandsAtTheSideOnEveryWholeScreenButAMinisUpright() {
        let wide = PolkaSize.panelWidth, narrow = PolkaSize.panelWidthNarrow
        let screens: [(name: String, short: CGFloat, upright: CGFloat, flat: CGFloat, uprightSide: CGFloat?)] = [
            ("13″", 2064, 1032, 1376, wide), ("12,9″", 2048, 1024, 1366, wide), ("11″", 1668, 834, 1194, narrow),
            ("10,9″", 1640, 820, 1180, narrow), ("10,2″", 1620, 810, 1080, narrow), ("mini", 1488, 744, 1133, nil),
            ("the older mini", 1536, 768, 1024, nil),
        ]
        for screen in screens {
            XCTAssertEqual(side(screen.upright, short: screen.short), screen.uprightSide, "\(screen.name) upright")
            XCTAssertEqual(side(screen.flat, short: screen.short), wide, "\(screen.name) on its side")
        }
    }

    func testBesideAnotherAppThePanelIsAWindow() {
        XCTAssertNil(side(590, short: 1668), "half of an 11-inch iPad")
        XCTAssertNil(side(375, short: 1668), "a third of it")
        XCTAssertNil(side(683, short: 2048), "half of a large iPad")
    }

    /// The glass decides, not the points: «More Space» gives the same screen more of them.
    func testTheRoomOfTheNotesIsMeasuredInMillimetres() {
        XCTAssertEqual(ScreenDensity.of(shortSide: 1668, scale: 2) * 25.4, 132, accuracy: 0.01)
        XCTAssertEqual(ScreenDensity.of(shortSide: 1488, scale: 2) * 25.4, 163, accuracy: 0.01)
        let least = PolkaSize.notesWidthMin.points(ScreenDensity.of(shortSide: 1668, scale: 2)) + PolkaSize.panelWidthNarrow
        XCTAssertEqual(side(least.rounded(.up), short: 1668), PolkaSize.panelWidthNarrow)
        XCTAssertNil(side(least.rounded(.down), short: 1668))
        XCTAssertNil(side(least.rounded(.up), short: 1668, scale: 1.6), "as many points of smaller size are less glass")
    }

    func testAWindowCoversTheNotesAndTakesNothingOfTheirRoom() {
        let room = CGSize(width: PolkaSize.screenPortrait.width, height: 900)
        func layout(_ short: CGFloat) -> PolkaPiecePanelLayout {
            PolkaPiecePanelLayout(room: room, landscape: false, density: ScreenDensity.of(shortSide: short, scale: 2))
        }
        XCTAssertEqual(layout(1668).notesInset.trailing, PolkaSize.panelWidthNarrow)
        XCTAssertFalse(layout(1668).covers(panel: true))
        XCTAssertEqual(layout(1488).notesInset.trailing, 0)
        XCTAssertTrue(layout(1488).covers(panel: true), "the notes are not in view: the stylus's keys do not act on them")
        XCTAssertFalse(layout(1488).covers(panel: false), "behind the notes, or with no panel")
    }

    /// IN-02: the button that shows a panel closes it, and the same button opens it again.
    func testAButtonOfTheShelfClosesThePanelItShowsAndOpensItAgain() {
        var open = PolkaOpenPanel()
        open.press(.assistant)
        XCTAssertEqual(open.shown, .assistant)
        XCTAssertTrue(open.shows(.assistant))
        XCTAssertFalse(open.shows(.tools))
        open.press(.assistant)
        XCTAssertNil(open.kept)
        open.press(.tools)
        XCTAssertEqual(open.shown, .tools, "their list, with no tool opened yet")
    }

    func testToolsOpensWhatWasOpen() {
        var open = PolkaOpenPanel()
        open.press(.tools)
        open.shown = .rhythmFacts
        XCTAssertTrue(open.shows(.tools), "its button is lit by what a card opened")
        open.press(.tools)
        XCTAssertNil(open.shown)
        open.press(.tools)
        XCTAssertEqual(open.shown, .rhythmFacts)
        open.shown = nil
        open.press(.assistant)
        open.press(.tools)
        XCTAssertEqual(open.shown, .rhythmFacts, "by its × or by another panel in its place, all the same")
        open.shown = .tools
        open.press(.tools)
        open.press(.tools)
        XCTAssertEqual(open.shown, .tools, "«‹ Инструменты» leads back to the cards, and they are what was open")
        open.shown = .metronome
        open.press(.tools)
        XCTAssertEqual(open.shown, .tools, "the metronome, with no way back to the cards, is not what was left")
    }

    /// A window goes behind the notes, whose marks are the panel's, and comes back from there.
    func testAWindowIsKeptBehindTheNotes() {
        var open = PolkaOpenPanel()
        open.leave()
        XCTAssertFalse(open.behind, "nothing is behind the notes with no panel open")
        open.isWindow = true
        open.shown = .rhythmFacts
        let ways: [(inout PolkaOpenPanel) -> Void] = [{ $0.leave() }, { $0.press(.tools) }]
        for close in ways {
            close(&open)
            XCTAssertNil(open.shown)
            XCTAssertEqual(open.kept, .rhythmFacts)
            open.press(.tools)
            XCTAssertEqual(open.shown, .rhythmFacts)
        }
        open.leave()
        open.press(.assistant)
        XCTAssertEqual(open.kept, .assistant, "another panel opens in its place")
        open.shown = nil
        XCTAssertFalse(open.behind)
    }

    /// Only its button brings a window back to look for a card that acts; a note touched or «Записи себя» goes where it leads.
    func testAWindowBroughtBackByItsButtonIsCounted() {
        var open = PolkaOpenPanel()
        open.isWindow = true
        open.press(.tools)
        XCTAssertEqual(open.reopened, 0, "opened anew")
        open.leave()
        open.shown = .tools
        XCTAssertEqual(open.reopened, 0, "brought back by something else")
        open.press(.tools)
        open.press(.tools)
        XCTAssertEqual(open.reopened, 1)
    }

    /// What only the notes show would take the PDF away: over it «Инструменты» opens their cards.
    func testOverThePdfToolsOpensOnlyWhatStandsThere() {
        var open = PolkaOpenPanel(.rhythmFacts)
        open.shown = nil
        open.overPdf = true
        open.press(.tools)
        XCTAssertEqual(open.shown, .tools)
        open.press(.tools)
        XCTAssertNil(open.shown)
        open.overPdf = false
        open.press(.tools)
        XCTAssertEqual(open.shown, .rhythmFacts, "at the notes it again")
    }

    /// «‹ Инструменты» leads to the cards from what one of them opened in their place; nothing else has such a way.
    func testWhatACardOpenedLeadsBackToTheCards() {
        XCTAssertEqual(PolkaPieceScreen.Panel.rhythmFacts.stepBack, .tools)
        XCTAssertTrue(PolkaPieceScreen.Panel.rhythmFacts.isAmongTools)
        for panel in [PolkaPieceScreen.Panel.place, .phrases, .bookmarks, .contents, .tools, .metronome, .assistant, .structure, .byChords] { XCTAssertNil(panel.stepBack, "\(panel)") }
    }

    /// The sheet of a chord leads back to «Гармония и строение» one step at a time, both among the tools with the place's chords over the notes.
    func testTheSheetOfAChordLeadsBackToTheHarmony() {
        XCTAssertEqual(PolkaPieceScreen.Panel.ownChord.stepBack, .harmony)
        XCTAssertEqual(PolkaPieceScreen.Panel.harmony.stepBack, .tools)
        for panel in [PolkaPieceScreen.Panel.harmony, .ownChord] {
            XCTAssertTrue(panel.isAmongTools && panel.isHarmony, "\(panel)")
        }
        XCTAssertFalse(PolkaPieceScreen.Panel.ownChord.isAboutPlace, "it is of its bar, not of the chosen place")
    }

    /// «Сыграть сразу» is opened from «Как устроена», goes with the whole piece, and is none of the tools.
    func testPlayAtOnceLeadsBackToHowThePieceIsBuilt() {
        XCTAssertEqual(PolkaPieceScreen.Panel.playNow.stepBack, .structure)
        XCTAssertFalse(PolkaPieceScreen.Panel.playNow.isTool)
        XCTAssertEqual([PolkaPieceScreen.Panel.structure, .playNow, .byChords, .tools].map(\.isOfWhole), [true, true, false, false])
        XCTAssertEqual([PolkaPieceScreen.Panel.structure, .playNow, .byChords].map(\.playNow), [nil, .cards, .chords])
    }

    /// E-note-14: a note begun from «Имя или заметка» leaves the tools at their cards.
    func testAfterANoteBegunFromTheToolsTheyOpenAtTheCards() {
        var open = PolkaOpenPanel(.tools)
        open.shown = .note
        XCTAssertFalse(open.shows(.tools))
        open.press(.tools)
        XCTAssertEqual(open.shown, .tools)
    }

    /// «Переход ничего не отменяет»: a sign framed and a take go on in the list and at the metronome.
    func testWhatAToolDoesGoesOnInTheirList() {
        for panel in [PolkaPieceScreen.Panel.tools, .metronome] { XCTAssertTrue(panel.isAmongTools, "\(panel)") }
        for panel in [PolkaPieceScreen.Panel.place, .phrases, .bookmarks, .contents, .assistant] { XCTAssertFalse(panel.isAmongTools, "\(panel)") }
        XCTAssertTrue(PolkaToolsGoOn.goesOn(with: .tools, notesSeen: true))
        XCTAssertFalse(PolkaToolsGoOn.goesOn(with: .tools, notesSeen: false), "the PDF covers the notes, or they are read at sight")
        XCTAssertFalse(PolkaToolsGoOn.goesOn(with: nil, notesSeen: true), "the tools closed")
    }

    /// E-fingers-8: a touch of a note asks for its digit only where the row to choose it in can show.
    func testNotesAreTheFingersOnlyWithTheirPanel() {
        XCTAssertTrue(PolkaToolsGoOn.takesNotes(with: .tools, help: .fingers, notesSeen: true, away: false))
        XCTAssertFalse(PolkaToolsGoOn.takesNotes(with: .tools, help: .fingers, notesSeen: true, away: true), "the panels put away: a touch moves the cursor")
        XCTAssertFalse(PolkaToolsGoOn.takesNotes(with: .tools, help: .names, notesSeen: true, away: false))
        XCTAssertFalse(PolkaToolsGoOn.takesNotes(with: .tools, help: nil, notesSeen: true, away: false), "the card is folded")
        XCTAssertFalse(PolkaToolsGoOn.takesNotes(with: .metronome, help: .fingers, notesSeen: true, away: false), "another panel is in its place")
    }
}
