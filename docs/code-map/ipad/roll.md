# Code map: iPad `Roll/`

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `RollPickSwitch`, `WorkspaceSession` (`.swift`) are gone with it. What is said of them is history; the kept
files' entries stand.

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Roll`.

## Files

`DrawerFrame`, `RollController`, `RollDrawer`, `RollPickSwitch`, `RollPlace`, `RollTools` (`.swift`): the roll in the drawer, with `Web/roll.js`. The
roll itself and the Swift side are mapped in [`../roll.md`](../roll.md).

- `RollController.swift`: the web view and what the roll is told and kept
  for a load again (selection, tuplets, highlight, editor, input, passage, lanes, position); the notes it
  loads come typed from `PieceCore.roll` (`RollAnswer`, B7); every call into the page
  goes through its `RollPage` (`Platform/RollPage.swift`) and every message comes in decoded as `RollEvent`s (`Platform/RollEvent.swift`)
  (`received` → the callbacks `picked`, `cleared`, `spanPicked`, `notesPicked`, `playheadMoved`, `noteEdited`, …).
  `hidden` (v1.18): the notes closed (`ClosedNotes.hiddenOnRoll`), left out of the answer it loads (`RollAnswer.without`),
  so the roll is empty there and lights no key. A load that failed and showed nothing is `failed` (`problem`, cleared by the next load that shows notes): `RollSurface`
  (`RollTools.swift`) says so in the roll's place (v1.4 r-1b, `RollLoadTests`).
  `RollRhythmStrip.swift` (2.0 stage 3): the two hands' rhythm in the roll's place (`RhythmHandsAnswer`,
  `RollPage.rhythm`); it owns what the strip shows (`show`) and tells the page at once and again on each load, which
  it follows by the roll's published `loaded`. In 2.0 the one roll is `PolkaRhythmModel.roll`, shown in «Крупно» (`RollPlace.focus`).
  `frame()` (the zoom and view for the "Notes" view) is its, since B7. `page` is settable: a workspace scenario
  (`tests/ipad/Baseline/WorkspaceSession.swift`) puts a recording `RollPage` there.
- `RollHolder.swift`: where the roll's one web view is on screen: `ScoreRollView` and its `RollHolder`, one per place,
  of which only the newest holder of the place shown (`RollController.place`, `RollPlace.holder`) has the web view.
- `RollTools.swift`: `RollPick` (bars or beats from a `RollRange`, by `byBeats`), the zoom's words on `RollZoom`, the
  drawer's height, `RollPlace`, the mode switch, the zoom controls, the note editor's tools.
- `RollPlace.swift`: `RollPickShape`, `RollPlaceInput` (`place`, `stylus` added to `RollInput.page`);
  `RollPickSwitch.swift`: «Рамка | Лассо» and the shapes' words (`RollPickShape.label`).

## The contract others may rely on

- The page's functions and messages are `tests/contracts/roll-page.json` (B7), through `RollPage` and `RollEvent` only:
  no other file builds `roll.<function>(…)` (`tests/shared/roll-page-contract.test.mjs` checks the Swift sources).
- The callbacks and methods `Workspace` wires (`picked`, `byBeats`, `cleared`, `notesPicked`, `spanPicked`, `show`,
  `showSelection`, `bind`, `position`, `frame`, …) keep their names: track W calls them.
- A call is sent as it always was: `Task { await page.… }` where the controller wrote the state, the load's resends
  awaited one after another.

## The state it owns

The mode chosen, the zoom reported, the colouring, the pick shape (`roll.pickShape`), and the last selection, tuplets,
highlight, editor, input and position sent, which a load again (a new web content process, another naming) sends again.

## Baseline entries that protect it

UX baseline: `ROLL-01`. Quality ratchet: the folder edges of `RollController`, `RollDrawer`, `RollPlace`, `RollTools` (their edges to
`Workspace: NoteEditorState` went in v1.6 i-8).
