# Code map: iPad `Workspace/`, drafts' views

**2.0 cutover (2026-12-15):** the old interface is deleted (ADR 0041, `docs/v20-kept-layer.md`); of the files this map
names, `DraftAnchorCard`, `DraftAssistant`, `DraftBridgeCard`, `DraftMap`, `DraftPlaceCard`, `DraftSeamCard`,
`DraftStructureControls`, `ScoreDraftViews`, `ScoreWorkspaceDrafts` (`.swift`) are gone with it. What is said of them is
history; the kept files' entries stand.

Part of [`workspace.md`](workspace.md). The drafts' models are in [`sources.md`](sources.md).

- Drafts (v1.1): `ScoreDraftPlaces.swift`, a view's marks (`placeMarkers`, `pickMarker`), hearing, `playDraft`,
  `loopPlace`; `ScoreDraftViews.swift`, `DraftTechniqueCard`, `DraftCardAtMark` (every card at a mark, a version marker's
  too: under it, else above it, `top`, by `ScoreController.markHeight`, clear of the strips (the page lies between them since v1.7 e-1)
  and what covers its foot, `covered`, from `footBottom`; v1.4 a-1, `closeCardAtMark` on `markAway`), `DraftAssemblyPill` (the top strip's second row since v1.7 e-1), `DraftStepToast`,
  `ShownDraftScreen` (holds `draftMap` and, v1.4, the visit's `AssistantController`, handed to each `ScoreWorkspace`;
  r-1: `DraftVisitPieces.swift` closes each number it showed, one opened after it went at once); `DraftSeamCard.swift`; `DraftMap.swift`, the map in the sheet's place;
  v1.4: `DraftPlaceCard.swift`, `DraftPlaceContent` (a place's variants, base, «Сделать основой», «Перенести…»,
  «Взять всё уверенное»), one card on the map and as the ▾ menu a tap on a place's label opens (`pickLabel`, F3; none
  while the numbers are hidden), and `DraftMenuLabel` (a menu's label on the draft's cards and map);
  v1.2: `DraftBridgeCard.swift` (a bridge place's candidates, at its label and on the map), `DraftAnchorCard.swift`
  (an anchor's «Открепить», and «Сопоставить…»'s bars in the приём card), `DraftAssistant.swift` (step 8: the map place
  card's «С ассистентом · Pro», `DraftAssistantSection`, `offered`, `named`; v1.4: its roles, a conversation, a bridge
  place's chooser; `DraftProposalCard`, dashed plum, «▶ До» `hearDraft`, «▶ После» `hearProposal`, «Принять» by
  `SourcesController.acceptProposal` while `proposedAgain`);
  `ScoreWorkspaceDrafts.swift`, `draftOwner`, `draftSheet`, `newDraft` (no selection: a hint).
  v1.4 i-3b: `DraftStructureControls.swift`, `DraftPlaceOrder` (the map's «Раньше», «Позже», past a bridge: `target`),
  `DraftRecordingRow` («Найти на записи», searched on a tap) and `DraftLengthRow` (the place's bars, read when opened,
  `PageStepper` of `Platform/`, held to step on, within `DraftLengthChoice.firstBars`/`lastBars`, v1.5) in `DraftPlaceContent`, `DraftCarryMenu` («Перенести приём…») in `DraftTechniqueCard`; each
  hands its step to its card's `act`/`take`; every draft card opens the view again through `SourcesController.reopening`,
  which holds every step (`stepping`) until it has.
- v1.14 (plan items 2 to 4, «Свой черновик за три шага»): `DraftPlaceChanges.swift`: `DraftOnRequest` (what stands in the
  row and the card only with something to show: `mapInRow`, `shelfInRow`, `variantsShown`), `DraftPlaceChange` (a key or
  tempo step as a seam's `DraftSeamsAnswer.Offer` the card makes, sent by `SourcesController.take(_:of:)`; `keySteps`,
  `keyOffered`, none on a guitar draft; `perMinute` from the view's playback tempos), `DraftTempoChoice`, the views
  `DraftPlaceChanges` («Тональность», «Темп…») and `DraftPlaceHearing` («▶ Как было», «▶ Как стало»). `DraftPlaceContent`
  starts with «Изменить» (key, tempo, length, recording, at the label «С ассистентом · Pro»: `atLabel`, the map opened by
  `DraftAssistantSection.open`), then the hearing, then the variants with a second one. `DraftAssemblyPill`: «Как было»,
  «Как стало» on the current place, «Карта» and «Полка» in «Ещё ▾» until there is something to show (`onRequest`,
  `more`), and the draft's first hint under it (`DraftPlaceHint`, `FirstHintStrip` with `order` [.place], ended by
  `DraftSeamsModel.label`). `ScoreDraftPlaces`: `hearAsTaken`, `hearNow`, `placeTempo`; `hearVariant` whole by default.
