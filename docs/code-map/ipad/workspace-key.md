# Code map: iPad `Workspace/`, another key

Part of [`workspace.md`](workspace.md), beside [`workspace-guitar.md`](workspace-guitar.md). v1.10 key-ipad, spec
«Другая тональность», ADR 0027 section 10: the piece's notes shown and played moved by a number of semitones that music-core works out per call ("semitones", facade 17). Nothing is saved in the project. Edge
cases: `docs/ui-edge-cases.md` E-key-1 to 22. The 2.0 cutover deleted its control (ADR 0041); the piece screen's
header reads the written key from `KeyViewModel` (`PolkaPieceHeader`), and no 2.0 screen moves it yet.

## Swift

- `Platform/PieceChoice.swift`: `PieceChoice`, a choice of how a piece shows kept on this iPad by project id
  (`prefix` + id): `saved`, `keep`. `GuitarChoice` (`motiff.guitar.`) and `KeyChoice` (`motiff.key.`) are its two.
- `Platform/KeyChoice.swift`: `KeyChoice` (semitones, −12…12; `stepped`, `fields` adds "semitones" only when moved,
  `badge` «+3»/«−2»); `NotationKeyAnswer`, notation's "key" (original, shown, written, circle; `CircleKey.position`).
  `PieceCore.notationKey` asks it of bar 1.
- `ScoreKey.swift`: `KeyViewModel` (the controller's `keyModel`), the one owner: `choice`, `offered` (a project id: the
  piece's own notes, never a draft's view), `shown` (what every call sends), `answer`, `read`.
  Controller: `readKey` (as a piece opens), `penRefused` (one rule for notes not written: guitar
  or key), `sendInkHiddenNow` (page `inkHidden` after each render). Guitar and key drafts:
  `SourcesController.saveInKey` (`drafts.newInKey`).
- Pages: `pagesToShow` → `notesPages(semitones:)`; `LargerNotesModel` keeps layouts by options and semitones
  (`engraving`, `hasFailed`, `showing` counts a key change as a new layout so the render lands in place);
  `movedA4Pages`; `Engraver.engrave` / `engraveCard(semitones:)`.
- Guitar drafts in another key: `SourcesController.saveForGuitar(_:semitones:)`, `placeGuitarNoteFromPiece(…semitones:)`.

## The page

`ipad-page/page-ink-hidden.ts` `inkHidden` → `body[data-ink-hidden]` hides `#ink` and `#ahead .ink` (`Web/score.css`);
`data-guitar` hides the margin notes and highlights only.

## Tests

`tests/ipad/MotiffLabTests/KeyViewTests.swift` (kept per piece, the steps, the badge, the requests, the answer decoded,
a real piece read and moved, the Pen refused, concert mode's pages); `PdfNotesTests` (the Notes' project); node
`page-ink-hidden`, `page-guitar`; core `KeyFacadeTests`. UX baseline: `KEY-*` (`Baseline/KeyBaselineTests`, over
music-core on Für Elise in Russian).
