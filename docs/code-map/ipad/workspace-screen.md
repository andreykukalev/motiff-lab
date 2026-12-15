# Code map: iPad `Workspace/`, the kept models of the old score screen

Part of [`workspace.md`](workspace.md). The 2.0 cutover deleted the old score screen and its views (ADR 0041,
`docs/v20-kept-layer.md`); these models stayed, with no view of their own until the stage that shows them. The piece
screen of today is [polka-piece](polka-piece.md), the library [polka-library](polka-library.md).

## Files

- `LibrarySync.swift` (no interface, v2.0 stage 0): the one owner of the sync passes (`refresh`, the playlists file
  given to `CloudSync.playlists`), what they found (`online`, `overQuota`, `conflicts`), Get it here (`getHere`) and
  Delete here and online (`deleteHereAndOnline`); `PolkaLibraryRoot` asks for a pass, also with a piece open, leaving
  its file (`CloudSync.inUse`).
- `PieceIntro.swift` (v1.15 doors): whether the piece held work as it opened (`worked`: marks, bookmarks, drafts, a
  guitar version, read by `PieceSummary.read(_:drafts:)` from its file), the one owner of «Знакомство»'s offer, kept
  once shown by file name (`motiff.pieceIntro.done`; the walk turns it on with `-ml-screens-intro`). No 2.0 screen
  shows it yet.
- `ClosedNotes.swift` (v1.18 «Сначала сам»): the one owner of closed notes (`ScoreController.closedNotes`):
  `close(selection, hands:)` (`PlayerHands`), `setHands`, `show(part)` (notes by id, a hand, the roll), `open`, `end`;
  the hands as music-core's `roll` gives them (`readClosedNotes`), so one hand closed is what the right hand's play
  plays; `changed` tells the page's `closed` and the roll's `hidden`; `sendClosedNow` after each render. Never saved,
  never in undo. Tests: `ClosedNotesTests`.
- `SelectionNext.swift`: «Дальше»'s steps, a typed `Move`, by the selection's own length or by phrases, clamped at the
  piece's end, `startPhrase` for «С фразы N», and `ScoreController.select(_:)`, which selects and reveals. The piece
  screen's «+ дальше» and the neighbouring stretches use it with no phrases (`PolkaPiecePlaying`). Tests: `ShelfTests`.
- `NotesPicture.swift` (v1.12): the notes' last picture, shown by `NotesPictureView` over the page while the live page
  is drawn under it (`ScoreController.holdPicture`, `keepPicture`); it waits for the PDF's view to return (stage 6).
- `RecordingWave.swift`: the levels of every 100 ms of a recording's sound (`RecordingSound.levels(of:)`), for a piece
  that is only its recording; no 2.0 screen draws them yet. Tests: `RecordingWaveTests`.

## The contract others may rely on

Each model is the one owner of its state; a screen reads it and calls its methods, and words what it tells.

## The state it owns

The sync's findings (`LibrarySync`), the intro's offers shown (`UserDefaults`), the closed notes (memory only).

## Baseline entries that protect it

None in the UX baseline since the cutover. Tests: `ClosedNotesTests`, `ShelfTests`, `PieceIntroTests`,
`NotesPictureTests`, `RecordingWaveTests`.
