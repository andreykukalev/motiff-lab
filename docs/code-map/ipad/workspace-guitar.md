# Code map: iPad `Workspace/`, the guitar view

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `FretboardTests`, `GuitarInsightsTests`, `GuitarTrials`, `ScoreGuitarDraft` (`.swift`) are gone with it. What is
said of them is history; the kept files' entries stand.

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
