# Code map: iPad `Workspace/`, the guitar's data

Part of [`workspace.md`](workspace.md). v1.9 и-1, ADR 0038: the piece's notes as a guitar version that music-core works
out (`guitar.view`), sounded with the guitar. ADR 0041 decision 5 drops the guitar's interface: the 2.0 cutover deleted
its view, menu, «Гриф», Insights' trials and the guitar draft's controls; its data stays until a decision on it
(`docs/v20-kept-layer.md`, «Stage 1: what remains»). Edge cases: `docs/ui-edge-cases.md` E-guitar-1 to 31.

## Files

- `Platform/GuitarChoice.swift`: `GuitarChoice`, the piece's choice (piano or guitar, level, capo, notation, fingering),
  kept on this iPad by project id (`PieceChoice`, `motiff.guitar.<id>`); `asksPro(from:)`, `allowed(pro:)`. `GuitarPlay`:
  the fields `guitar.view` and `playback` take. `GuitarTrial`.
- `Platform/GuitarAnswer.swift`: `GuitarViewAnswer` (MEI, capo, chords, shapes, facts, the notes' places).
- `Playback/Instrument.swift`: `Instrument.guitar` and its sound (`src/shared/wwwroot/audio/guitar`).
- The guitar draft through Sources: `SourcesController.saveForGuitar(_:semitones:)`,
  `placeGuitarNoteFromPiece(…)` ([sources](sources.md)); `SourceLayers.latestGuitarDraft`.

## The page

`Scripts/score/chord-legend.ts`, `ipad-page/page-guitar.ts` ([score-page](../score-page.md)), `Web/score.css`
(`data-guitar`). The page contract's guitar messages stay until the decision (`docs/v20-kept-layer.md`).

## The contract others may rely on

No 2.0 screen shows a guitar version; a piece opens on its notes whatever `GuitarChoice` holds.

## The state it owns

`GuitarChoice` per piece in `UserDefaults`; nothing in the project file.

## Baseline entries that protect it

The old UX baseline's `GTR-*` entries went with the interface. Tests: `GuitarDraftTests`, `GuitarViewTests`,
`InstrumentTests`; node tests `chord-legend`, `page-guitar`; core `GuitarPlaybackTests`.
