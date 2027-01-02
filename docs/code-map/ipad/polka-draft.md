# Code map: iPad, the draft's sheet of «Полка»

Part of [`ipad.md`](../ipad.md). Build 1.37 (#1146, #1145; canvas B-11, DR-04, DR-06, B-28, B-29, B-34, B-35, DR-21…DR-23; brief 4.10): a place of the
piece taken into a draft, its sheet of rows over the notes, the list of the piece's drafts. The tries themselves are music-core's
([`core.md`](../core.md), `DraftTries`); the kept draft's view on the score is [`workspace-drafts.md`](workspace-drafts.md).

## Files (`Workspace/PolkaPiece/`, all else named)

- `PolkaDrafts.swift`: `PolkaPieceTools.drafts`, the one owner of the list (`listed`), of the draft `open` and of the one whose
  name is asked (`naming`); `take`, `show`, `close(at:)`, `rename`, `remove` with its way back. It asks nothing while no one opens the list or a sheet. A draft deleted
  leaves the file only when «Вернуть» is over (`PieceWorkKeeping.keepLast`). The file's changes go through its `SourcesController`.
- `PolkaDraftTakeContents.swift` (B-28, what the card «Взять в черновик» of «Инструменты» unfolds): what of the place is taken (`drafts.sheet`) and the name.
- `PolkaDraftsPanel.swift` (B-34, the panel `.drafts`): the list, `PolkaDraftListRow`; `PolkaDraftMoreItems`, rename and delete for the list and the sheet;
  `PolkaDraftsRow`, «Черновики» of «Ещё», over `polkaOpensDrafts` of the environment.
- `PolkaDraft.swift`: an open draft: the `rows`, the `choice` of them, where the place is `from`, its places; `read` asks music-core again after a change of the draft
  (`choosing:` a row), `choose`, `play`, `toggleComparison`, `compare`, `neighbour`.
- `PolkaDraftChoice.swift` (#1145; pure): the row chosen, or the try compared with what is written and how the two take turns; `asks(of:)`, what is to be heard.
- `PolkaDraftHeard.swift` (pure): what the player has, one row or the turns of two; whose turn it is at a tick, and the same moment in what sounds next.
- `PolkaDraftCompare.swift`: «Сравнить» on the shelf, the window of its «^», the pair in the shelf's middle (`PolkaDraftPair`).
- `PolkaDraftRows.swift`: `PolkaDraftRow`, a row in words, from `drafts.lanes`; `tick(_:in:)`, the same moment in another row.
- `PolkaDraftNotes.swift`: the rows' notes engraved for the sheet's width and the words' size, and shown.
- `PolkaDraftSheet.swift`: the page (`Web/draft.html`) as the app holds it, in a `PolkaSheetPage` ([polka-piece](polka-piece.md)): told again when it loads; `pressed`, `stands`; `bars`, where the
  first row's bars are seen, by which `PolkaDraftStand` (`PolkaPlaceSeen.swift`) leads the chosen place from the notes to the sheet and back ([polka-piece](polka-piece.md), `PolkaViewCrossing`).
- `PolkaDraftSound.swift`: a `Player` of its own for what is asked for, opened by `drafts.open` with `variant`, two in turn with `inTurn` as one piece; `heard`, what it has now; the shelf observes it.
- `PolkaDraftScreen.swift`: the window over the piece in `PolkaPieceFrame`, its bar and notices; `PolkaDraftOver`, the modifier of `PolkaPieceScreen` that shows it and the dialog of the name.
- `PolkaDraftTries.swift` (#1147; canvas B-30, B-32, B-33, B-46): what is done with the open draft's tries, one change after another
  (`drafts.try`, `drafts.removeTry`), what the panel offers for the row chosen (`offers`, from `drafts.tryOffers`, `Platform/DraftTryOffersAnswer.swift`) and the way back of a try deleted.
- `PolkaStandingTries.swift` (#1148; canvas B-34, B-38…B-40): `PolkaDrafts.standing`, the one owner of which tries stand in the piece in the place of what is written
  (`drafts.standing`, `Platform/StandingTriesAnswer.swift`), read again after every change of a draft; another one there and the notes and their sound are those of now
  (`follow`). `over(_:)` says whether one stands in a place: the map, the shelf's middle, the list, the chords, the fingers and the hints on
  hidden notes ask it (`tried`). `takeOut`, the way back; `leave` and `putBack` for a draft deleted. Putting one in is `PolkaDraftTries.putIn`.
- `PolkaStandingTryViews.swift`: the plates' elements for VoiceOver, the strip under a draft of the list, «На месте стоит ваша проба» of «Аккорды» and «Аппликатура».
- `PolkaTryChangePanel.swift`: «Изменить пробу» and its «Ритм пробы», the panels `.change` and `.rhythm` of the sheet; `PolkaTryCard`, rows in one card.
- `PolkaTryMenus.swift`: «Новая проба» of the bar (`PolkaOpeningStyle`, on `on` while open) and its list, a try's «•••» at the button the page draws (`DraftEvent.more`), the dialog of its name.
- `PolkaTryNotes.swift` (#1147; canvas B-31): a try's notes changed by hand: the one owner of the note `chosen`, of the `step` and of the lanes' `RollController`; a change goes
  through `PolkaDraftTries.note` in the same queue as every other, and the lanes and the sheet show its answer. `PolkaTryNotesBar.swift`: the bar in the place of the
  sheet's; `PolkaTryNotesLanes.swift`: the lanes under the try's own line, the legend with the scale, `PolkaTryNoteButton` (the steppers that do what a finger does) and
  `PolkaTryNoteElement`, the notes for VoiceOver. `PolkaDraftScreen` holds it as `byHand` while it is open.
- `PolkaDraftOffers.swift` (#1152, #1149; canvas B-50…B-53, DR-14): what the sheet shows and the draft does not have yet (`DraftOffer`, the "offer" of `drafts.lanes`), the
  patterns of `drafts.accompaniments` (`Platform/DraftOffer.swift`) and the bar whose chord is asked. Putting one is `PolkaDraftTries.put`.
- `PolkaAccompaniments.swift`: the patterns in «Новая проба» and the panel «Сопровождение» (`.accompaniment`); `PolkaTryChord.swift`: the window of a bar's chord at the sign the page draws.
- `PolkaDraftBeside.swift` (canvas DR-12, B-36): the piece's recording beside, its wave and a `RecordingPlayer` of its own; what of it shows is the draft's (`drafts.beside`).
  `PolkaDraftTakeRecording.swift`: the same choice in «Взять в черновик».
- `PolkaAssistantTryCard.swift`: the assistant's offer under its answer. The panel `.assistant` is `PolkaAssistantPanel` itself: while a draft is open `PolkaPieceAssistant` is about its place.
- `PolkaDraftShelf.swift`: the shelf, by `PolkaShelfRows`, and the list of rows its middle opens.
- `Platform/DraftPage.swift` (`DraftCommand`, `DraftEvent`, `DraftSheetShown`), `Platform/DraftLanesAnswer.swift` (`drafts.lanes`, `drafts.notation`),
  `Platform/DraftEngraver.swift` (Verovio's options for the rows).
- The page: `Scripts/score/draft-*.ts` ([`score.md`](../score.md)), `Web/draft.css`, `draft.js`.

## Rules

- A change of a try goes only through `PolkaDraftTries`: a new kind is a field of `drafts.try` with its words, `polkaDraft.pattern.…` or `polkaDraft.rhythm.…` for a pattern or a rhythm.
- The page's functions and messages are `tests/contracts/draft-page.json` (`draft-page-contract.test.mjs`, `DraftPageContractTests`); no other file builds a
  call of it.
- While `byHand` is open the page shows the one row (`DraftCommand.show` with `editing`); leaving gives the sheet back as it was. Nothing keeps a
  second copy of the notes: `drafts.tryNotes` is asked again after each change.
- What is only offered is never kept: any `PolkaDraft.read` without it takes it off the sheet; a row's `kept` says whether it is the draft's own.
- What is compared is always what is written with one try; the sheet's line and the rows' pause follow `heard`, what sounds, not what is chosen.
- The piece's written notes never change: a try stands over them in the file (`workspace.tries`), one over the same bars, and only by the musician's hand. What compares
  with what is written or finds something in it asks music-core with `written` (`PlayerSound.written`, `PolkaNotesExcerpt`).
- Without a try that stands nothing outside the draft speaks of drafts.
- One sound at a time: the notes' stops as the sheet comes (`coverNotes(.draft)`), a row, the recording and an answer's bars stop each other (`PolkaDraftBeside`); the tempo's share goes to the sheet and back.
- The accessibility ids: `ml-more-drafts`, `ml-draft-take`, `ml-draft`, `ml-draft-bar`, `ml-draft-play`, `ml-draft-rows`, `ml-draft-change`, `ml-draft-new`, `ml-draft-copies`, `ml-draft-compare`, `ml-draft-compare-settings`, `ml-draft-compare-choice`, `ml-draft-turns-…`, `ml-draft-pair`, `ml-try-…` (a change or an item of the menu), `ml-try-notes…` (the notes by hand), `ml-draft-style-…`, `ml-draft-styles`, `ml-style-…`, `ml-offer-hear`, `ml-offer-put`, `ml-try-chord`, `ml-draft-assistant`, `ml-assistant-try-…`, `ml-draft-take-…`.

Tests: the journey `PolkaDraftUITests`; `PolkaDraftTests`, `PolkaDraftCompareTests`, `PolkaDraftOffersTests`, `PolkaTryNotesTests`, `DraftInTurnFacadeTests`, `DraftPageContractTests`; `tests/shared/draft-rows.test.mjs`; `DraftNotationFacadeTests`; of a try in the piece `PolkaStandingTriesTests`, `StandingTriesFacadeTests`, `tests/shared/page-tries.test.mjs`, `tests/pages/tries.mjs`.
