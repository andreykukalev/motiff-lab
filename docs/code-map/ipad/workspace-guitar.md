# Code map: iPad `Workspace/`, the guitar view

Part of [`workspace.md`](workspace.md), beside [`workspace-larger-notes.md`](workspace-larger-notes.md). v1.9 и-1, ADR
0038, UX «Гитара в приложении» 1а/2б/3а: «Инструмент» in the top strip shows the piece's notes as a guitar version that
music-core works out (`guitar.view`) and sounds it with the guitar. Nothing is saved in the project. Edge cases:
`docs/ui-edge-cases.md` E-guitar-1 to 31.

## Swift

- `Platform/GuitarChoice.swift`: `GuitarChoice`, the piece's choice (piano or guitar, level, capo, notation, fingering,
  «Пальцы»: [fingering](workspace-fingering.md)),
  kept on this iPad by project id (`PieceChoice`, `motiff.guitar.<id>`); `asksPro(from:)` (weighed against what shows), `allowed(pro:)`
  (the free view: «Мелодия», the capo music-core chooses, «Удобная»). `GuitarPlay`: the fields `guitar.view` and
  `playback` take. `Platform/GuitarAnswer.swift`: `GuitarViewAnswer` (MEI, capo, chords, shapes, facts; for «Гриф» the notes' places and the instrument).
- `ScoreGuitar.swift`: `GuitarViewModel` (the controller's `guitar`): the choice, `pro` (the account's plan, the same as
  scanning's, `account.allows(.scan)`), `proAsked`, the version `shown`, the versions laid out by request and options (4
  kept; failures kept until the notes change, `hasFailed` asked first so the problem line says it once),
  `page` (what `page-guitar.ts` is told). The controller's part: `chooseGuitar`, `allowGuitar`, `guitarPages` (what
  `pagesToShow` shows in place of the piano's notes, laid out with the same options, `Engraver.guitar` leaving room for
  the legend), the Pen refused by `penRefusal` (one rule with another key, [key](workspace-key.md)), `sendGuitarNow` (after each render). `ScoreWorkspace.guitarSounds`: the player
  follows the page (`Player.guitar`, `Player.instrument`).
- `InstrumentMenu.swift`: `InstrumentButton` (neutral, `BarActionStyle`, beside the Circle in `ScoreBar`; the kit's `piano` or `guitar` icon for
  the instrument on) and
  `InstrumentMenu` (the popover, the instrument alone since v1.13, the key being the shelf's [key](workspace-key.md): «Фортепиано | Гитара», «Что играть», «Каподастр», «Запись», «Аппликатура», PRO tags,
  the Pro line as scanning's). Shows `allowed`; offered on the piece's own notes only.
- `Pill.swift`: «Голоса» in place of «Руки» at «Мелодия и бас»; none at one line; the drawer button with the
  `fretboard` icon and «Гриф» while a guitar version shows (`fretboard`, from `GuitarViewModel.shown`). `Account/Licences.swift` (Settings · About, v1.12): the guitar's credit.
- «Гриф» (v1.9 и-2, E-guitar-11 to 19): `ScoreScreenRoll.rollDrawer` puts `FretboardDrawer` in the drawer's frame
  (`Roll/DrawerFrame.swift`) in place of the roll while the version shows (`GuitarViewModel.fretboard`, made with
  `shown`); the roll is then off screen (`ScoreWorkspace.rollInDrawer`, `guitarShownChanged`). `Fretboard.swift`:
  `Fretboard`, one for the version (`guitar.view`'s notes and `instrument`): the frets drawn, the selection's places worked
  out once per selection, and `at(tick, selection:, voices:)` finding only the notes sounding (`GuitarVoices.heard`,
  `holds`, `Player.guitarVoicesHeard`); `FretboardFrame`, what shows at a moment (places once, lit while they sound),
  its words and the tap's rule (`pick`). `FretboardBoard.swift`: `FretboardLayout` (where the strings, frets and dots
  are, `spot(at:of:)`) and `FretboardBoard`, the canvas, equal by its frame so it is drawn again only when that changes.
  `FretboardDrawer.swift`: the head (name, place, Clear selection, «Свернуть»), the board, the line. The pill's button
  follows `shown` too (`Pill.fretboard`).

- Insights «Гитара» and the cards (v1.9 и-3, E-guitar-20 to 25): `GuitarViewModel.show` tells the version's facts
  as they change (`factsShown`, wired in `ScoreWorkspace.wire` to `InsightsController.showGuitar`, [insights](insights.md)).
  A tablature's number or a chord name tapped (`PageEvent.tabNote`, `.chordName`) goes to `ScoreController.pickOnGuitar`:
  any card at a mark closes, `GuitarViewModel.pickNote` / `pickChord` open `card` (`GuitarCard`, the mark's place; moved
  by `moveCardAtMark`, closed by `closeCardAtMark` and by another version). `GuitarCards.swift`: `GuitarCard`,
  `GuitarCardContent` in `ScoreScreen.cardAtMark` (`DraftCardAtMark`), `GuitarNoteCard` (the place, `alternatives`,
  «Поставить сюда», Pro, `put`), `GuitarChordCard` and `ChordDiagram` (from the shape's `baseFret`, music-core's, as the legend; drawn with
  `FretboardBoard.swift`'s `GraphicsContext` helpers).

- The guitar draft (v1.9 и-4, ADR 0038 section 8, E-guitar-26 to 31): `ScoreGuitarDraft.swift`:
  `ScoreWorkspace.saveForGuitar` («Сохранить для гитары» in `InstrumentMenu`, `save`) and `placeInGuitarDraft` («Поставить сюда» on the
  piece's own view: the latest draft of the version shown, `GuitarViewModel.version`, `SourceLayers.latestGuitarDraft`, else a new one) make the draft through Sources (`SourcesController.saveForGuitar`,
  `placeGuitarNoteFromPiece`, [sources](sources.md)) and open it with `showDraft`; `ScoreScreenContent.saveForGuitar`
  (Pro weighed: `GuitarViewModel.refuseWithoutPro`) and `guitarPlacing` (the card's `place`: on a guitar draft's view a
  step, `placeGuitarNote`, then `reopen`). A guitar draft's view: `GuitarViewModel.open(_:draft:)` takes the draft's
  version (`DraftViewAnswer.Draft.guitar`, set by `SourcesController.openDraft` from the sources' list) and asks
  `drafts.guitar` (`PieceCore.draftGuitar`) instead of `guitar.view`; `sounding` is the draft's version (`allowed.play`, its capo explicit); `page` tells `moved` (`GuitarViewAnswer.moved`, the notes `chosen` by the player),
  plum on the page (`page-guitar.ts markMoved`). On a guitar draft's view «Инструмент» offers only «Запись» (`InstrumentMenu.display`, the same control; kept when the
  view opens again after a step). Insights' trials: `GuitarTrials.swift` `GuitarTrialsRow` (in the stream's
  «Гитара» group through `InsightsSheet.trials`), `GuitarTrial` in `Platform/GuitarChoice.swift`,
  `GuitarViewModel.tryOut`, `tried`, `takeTrialBack`, `ScoreController.tryGuitar`, `takeGuitarTrialBack`. Settings «Моя
  гитара»: `SettingsSheet` section `instrument` (shown, not chosen).

## The page

`Scripts/score/chord-legend.ts`, `ipad-page/page-guitar.ts` ([score-page](../score-page.md)), `Web/score.css`
(`data-guitar`, `harm.inferred`, the legend's strokes in the notation's ink).

## Tests

`tests/ipad/MotiffLabTests/GuitarDraftTests.swift` (the draft's answers, its row, its view, the trials, the library's
badge and filter); `tests/ipad/MotiffLabTests/GuitarInsightsTests.swift` (Insights «Гитара», the cards, the diagram);
`tests/ipad/MotiffLabTests/FretboardTests.swift` («Гриф»: the places read, the lit notes, the capo, the words, the tap);
`tests/ipad/MotiffLabTests/GuitarViewTests.swift` (the choice kept, the Pro part, the requests, the tab ids, the page
told, the answer read, a real piece's guitar version laid out); node tests `chord-legend`, `page-guitar`; core
`GuitarPlaybackTests`.
UX baseline: `GTR-01` to `GTR-14` (`Baseline/GuitarBaselineTests`, its helpers in `GuitarBaselineCase` there) and `GTR-15`
to `GTR-19`, the guitar draft (`Baseline/GuitarDraftBaselineTests`), over music-core on Für Elise.
