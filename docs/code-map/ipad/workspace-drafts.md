# Code map: iPad `Workspace/`, drafts on the score

Part of [`workspace.md`](workspace.md). The drafts' models are in [`sources.md`](sources.md). The 2.0 cutover deleted
the drafts' cards, map and sheet (ADR 0041, `docs/v20-kept-layer.md`); what stays is `ScoreController`'s side of a
draft's view and the pure rules the cards used, used by nothing on the screen: the sheet of 1.37 ([polka-draft](polka-draft.md)) needs none of it.

## Files

- `ScoreDraftPlaces.swift` (v1.1, ADR 0034 section 9): a draft's view on the score, its places' results one after
  another as music-core opened it (`drafts.open`, `OpenPiece.draft`): the marks picked on the page (`pickMarker`,
  `pickSeam`, `pickAnchor`, `pickLabel`, `pickPlace`, `pickTechnique`, `stepTechnique`, `hideTechniqueNumbers`; the card
  at a mark moved or closed, `moveCardAtMark`, `closeCardAtMark`), the hearing (`hearVariant` whole by default,
  `hearAsTaken`, `hearNow`, `hearSeam`, `hearDraft`, `hearProposal`, `hearTechnique`, `recordingHeard`; the recording's stretch heard once through
  `ScoreController.stretchHeard`, a `RecordingPlayer` for each), `placeTempo`,
  `variantBars`, `playDraft`, `loopPlace`.
- `DraftVisitPieces.swift` (r-1): the numbers a draft's visit shows its view under, each closed in music-core once no
  longer shown; one opened after the visit left is closed at once.
- `DraftPlaceChanges.swift` (v1.14, «Свой черновик за три шага»): `DraftOnRequest` (what stands only with something to
  show: `mapInRow`, `shelfInRow`, `variantsShown`), `DraftPlaceChange` (a key or tempo step as a seam's
  `DraftSeamsAnswer.Offer`, sent by `SourcesController.take(_:of:)`; `keySteps`, `keyOffered`, none on a guitar draft;
  `perMinute` from the view's playback tempos), `DraftTempoChoice`.

## The contract others may rely on

Every draft step goes through `SourcesController` and music-core; only the player accepts a draft. Nothing here
changes notes itself.

## The state it owns

The visit's numbers (`DraftVisitPieces`); the rest is `SourcesController`'s and `ScoreController`'s.

## Baseline entries that protect it

The old UX baseline's `DRAFT-*` entries named the deleted cards; the stage that brings drafts back writes its own.
Tests: `DraftPlaceChangesTests`, `DraftVisitPiecesTests`, `DraftsTests`, `DraftSheetTests`, `DraftStructureTests`.
