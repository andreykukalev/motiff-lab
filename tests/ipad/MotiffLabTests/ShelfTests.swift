import Combine
import XCTest

@testable import MotiffLab

/// The bottom shelf of «Пюпитр» (v1.11 bottom-shelf, plan items 2 and 3): its Undo and Redo of the tool in force and the
/// layouts it tries as its room runs out.
@MainActor
final class ShelfTests: XCTestCase {
    /// E-shelf-2, E-shelf-6: roomiest first; with a selection the full room with every action is tried first, so a wide
    /// landscape shelf keeps the tempo, the metronome and the roll; then the actions go one by one, and last the place and
    /// Цикл go short.
    func testTheShelfTriesTheFullRoomFirstAndTheShortPlaceLast() {
        XCTAssertEqual(Pill.fits(actions: nil), [
            Pill.Fit(room: .full), Pill.Fit(room: .compact), Pill.Fit(room: .tight), Pill.Fit(room: .tight, short: true),
        ])
        XCTAssertEqual(Pill.fits(actions: 2), [
            Pill.Fit(room: .full, actions: 2), Pill.Fit(room: .compact, actions: 2), Pill.Fit(room: .tight, actions: 2),
            Pill.Fit(room: .tight, actions: 1), Pill.Fit(room: .tight, actions: 0), Pill.Fit(room: .tight, actions: 0, short: true),
        ])
        XCTAssertEqual(Pill.fits(actions: 0).first, Pill.Fit(room: .full, actions: 0), "«Ещё…» alone, beside the tempo")
        XCTAssertEqual(Set(Pill.fits(actions: 4)).count, Pill.fits(actions: 4).count, "each layout once")
    }

    /// E-key-18: with the key (v1.13), the full room is tried with its words, its name alone and with it in «⋯», before the
    /// tempo, the metronome and the roll give way; out of the full room it is in «⋯» with the tempo.
    func testTheKeyGivesWayBeforeTheTempo() {
        XCTAssertEqual(Pill.fits(actions: nil, key: true), [
            Pill.Fit(room: .full, key: .words), Pill.Fit(room: .full, key: .name), Pill.Fit(room: .full, key: .more),
            Pill.Fit(room: .compact), Pill.Fit(room: .tight), Pill.Fit(room: .tight, short: true),
        ])
        let selected = Pill.fits(actions: 2, key: true)
        XCTAssertEqual(Array(selected.prefix(4)), [
            Pill.Fit(room: .full, actions: 2, key: .words), Pill.Fit(room: .full, actions: 2, key: .name),
            Pill.Fit(room: .full, actions: 2, key: .more), Pill.Fit(room: .compact, actions: 2),
        ])
        XCTAssertEqual(Array(selected.dropFirst(3)), Array(Pill.fits(actions: 2).dropFirst()), "then as without the key")
    }

    /// E-doors-13: with nothing selected the piece's doors give way first, one at a time into «⋯», before the key, the
    /// tempo, the metronome and the roll (used at the instrument every minute; the map is under the title too); then the
    /// shelf goes on as it does with no doors.
    func testThePiecesDoorsGiveWayBeforeTheKeyTheTempoAndTheRoll() {
        XCTAssertEqual(Pill.fits(actions: 2, key: true, piece: true), [
            Pill.Fit(room: .full, actions: 2), Pill.Fit(room: .full, actions: 1), Pill.Fit(room: .full, actions: 0),
            Pill.Fit(room: .full, actions: 0, key: .name), Pill.Fit(room: .full, actions: 0, key: .more),
            Pill.Fit(room: .compact, actions: 0), Pill.Fit(room: .tight, actions: 0),
            Pill.Fit(room: .tight, actions: 0, short: true),
        ])
        XCTAssertEqual(Pill.fits(actions: 1, piece: true), [
            Pill.Fit(room: .full, actions: 1), Pill.Fit(room: .full, actions: 0), Pill.Fit(room: .compact, actions: 0),
            Pill.Fit(room: .tight, actions: 0), Pill.Fit(room: .tight, actions: 0, short: true),
        ])
        XCTAssertEqual(Pill.fits(actions: nil, key: true, piece: true), Pill.fits(actions: nil, key: true), "no doors: as before")
        XCTAssertEqual(Pill.fits(actions: 2, key: true).first, Pill.Fit(room: .full, actions: 2), "a selection's doors as before")
    }

    /// The doors (v1.15 plan item 1), in the order they give way to «Ещё…» from the last: «Сам» (v1.18, not on a guitar
    /// version), «Как сыграть» and «Понять» where Insights reads the passage, «Своё» where one of its three works there, «Дальше» always; with nothing selected the
    /// piece's (plan item 3). Фокус, Аппликатура and Черновик are in «Ещё…» since.
    func testTheShelfHoldsTheDoorsInTheirOrder() {
        let notes = SelectionActions.offered(viewOnly: false, notes: true, guitar: false)
        XCTAssertEqual(SelectionActions.doors(offered: notes, key: true, draft: true, guitar: false), [.tryFirst, .howToPlay, .understand, .own, .next])
        XCTAssertEqual(SelectionActions.doors(offered: notes, key: false, draft: false, guitar: false), [.tryFirst, .howToPlay, .understand, .own, .next], "«Попробовать»")
        let guitar = SelectionActions.offered(viewOnly: false, notes: true, guitar: true)
        XCTAssertEqual(SelectionActions.doors(offered: guitar, key: true, draft: true, guitar: true), [.howToPlay, .understand, .own, .next], "no «Сам» on a guitar version")
        let rests = SelectionActions.offered(viewOnly: false, notes: false, guitar: false)
        XCTAssertEqual(SelectionActions.doors(offered: rests, key: true, draft: false, guitar: false), [.own, .next], "no notes: nothing for Insights to read")
        XCTAssertEqual(SelectionActions.doors(offered: rests, key: false, draft: false, guitar: false), [.next])
        XCTAssertEqual(SelectionActions.doors(offered: [], key: false, draft: true, guitar: false), [.own, .next], "other Notes shown over the piece: «Черновик»")
        XCTAssertEqual(SelectionActions.doors(offered: [], key: false, draft: false, guitar: false), [.next], "a draft's view")
        XCTAssertEqual(SelectionActions.pieceDoors(phrases: true), [.map, .fromPhrase])
        XCTAssertEqual(SelectionActions.pieceDoors(phrases: false), [.map])
        // v1.16 path memory: «С фразы N» becomes «Продолжить · …» once the piece remembers a place (E-path-7).
        XCTAssertEqual(SelectionActions.pieceDoors(phrases: true, goOn: true), [.map, .goOn])
        XCTAssertEqual(SelectionActions.pieceDoors(phrases: false, goOn: true), [.map, .goOn], "a place without phrases found")
        XCTAssertEqual(UIText(language: "ru").format("doors.goOn", "середина A"), "Продолжить · середина A")
    }

    /// The door filled is one on the shelf, never one moved into «Ещё…» (E-shelf-2); «Карта пьесы» only while
    /// `PieceIntro.fillsMap` (E-doors-11, E-doors-12).
    func testTheFilledDoorStandsOnTheShelf() {
        let doors: [SelectionActions.Action] = [.howToPlay, .understand, .own, .next]
        XCTAssertEqual(SelectionActions.emphasised(doors, shown: 4, path: (true, [.howToPlay]), fillsMap: false), .understand)
        XCTAssertNil(SelectionActions.emphasised(doors, shown: 1, path: (true, [.howToPlay]), fillsMap: false), "«Понять» is in «Ещё…»")
        XCTAssertNil(SelectionActions.emphasised(doors, shown: 4, path: (false, []), fillsMap: true), "not heard whole yet")
        XCTAssertEqual(SelectionActions.emphasised([.map, .fromPhrase], shown: 2, path: nil, fillsMap: true), .map)
        XCTAssertNil(SelectionActions.emphasised([.map, .fromPhrase], shown: 2, path: nil, fillsMap: false), "worked on, or the map seen")
        XCTAssertNil(SelectionActions.emphasised([.map, .fromPhrase], shown: 0, path: nil, fillsMap: true), "no room: both in «Ещё…»")
        // v1.18: «Сам» is filled only on a piece where it was passed (plan default 2).
        let withSelf: [SelectionActions.Action] = [.tryFirst] + doors
        XCTAssertEqual(SelectionActions.emphasised(withSelf, shown: 5, path: (true, []), fillsMap: false), .howToPlay, "never tried: «Как сыграть»")
        XCTAssertEqual(SelectionActions.emphasised(withSelf, shown: 5, path: (true, []), tried: true, fillsMap: false), .tryFirst)
        XCTAssertEqual(SelectionActions.emphasised(withSelf, shown: 5, path: (false, [.tryFirst]), tried: true, fillsMap: false), .howToPlay,
                       "the notes opened after «Сам»: «Как сыграть» next, heard whole or not")
    }

    /// «Дальше» (v1.15 plan item 1, Andrei 18:11Z «фраза у каждого своя»): by the bars the selection touches, within the
    /// piece's (E-doors-3), and at its end dimmed with why (E-doors-4).
    func testNextMovesTheSelectionByItsOwnLength() {
        let ru = UIText(language: "ru")
        let en = UIText(language: "en")
        let two = ScoreSelection(onset: 7680, end: 9600, firstBar: 9, lastBar: 10)
        let next = SelectionNext.items(selection: two, lastBar: 40, phrases: nil, text: ru)
        XCTAssertEqual(next.items, [
            SelectionNext.Item(words: "Следующие 2 такта", target: .bars(11, 12)),
            SelectionNext.Item(words: "Вместе со следующими 2 тактами", target: .bars(9, 12)),
        ])
        XCTAssertNil(next.why)
        XCTAssertEqual(SelectionNext.items(selection: two, lastBar: 40, phrases: nil, text: en).items.map(\.words), ["Next 2 bars", "With the next 2 bars"])
        let five = ScoreSelection(onset: 0, end: 9600, firstBar: 1, lastBar: 5)
        XCTAssertEqual(SelectionNext.items(selection: five, lastBar: 40, phrases: nil, text: ru).items.map(\.words), ["Следующие 5 тактов", "Вместе со следующими 5 тактами"])

        let one = ScoreSelection(onset: 0, end: 480, firstBar: 3, lastBar: 3)
        XCTAssertEqual(SelectionNext.items(selection: one, lastBar: 40, phrases: nil, text: ru).items.map(\.words), ["Следующий такт", "Вместе со следующим тактом"])
        XCTAssertEqual(SelectionNext.items(selection: one, lastBar: 40, phrases: nil, text: en).items.map(\.words), ["Next bar", "With the next bar"])
        XCTAssertEqual(SelectionNext.items(selection: five, lastBar: 40, phrases: nil, text: en).items.map(\.words), ["Next 5 bars", "With the next 5 bars"])
        // Russian's form «one» stands for 21 and 31 too: the words count them, never «Следующий такт».
        let twentyOne = ScoreSelection(onset: 0, end: 1, firstBar: 1, lastBar: 21)
        XCTAssertEqual(SelectionNext.items(selection: twentyOne, lastBar: 99, phrases: nil, text: ru).items.map(\.words),
                       ["Следующий 21 такт", "Вместе со следующим 21 тактом"])
        XCTAssertEqual(SelectionNext.items(selection: twentyOne, lastBar: 99, phrases: nil, text: en).items.map(\.words), ["Next 21 bars", "With the next 21 bars"])
        let thirtyOne = ScoreSelection(onset: 0, end: 1, firstBar: 1, lastBar: 31)
        XCTAssertEqual(SelectionNext.items(selection: thirtyOne, lastBar: 99, phrases: nil, text: ru).items.map(\.words),
                       ["Следующий 31 такт", "Вместе со следующим 31 тактом"])

        let nearEnd = SelectionNext.items(selection: ScoreSelection(onset: 0, end: 1, firstBar: 36, lastBar: 39), lastBar: 40, phrases: nil, text: ru)
        XCTAssertEqual(nearEnd.items.map(\.target), [.bars(40, 40), .bars(36, 40)], "E-doors-3: the bar there is")
        XCTAssertEqual(nearEnd.items.first?.words, "Следующий такт")

        let atEnd = SelectionNext.items(selection: ScoreSelection(onset: 0, end: 1, firstBar: 39, lastBar: 40), lastBar: 40, phrases: nil, text: ru)
        XCTAssertEqual(atEnd.items.map(\.target), [nil, nil], "E-doors-4: dimmed")
        XCTAssertEqual(atEnd.items.map(\.words), ["Следующие 2 такта", "Вместе со следующими 2 тактами"])
        XCTAssertEqual(atEnd.why, "Дальше нот нет: это конец пьесы.")
        XCTAssertEqual(SelectionNext.items(selection: two, lastBar: nil, phrases: nil, text: ru).items.map(\.target), [nil, nil], "before the beats are read")
    }

    /// «Дальше» on a found phrase selected exactly moves by phrases: «К фразе k», «Вместе с фразой k»; a passage that is no
    /// phrase moves by its bars; the last phrase has nowhere to go. «С фразы N»: where the music stands, else the first.
    func testNextOnAPhraseMovesByPhrases() throws {
        let ru = UIText(language: "ru")
        let answer = #"{"units": [{"number": 1, "firstBar": 1, "lastBar": 4, "onset": 0, "end": 1920}, {"number": 2, "firstBar": 5, "lastBar": 8, "onset": 1920, "end": 3840}], "anchors": [], "unmatched": 0}"#
        let phrases = try XCTUnwrap(PiecePhrases(answer: answer))
        let first = ScoreSelection(onset: 0, end: 1920, firstBar: 1, lastBar: 4)
        let next = SelectionNext.items(selection: first, lastBar: 8, phrases: phrases, text: ru)
        XCTAssertEqual(next.items, [
            SelectionNext.Item(words: "К фразе 2", target: .span(1920..<3840)),
            SelectionNext.Item(words: "Вместе с фразой 2", target: .span(0..<3840)),
        ])
        let last = SelectionNext.items(selection: ScoreSelection(onset: 1920, end: 3840, firstBar: 5, lastBar: 8), lastBar: 8, phrases: phrases, text: ru)
        XCTAssertEqual(last.items.map(\.target), [nil, nil])
        XCTAssertEqual(last.why, "Дальше нот нет: это конец пьесы.")
        let part = ScoreSelection(onset: 0, end: 960, firstBar: 1, lastBar: 2)
        XCTAssertEqual(SelectionNext.items(selection: part, lastBar: 8, phrases: phrases, text: ru).items.first?.target, .bars(3, 4), "no phrase: by its bars")

        XCTAssertEqual(SelectionNext.startPhrase(phrases, at: 0)?.number, 1)
        XCTAssertEqual(SelectionNext.startPhrase(phrases, at: 2400)?.number, 2, "where the player stopped")
        XCTAssertEqual(SelectionNext.startPhrase(phrases, at: 99999)?.number, 1, "past the phrases: the first")
        XCTAssertNil(SelectionNext.startPhrase(nil, at: 0))
    }

    /// E-shelf-6: the place short is its bar alone, the pickup by its name, held at this piece's widest.
    func testThePlaceShortIsItsBarAlone() {
        let ru = UIText(language: "ru")
        let en = UIText(language: "en")
        XCTAssertEqual(BarBeat(bar: 7, beat: 2).barWords(ru), "такт 7")
        XCTAssertEqual(BarBeat(bar: 7, beat: 2).barWords(en), "bar 7")
        XCTAssertEqual(BarBeat(bar: 0, beat: 3).barWords(ru), "затакт")
        let beats = BarBeats.read([.init(at: 0, downbeat: true, bar: 1, beat: 1), .init(at: 1920, downbeat: true, bar: 112, beat: 4)])
        XCTAssertEqual(beats.widest(ru, short: true), ["такт 888", "затакт"])
        XCTAssertEqual(beats.widest(en), ["bar 888, beat 8", "pickup, beat 8"])
    }

    /// E-shelf-1: the shelf's Undo and Redo, ⌘Z's and the stylus menu's, act on the tool in force: the selection's steps in
    /// Select, nothing in Navigate or in focus, the Pen's ink while it is on, the note edits while the roll edits notes.
    func testUndoAndRedoAreTheToolInForcesHistory() {
        let piece = OpenPiece(id: 9_000_931, title: "Shelf", pages: [], timemap: "")
        var history = SelectionHistory<SelectionSpan>()
        history.record(from: nil, to: SelectionSpan(onset: 0, end: 1920), gesture: "g1")
        SelectionHistories.keep(history, of: SelectionHistories.key(piece))
        let score = ScoreController()
        score.selectionModel.open(piece)
        defer { SelectionHistories.keep(SelectionHistory(), of: "") }

        score.mode = .navigate
        XCTAssertFalse(score.canUndoKey, "Navigate has no history")
        score.mode = .select
        XCTAssertTrue(score.canUndoKey, "Select's step")
        XCTAssertFalse(score.canRedoKey, "nothing undone yet")
        XCTAssertEqual(score.ringModes.canUndo, score.canUndoKey, "the stylus menu's Undo is the same")

        score.penModel.penOn = true
        XCTAssertEqual(score.undoOwner, .ink)
        XCTAssertFalse(score.canUndoKey, "the Pen's ink, which has no step, not the selection's")
        XCTAssertFalse(score.ringModes.canUndo)
        score.penModel.penOn = false

        var editing = true
        score.rollEditing = { editing }
        XCTAssertEqual(score.undoOwner, .noteEdits)
        XCTAssertFalse(score.canUndoKey, "no note edit yet")
        XCTAssertFalse(score.canRedoKey, "the note edits have no Redo")
        editing = false
        XCTAssertTrue(score.canUndoKey)
    }

    /// The shelf's Undo goes live as soon as the roll's note editor opens: the roll tells what observes it when its mode
    /// as shown changes, the editor opened or closed (`RollController.shownMode`, read by `ScoreController.rollEditing`).
    func testTheRollTellsItsObserversWhenTheEditorOpens() {
        let roll = RollController()
        roll.mode = .edit
        XCTAssertEqual(roll.shownMode, .navigate, "Edit notes chosen, the editor not open yet")
        var told = 0
        let watching = roll.objectWillChange.sink { told += 1 }
        defer { watching.cancel() }
        roll.showEditor(NoteEditorState())
        XCTAssertEqual(roll.shownMode, .edit)
        XCTAssertGreaterThan(told, 0, "the editor opened is published")
    }
}
