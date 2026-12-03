# Code map: iPad `Workspace/`, the guitar view

Part of [`workspace.md`](workspace.md), beside [`workspace-larger-notes.md`](workspace-larger-notes.md). v1.9 и-1, ADR
0038, UX «Гитара в приложении» 1а/2б/3а: «Инструмент» in the top strip shows the piece's notes as a guitar version that
music-core works out (`guitar.view`) and sounds it with the guitar. Nothing is saved in the project. Edge cases:
`docs/ui-edge-cases.md` E-guitar-1 to 18.

## Swift

- `Platform/GuitarChoice.swift`: `GuitarChoice`, the piece's choice (piano or guitar, level, capo, notation, fingering),
  kept on this iPad by project id (`motiff.guitar.<id>`, as `ViewStates` keeps the views); `asksPro(from:)` (weighed against what shows), `allowed(pro:)`
  (the free view: «Мелодия», the capo music-core chooses, «Удобная»). `GuitarPlay`: the fields `guitar.view` and
  `playback` take. `Platform/GuitarAnswer.swift`: `GuitarViewAnswer` (MEI, capo, chords, shapes, facts; for «Гриф» the notes' places and the instrument).
- `ScoreGuitar.swift`: `GuitarViewModel` (the controller's `guitar`): the choice, `pro` (the account's plan, the same as
  scanning's, `account.allows(.scan)`), `proAsked`, the version `shown`, the versions laid out by request and options (4
  kept; failures kept until the notes change, `hasFailed` asked first so the problem line says it once),
  `page` (what `page-guitar.ts` is told). The controller's part: `chooseGuitar`, `allowGuitar`, `guitarPages` (what
  `pagesToShow` shows in place of the piano's notes, laid out with the same options, `Engraver.guitar` leaving room for
  the legend), `penRefusedOnGuitar`, `sendGuitarNow` (after each render). `ScoreWorkspace.guitarSounds`: the player
  follows the page (`Player.guitar`, `Player.instrument`).
- `InstrumentMenu.swift`: `InstrumentButton` (neutral, `BarActionStyle`, beside the Circle in `ScoreBar`; the kit's `piano` or `guitar` icon for
  the instrument on) and
  `InstrumentMenu` (the popover: «Фортепиано | Гитара», «Что играть», «Каподастр», «Запись», «Аппликатура», PRO tags,
  the Pro line as scanning's). Shows `allowed`; offered on the piece's own notes only.
- `Pill.swift`: «Голоса» in place of «Руки» at «Мелодия и бас»; none at one line; the drawer button with the
  `fretboard` icon and «Гриф» while a guitar version sounds (`player.guitar`). `MorePanel.swift`: the guitar's credit.
- «Гриф» (v1.9 и-2, E-guitar-11 to 18): `ScoreScreenRoll.rollDrawer` puts `FretboardDrawer` in the drawer's frame
  (`Roll/DrawerFrame.swift`) in place of the roll while `guitar.shown`. `Fretboard.swift`: `Fretboard`, what the board
  shows from `guitar.view`'s notes (`GuitarViewAnswer.notes`, `instrument`), the selection (picked, else its `noteIds`)
  and `player.tick` in the voices heard (`GuitarVoices.heard`, `holds`, `Player.guitarVoicesHeard`), each place once, lit
  while it sounds; its head and line in the interface's words. `FretboardBoard.swift`: `FretboardLayout` (where the
  strings, frets and dots are, `spot(at:of:)` the tap) and `FretboardBoard`, the canvas. `FretboardDrawer.swift`: the
  head (name, place, Clear selection, «Свернуть»), the board, the line; a lit place tapped → `ScoreController.selectNotes`.

## The page

`Scripts/score/chord-legend.ts`, `ipad-page/page-guitar.ts` ([score-page](../score-page.md)), `Web/score.css`
(`data-guitar`, `harm.inferred`, the legend's strokes in the notation's ink).

## Tests

`tests/ipad/MotiffLabTests/FretboardTests.swift` («Гриф»: the places read, the lit notes, the capo, the words, the tap);
`tests/ipad/MotiffLabTests/GuitarViewTests.swift` (the choice kept, the Pro part, the requests, the tab ids, the page
told, the answer read, a real piece's guitar version laid out); node tests `chord-legend`, `page-guitar`; core
`GuitarPlaybackTests`.
