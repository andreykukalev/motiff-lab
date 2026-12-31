# Code map: iPad, the draft's sheet of «Полка»

Part of [`ipad.md`](../ipad.md). Build 1.37 (#1146; canvas B-11, B-28, B-29, B-34, B-35, DR-21…DR-23; brief 4.10): a place of the
piece taken into a draft, its sheet of rows over the notes, the list of the piece's drafts. The tries themselves are music-core's
([`core.md`](../core.md), `DraftTries`); the kept draft's view on the score is [`workspace-drafts.md`](workspace-drafts.md).

## Files (`Workspace/PolkaPiece/`, all else named)

- `PolkaDrafts.swift`: `PolkaPieceTools.drafts`, the one owner of the list (`listed`), of the draft `open` and of the one whose
  name is asked (`naming`); `take`, `show`, `close(at:)`, `rename`, `remove` with its way back. It asks nothing while no one opens the list or a sheet. A draft deleted
  leaves the file only when «Вернуть» is over (`PieceWorkKeeping.keepLast`). The file's changes go through its `SourcesController`.
- `PolkaDraftTakePanel.swift` (B-28, the panel `.takeDraft`): what of the place is taken (`drafts.sheet`) and the name.
- `PolkaDraftsPanel.swift` (B-34, the panel `.drafts`): the list, `PolkaDraftListRow`; `PolkaDraftMoreItems`, rename and delete for the list and the sheet;
  `PolkaDraftsRow`, «Черновики» of «Ещё», over `polkaOpensDrafts` of the environment.
- `PolkaDraft.swift`: an open draft: the `rows`, the one `chosen`, where the place is `from`, its places; `read` asks music-core again after a change of the draft
  (`choosing:` a row), `choose`, `play`, `neighbour`.
- `PolkaDraftRows.swift`: `PolkaDraftRow`, a row in words, from `drafts.lanes`; `tick(_:in:)`, the same moment in another row.
- `PolkaDraftNotes.swift`: the rows' notes engraved for the sheet's width and the words' size, and shown.
- `PolkaDraftSheet.swift`: the page (`Web/draft.html`) as the app holds it: told again when it loads; `pressed`, `stands`.
- `PolkaDraftSound.swift`: a `Player` of its own for the row chosen, opened by `drafts.open` with `variant`; the shelf observes it.
- `PolkaDraftScreen.swift`: the window over the piece in `PolkaPieceFrame`, its bar and notices; `PolkaDraftOver`, the modifier of `PolkaPieceScreen` that shows it and the dialog of the name.
- `PolkaDraftTries.swift` (#1147; canvas B-30, B-32, B-33, B-46): what is done with the open draft's tries, one change after another
  (`drafts.try`, `drafts.removeTry`), what the panel offers for the row chosen (`offers`, from `drafts.tryOffers`, `Platform/DraftTryOffersAnswer.swift`) and the way back of a try deleted.
- `PolkaTryChangePanel.swift`: «Изменить пробу» and its «Ритм пробы», the panels `.change` and `.rhythm` of the sheet; `PolkaTryCard`, rows in one card.
- `PolkaTryMenus.swift`: «Новая проба» of the bar and its list, a try's «•••» at the button the page draws (`DraftEvent.more`), the dialog of its name.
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
- What is only offered is never kept: any `PolkaDraft.read` without it takes it off the sheet; a row's `kept` says whether it is the draft's own.
- Nothing here changes the piece or its notes. «Поставить в пьесу» is another part's (#1148).
- One sound at a time: the notes' stops as the sheet comes (`coverNotes(.draft)`), a row, the recording and an answer's bars stop each other (`PolkaDraftBeside`); the tempo's share goes to the sheet and back.
- The accessibility ids: `ml-more-drafts`, `ml-draft-take`, `ml-draft`, `ml-draft-bar`, `ml-draft-play`, `ml-draft-rows`, `ml-draft-change`, `ml-draft-new`, `ml-draft-copies`, `ml-try-…` (a change or an item of the menu), `ml-draft-style-…`, `ml-draft-styles`, `ml-style-…`, `ml-offer-hear`, `ml-offer-put`, `ml-try-chord`, `ml-draft-assistant`, `ml-assistant-try-…`, `ml-draft-take-…`.

Tests: `PolkaDraftTests`, `PolkaDraftOffersTests`, `DraftPageContractTests`; `tests/shared/draft-rows.test.mjs`; `DraftNotationFacadeTests`.
