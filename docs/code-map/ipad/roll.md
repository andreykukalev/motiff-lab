# Code map: iPad `Roll/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Roll`: `RollController`, `RollHolder`,
`RollRhythmStrip` (`.swift`), the falling notes' web view with `Web/roll.js`. The page is mapped in
[`../roll.md`](../roll.md); who shows it, `PolkaLanesModel` and `PolkaLanes`, in [`polka-piece.md`](polka-piece.md).

- `RollController.swift`: the web view, the piece's notes loaded into it (`show(_:semitones:hand:dark:)`, of one hand alone by `RollAnswer.of`, typed from
  `PieceCore.roll`), what it is told and keeps for a load again (`position`, `bind`, with `once` for a piece that falls once, the appearance, `showNames`), the steps
  of the scale (`step`) and what comes back (`zoom`, `playheadMoved`, `playheadGestured`, `blankTapped`, `keyPressed`, `spacePressed`).
  A load that failed and showed nothing is `failed`; `retry` asks again (`RollLoadTests`). `notes` are those shown, for
  what sounds at a place (`RollAnswer.sounding(at:)`, `Platform/RollPage.swift`).
- `RollController.edit(_:with:)` (B-31): the notes of a try edited, a new payload and what is edited told in one go; `Platform/RollEdit.swift`: `RollEdit`,
  its `Asked` (`RollEvent.edit`) and `RollAnswer.Placed`, a note where it stands. Who edits: `PolkaTryNotes` ([`polka-draft.md`](polka-draft.md)).
- `RollRhythmStrip.swift` (B-42): the two hands' rhythm in the lanes' place (`RhythmHandsAnswer`, `RollPage.rhythm`); it
  owns what the strip shows, with its words (`show`, `RollRhythmWords`) and tells the page at once and again on each load (`loaded`).
- `RollHolder.swift`: `ScoreRollView` and its `RollHolder`, the web view on the screen, filling it at every layout.

## The contract others may rely on

- The page's functions, messages and scale steps are `tests/contracts/roll-page.json`, through `RollPage`
  (`RollCommand`, `RollZoomStep`, `RollPosition`) and `RollEvent` (`RollZoom`) only: no other file builds
  `roll.<function>(…)`.
- A load again (a new web content process, another key) is told everything kept.

## Baseline entries that protect it

UX baseline: `PLAY-02`, `ROLL-01`.
