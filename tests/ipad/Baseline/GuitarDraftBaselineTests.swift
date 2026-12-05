import XCTest

@testable import MotiffLab

/// The guitar draft of 1.9 «Гитара» (docs/ux-baseline.md, GTR-15 to GTR-19; the UX «Гитара в приложении», «Черновики»,
/// «Библиотека» and «Настройки», Andrei's «Да, все рекомендации» of 2026-12-02 21:41 UTC and «Да, всё; сталь» of 22:37
/// UTC; decision record 0038 section 8; docs/ui-edge-cases.md E-guitar-26 to E-guitar-31): «Сохранить для гитары» and the
/// draft's view, «Поставить сюда» from the piece's view and on the draft's with Undo, the notes moved, the draft in Sources
/// and the library, «Моя гитара». Für Elise in Russian, through the Sources sheet's controller and the guitar view's model
/// over the real music-core (GuitarBaselineCase); the rows', the toasts' and the page's look are the device's.
@MainActor
final class GuitarDraftBaselineTests: GuitarBaselineCase {
    /// GTR-15: «Сохранить для гитары» keeps the version shown as a guitar draft of the whole piece in Sources, named after
    /// its level; its view shows the draft as it is kept, whatever the plan, «Инструмент» offering only «Запись», and
    /// sounds as the draft's version.
    func testGTR15SavedForTheGuitarTheDraftKeepsTheVersion() async throws {
        let (_, sources, _) = try await inSources()
        let saved = await sources.saveForGuitar(GuitarPlay(level: .melodyAndChords, capo: nil, strategy: .comfortable))
        let id = try XCTUnwrap(saved, sources.status ?? "music-core made no draft")
        let draft = try XCTUnwrap(sources.layers.draft(id))
        XCTAssertEqual(draft.name, "Гитара · мелодия и аккорды")
        XCTAssertEqual(draft.guitar, GuitarDraftVersion(level: .melodyAndChords, strategy: .comfortable, capo: 0))
        XCTAssertEqual(draft.places, 1, "the whole piece")

        let opened = await sources.openDraft(draft)
        let view = try XCTUnwrap(opened, sources.status ?? "the draft's view")
        pieces.append(view.id)
        let model = GuitarViewModel(defaults: defaults)
        model.open(nil, draft: view.draft)
        XCTAssertEqual(model.draft, id)
        XCTAssertTrue(model.offered, "«Инструмент» for «Запись» alone")
        XCTAssertFalse(model.pro)
        XCTAssertEqual(model.allowed.level, .melodyAndChords, "shown as kept, whatever the plan")
        let request = try XCTUnwrap(model.request(title: draft.name))
        let (answer, engraving) = try await model.engraving(request, options: Engraver.a4(evenBars: false), of: view.id, text: russian).get()
        XCTAssertEqual(answer.draft, id)
        XCTAssertFalse(engraving.pages.isEmpty)
        _ = model.showing(pages, answer: answer, request: request)
        XCTAssertEqual(model.sounding, GuitarPlay(level: .melodyAndChords, capo: 0, strategy: .comfortable), "the draft's version sounds")
        XCTAssertEqual(russian["guitar.save"], "Сохранить для гитары")
        XCTAssertEqual(russian["guitar.draftKeeps"], "Уровень, каподастр и аппликатура — как сохранено в черновике.")
    }

    /// GTR-16: «Поставить сюда» on the piece's own guitar view puts the note there in the latest guitar draft of the version
    /// shown, with a toast that names it and undoes the step, the draft staying; a draft that has the note there already
    /// opens with no step; with no draft of that version a new one is made first, and the toast says so.
    func testGTR16PlaceHereGoesIntoTheLatestDraftOfTheVersionWithUndo() async throws {
        let (piece, sources, _) = try await inSources()
        let play = GuitarPlay(level: .melodyAndChords, capo: nil, strategy: .comfortable)
        let saved = await sources.saveForGuitar(play)
        let id = try XCTUnwrap(saved, sources.status ?? "music-core made no draft")
        let version = try XCTUnwrap(sources.layers.draft(id)?.guitar)
        let model = guitar(pro: true)
        XCTAssertTrue(model.choose { $0.instrument = .guitar })
        XCTAssertTrue(model.choose { $0.level = .melodyAndChords })
        let shown = try await show(model, of: piece)
        XCTAssertEqual(model.version, version, "the version shown is the draft's")
        let note = try XCTUnwrap(shown.notes.first { !$0.alternatives.isEmpty })
        let other = note.alternatives[0]

        let into = await sources.placeGuitarNoteFromPiece(note.id, at: other, play: play, version: version)
        XCTAssertEqual(into, id, "the latest draft of the version shown")
        XCTAssertEqual(sources.layers.drafts.count, 1)
        XCTAssertEqual(sources.toast?.text, sources.text.format("drafts.toastStringKept", "Гитара · мелодия и аккорды", String(other.string), String(other.fret)))
        XCTAssertEqual(sources.toast?.undo, .draftStep(id))
        let moved = try await draftNotes(id, of: piece).first { $0.id.hasSuffix(".\(note.id)") }
        XCTAssertEqual(moved?.position, other)
        let told = sources.toast
        let there = await sources.placeGuitarNoteFromPiece(note.id, at: other, play: play, version: version)
        XCTAssertEqual(there, id, "the draft has it there: it opens")
        XCTAssertEqual(sources.toast, told, "no step")

        await sources.undo()
        XCTAssertNil(sources.toast)
        let undone = try await draftNotes(id, of: piece)
        XCTAssertEqual(undone.first { $0.id.hasSuffix(".\(note.id)") }?.position, note.position, "Undo takes the step back")
        XCTAssertNotNil(sources.layers.draft(id), "the draft stays")

        let melody = GuitarPlay(level: .melody, capo: nil, strategy: .comfortable)
        XCTAssertTrue(model.choose { $0.level = .melody })
        let line = try await show(model, of: piece)
        let alone = try XCTUnwrap(model.version)
        XCTAssertNil(sources.layers.latestGuitarDraft(for: alone), "no draft of this version yet")
        let single = try XCTUnwrap(line.notes.first { !$0.alternatives.isEmpty })
        let made = await sources.placeGuitarNoteFromPiece(single.id, at: single.alternatives[0], play: melody, version: alone)
        let new = try XCTUnwrap(made, sources.status ?? "a new draft")
        XCTAssertNotEqual(new, id)
        XCTAssertEqual(sources.layers.drafts.count, 2)
        XCTAssertEqual(sources.toast?.text, sources.text.format("drafts.toastStringNew", "Гитара · мелодия", String(single.alternatives[0].string), String(single.alternatives[0].fret)))
        XCTAssertEqual(russian["drafts.toastStringNew"], "Создан черновик «{0}» в Источниках: нота на {1}-й струне, {2} лад")
        XCTAssertEqual(russian["drafts.toastStringKept"], "Нота перенесена в черновик «{0}»: {1}-я струна, {2} лад")
    }

    /// GTR-17: on a guitar draft's view «Поставить сюда» is a step of that draft with its toast and Undo; a place music-core
    /// does not take is refused in its words; the notes the player moved are told the page, which draws them plum.
    func testGTR17OnTheDraftsViewAStepAndTheMovedNotesArePlum() async throws {
        let (piece, sources, _) = try await inSources()
        let saved = await sources.saveForGuitar(GuitarPlay(level: .melody, capo: nil, strategy: .comfortable))
        let id = try XCTUnwrap(saved, sources.status ?? "music-core made no draft")
        let kept = try await draftNotes(id, of: piece)
        let note = try XCTUnwrap(kept.first { !$0.alternatives.isEmpty })
        let other = note.alternatives[0]

        let placed = await sources.placeGuitarNote(note.id, at: other, of: id)
        XCTAssertTrue(placed)
        XCTAssertEqual(sources.toast?.text, sources.text.format("drafts.toastString", String(other.string), String(other.fret)))
        XCTAssertEqual(sources.toast?.undo, .draftStep(id))
        XCTAssertEqual(russian["drafts.toastString"], "Нота на {0}-й струне, {1} лад")
        let asked = await PieceCore(piece: piece.id).draftGuitar(facadeRequest(["draft": id, "display": "both"]))
        let answer = try XCTUnwrap(asked.value, asked.text)
        XCTAssertEqual(answer.moved, [note.id], "the note the player moved")
        let model = GuitarViewModel(defaults: defaults)
        model.open(nil, draft: DraftViewAnswer.Draft(id: id, name: "Гитара · мелодия", places: [], shelf: [], guitar: try XCTUnwrap(sources.layers.draft(id)?.guitar)))
        _ = model.showing(pages, answer: answer, request: "draft")
        XCTAssertEqual(model.page(russian)["moved"] as? [String], [note.id], "plum on the staff and the tablature")

        let refused = await sources.placeGuitarNote(note.id, at: .init(string: 6, fret: 0), of: id)
        XCTAssertFalse(refused, "a place music-core does not take")
        XCTAssertNotNil(sources.status, "said in its words")
        await sources.undo()
        let back = try await draftNotes(id, of: piece).first { $0.id == note.id }
        XCTAssertEqual(back?.position, note.position, "Undo")
        XCTAssertNotEqual(back?.chosen, true)
    }

    /// GTR-18: a guitar draft's row in Sources says its version in place of its places; the library shows the guitar's
    /// icon last among a piece's sources once it has a guitar draft, and «Для гитары» keeps only such pieces.
    func testGTR18SourcesAndTheLibrarySayAPieceHasAGuitarDraft() async throws {
        let (_, sources, file) = try await inSources()
        await sources.save()
        let before = await PieceSummary.read(file)
        XCTAssertEqual(try XCTUnwrap(before).guitar, false)
        let saved = await sources.saveForGuitar(GuitarPlay(level: .melodyAndChords, capo: nil, strategy: .comfortable))
        let draft = try XCTUnwrap(sources.layers.draft(try XCTUnwrap(saved, sources.status ?? "music-core made no draft")))
        XCTAssertTrue(SourcesDraftRow.caption(draft, russian).hasSuffix("гитара: мелодия и аккорды · без каподастра"))

        let summary = await PieceSummary.read(file)
        let after = try XCTUnwrap(summary, "the project file's summary")
        XCTAssertTrue(after.guitar)
        XCTAssertEqual(LibrarySource.of(after).last, .guitar, "the guitar's icon last")
        XCTAssertEqual(LibrarySource.guitar.icon, "guitar")
        XCTAssertEqual(LibrarySource.guitar.label(russian), "Гитарный черновик")

        var guitarPiece = LibraryEntry(url: file, title: "Für Elise", composer: nil, tags: [], modified: Date())
        guitarPiece.sources = LibrarySource.of(after)
        let pianoPiece = LibraryEntry(url: URL(fileURLWithPath: "/pieces/other.motiff.json"), title: "Other", composer: nil, tags: [], modified: Date())
        var query = LibraryQuery()
        query.forGuitar = true
        XCTAssertEqual(LibraryShelf.apply([guitarPiece, pianoPiece], query, locale: Locale(identifier: "ru")).map(\.title), ["Für Elise"])
        XCTAssertEqual(russian["library.forGuitar"], "Для гитары")
    }

    /// GTR-19: Settings «Моя гитара» says the guitar the versions are laid out and sound for: acoustic, steel strings,
    /// standard tuning; nothing to choose yet.
    func testGTR19MyGuitarIsTheSteelStringGuitarInStandardTuning() {
        XCTAssertEqual(russian["settings.section.guitar"], "Моя гитара")
        XCTAssertEqual(russian["settings.guitar.steel"], "Акустическая, стальные струны")
        XCTAssertEqual(russian["settings.guitar.standard"], "Стандартный (E A D G B E)")
        XCTAssertEqual(russian["settings.guitar.hint"], "Гитарные версии раскладываются и звучат для этой гитары. Другие гитары и строи появятся позже.")
        XCTAssertEqual(english["settings.section.guitar"], "My guitar")
        XCTAssertEqual(english["settings.guitar.steel"], "Acoustic, steel strings")
        XCTAssertEqual(GuitarViewAnswer.Instrument.standard, GuitarViewAnswer.Instrument(tuning: [64, 59, 55, 50, 45, 40], frets: 20))
    }
}
