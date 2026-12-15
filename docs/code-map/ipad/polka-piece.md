# Code map: iPad `Workspace/PolkaPiece/` (the piece screen of «Полка»)

Index: [`../ipad.md`](../ipad.md), part of [`workspace.md`](workspace.md). Folder:
`src/ipad/App/MotiffLab/Workspace/PolkaPiece`. Version 2.0's piece screen (0041, stage 1), built of the kit
([polka-kit](polka-kit.md)) on the kept layer (`docs/v20-kept-layer.md`). Until the cutover it opens only in a Debug
build launched with `-ml-polka`; the old interface stays the app's.

## Files

- `PolkaPieceEntry.swift`: `LibraryView.root` (the app's root: the library, or under `-ml-polka` the entry in its place)
  and, Debug only, `PolkaPieceEntry`: the piece opened last (`LibraryModel.reopenLast`) when it is notes, else the
  starter piece; `-ml-polka-panel` opens a sample panel; «Библиотека» leaves for the app's library.
- `PolkaPieceSession.swift`: the open piece's `ScoreController` (`mode: .select, gestures: .kit`, one web view while
  the piece is open, `Web/polka-score.html`) and `Player`, wired as the playback model asks (`wire`: a tap sets the
  sound's position, the place is what plays, the playheads follow); the place's notice («Вернуть прежнее»), the bar
  moves that stand for the gestures (`moveEdge`, `moveSound`, `chooseSoundBar`, `turn`), the stretch in view for the strip.
- `PolkaPieceLife.swift`: the sound loaded and the resume point read as the screen opens; the resume point and the
  project file written as the app leaves it and as it goes (re-homed from `ScoreWorkspaceLife`, which goes at the cutover).
- `PolkaPieceScreen.swift`: one layout for both orientations (top bar, notes, strip, shelf; the panel beside the notes
  in landscape, under them in portrait), so the web view stays through a turn; the page told the view for the shape.
- `PolkaPieceTopBar.swift`, `PolkaPieceNotes.swift` (the web view and its VoiceOver elements: the notes with the
  gestures' actions, the place's edges and the sound's start adjustable a bar at a time), `PolkaPieceStrip.swift` (the
  whole piece in one line), `PolkaPieceShelf.swift` (place block, Play; two rows in portrait),
  `PolkaPiecePanelHost.swift` (`PolkaPiecePanelLayout`: where a panel stands and its portrait height; the grab handle and
  «Выше или ниже»).
- `PolkaSpeed.swift`: the `os_signpost` intervals of `docs/performance-baseline.md` (category `speed`): `tap`,
  `panel.first-frame`, `page-turn`, `rotation.blank-frame`, `play.sound`.
- The words: `polkaPiece.*` in `Workspace/Words/Workspace.{en,ru}.json`. The page: `src/ipad/App/Web/polka-score.html`
  and `polka-score.css` (the stage-1 marks in the kit's look, every value a `--polka-*` token, the other marks hidden).

## The contract others may rely on

- The screen draws, the session decides: a later lane adds its shelf items (`PolkaPieceShelf`'s `items`, `second`), its
  top bar controls (`PolkaPieceTopBar`'s `trailing`) and its panel (the screen's `panel`) without a second owner of the
  place, the sound or the pages.
- Every value is a kit token by name (`tests/shared/polka-kit.test.mjs` covers this folder too).

## The state it owns

The session: the notice, the stretch in view, whether the sound plays or failed, the resume point's id. The screen: the
open panel and its portrait height. The place, the sound's position and the pages stay their models'
(`SelectionModel`, `Player`, `ScoreController.pages`).

## Baseline entries that protect it

None yet. Tests: `tests/ipad/MotiffLabScreens/PolkaPieceUITests.swift`, `tests/ipad/MotiffLabTests/PlaceSelectionTests.swift`
(`InputRules.Gestures.kit`), `tests/shared/selection-places.test.mjs` and `selection-place-layer.test.mjs` (the `touch` rule).
