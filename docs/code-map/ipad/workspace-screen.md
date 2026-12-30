# Code map: iPad `Workspace/`, the kept models of the old score screen

Part of [`workspace.md`](workspace.md). The 2.0 cutover deleted the old score screen and its views (ADR 0041,
`docs/v20-kept-layer.md`); these models stayed, with no view of their own until the stage that shows them. The piece
screen of today is [polka-piece](polka-piece.md), the library [polka-library](polka-library.md).

## Files

- `LibrarySync.swift` (no interface, v2.0 stage 0): the one owner of the sync passes (`refresh`, the playlists file
  given to `CloudSync.playlists`; `askUntilAnswered`, again and again while the account is on the screen), what they found (`online`, `overQuota`, `conflicts`), Get it here (`getHere`) and
  Delete here and online (`deleteHereAndOnline`); `PolkaLibraryRoot` asks for a pass, also with a piece open, leaving
  its file (`CloudSync.inUse`).
- `PieceIntro.swift` (v1.15 doors): whether the piece held work as it opened (`worked`: marks, bookmarks, drafts, a
  guitar version, read by `PieceSummary.read(_:drafts:)` from its file), the one owner of «Знакомство»'s offer, kept
  once shown by file name (`motiff.pieceIntro.done`; the walk turns it on with `-ml-screens-intro`). No 2.0 screen
  shows it yet.
- `ClosedNotes.swift` (v1.18 «Сначала сам»): the one owner of closed notes (`ScoreController.closedNotes`):
  `close(selection, hands:)` (`PlayerHands`), `setHands`, `show(part)` (notes by id, a hand), `open`, `end`;
  the hands as music-core's `roll` gives them (`readClosedNotes`), so one hand closed is what the right hand's play
  plays; `changed` tells the page's `closed`; `sendClosedNow` after each render. Never saved,
  never in undo. Since 2.0 stage 3: `move` (the shelf's arrow takes the closing to the neighbouring own phrase, the
  same hands, its notes' hands from the piece's notes read once, no frame of another hand), `differs` with
  `toggleDiffers` (the bars marked «сыграл иначе» while open after a try, gone with the next try) and what the page
  is sent of them (`differsArgument`; `ScoreController.sendClosedNow`, `postClosed`). Offered by `PolkaHiddenNotes`
  ([polka-piece](polka-piece.md)). Tests: `ClosedNotesTests`.
- `SelectionNext.swift`: «Дальше»'s steps, a typed `Move`, by the selection's own length or by phrases, clamped at the
  piece's end, `startPhrase` for «С фразы N», and `ScoreController.select(_:)`, which selects and reveals. The piece
  screen's arrows to the neighbouring own phrases use `select(_:)` (`PolkaPhraseArrows`); `steps` stays as the kept layer
  (SEL-06's baseline test). Tests: `ShelfTests`.
- `SheetPicture.swift` (1.35, in place of v1.12's `NotesPicture`): a picture of the score's page, packed, and whether it is still what the
  page would show (its size, «Вид страницы», the instrument and key, the settings).
- The pieces of the stack made ready (1.35, brief part 11): `PiecesAhead.swift` (`PiecesAhead`, made by `PolkaOpenPieces`, in the
  environment; `loading`, the pieces whose PDF is on its way to this iPad, for their rows; at most 8 pieces of 64 MB together opened in
  music-core 3 s after the last change, `take`n by the library's opening through `HeldPieces.ahead`) and `FirstSheets.swift` (their first
  sheets drawn one by one on one page under the app's view, in the room the notes had last, `PolkaNotesRoom`).
- `RecordingWave.swift`: a recording's levels (`RecordingSound.levels(of:every:)`) with their `window` in milliseconds:
  100 by default, `fine` (20) for the recording's screen of 2.0 stage 2. `read(_:every:kept:)` reads them off the main
  thread through `RecordingLevelsCache`; `columns(_:)` draws the whole recording, `columns(_:from:to:)` any stretch of
  time, both as shares of the loudest level of all; `moment`, `share`. The recording's screen draws them
  ([polka-recording](polka-recording.md)), laid out in rows by `RecordingWaveRows.swift` (seconds a row from the kit's
  width of a second, a moment's row and place, a touch's moment, a segment's part of a row, the time labels; whole
  milliseconds, no view); `RecordingMarkPresses.swift` drops a press of «Отсюда» or «Досюда» that follows another at
  once; `RecordingWaveZoom.swift`, `RecordingSoundChoices.swift` and `RecordingWorkKeeper.swift` are that screen's
  rules of the wave drawn close and of the sound kept (named in its map); `RecordingSeed.swift` (Debug) makes the
  walk's recordings for `-ml-screens-recording` and `-ml-screens-materials`, `WorkedPieceSeed.swift` (Debug) its piece
  with phrases of one's own for `-ml-screens-worked` and `WorkedTakesSeed.swift` (Debug) that piece's recordings of
  oneself for `-ml-screens-takes`. `RecordingLevelsCache.swift`: the levels kept in the app's Caches (`RecordingLevels/`), one file for a
  sound and a window, good only for the file they were read from (its size and date); never beside the sound, whose
  folder `OriginalSounds.file` lists. Tests: `RecordingWaveTests`, `RecordingWaveRowsTests`, `RecordingWaveZoomTests`.

## The contract others may rely on

Each model is the one owner of its state; a screen reads it and calls its methods, and words what it tells.

## The state it owns

The sync's findings (`LibrarySync`), the intro's offers shown (`UserDefaults`), the closed notes (memory only).

## Baseline entries that protect it

None in the UX baseline since the cutover. Tests: `ClosedNotesTests`, `ShelfTests`, `PieceIntroTests`,
`SheetPictureTests`, `HeldPiecesTests` (`PiecesAhead`), `RecordingWaveTests`.
