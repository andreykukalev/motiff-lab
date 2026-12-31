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
- `PolkaTryNotes.swift` (#1147; canvas B-31): a try's notes changed by hand: the one owner of the note `chosen`, of the `step` and of the lanes' `RollController`; a change goes
  through `PolkaDraftTries.note` in the same queue as every other, and the lanes and the sheet show its answer. `PolkaTryNotesBar.swift`: the bar in the place of the
  sheet's; `PolkaTryNotesLanes.swift`: the lanes under the try's own line, the legend with the scale, `PolkaTryNoteButton` (the steppers that do what a finger does) and
  `PolkaTryNoteElement`, the notes for VoiceOver. `PolkaDraftScreen` holds it as `byHand` while it is open.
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
- Nothing here changes the piece or its notes. «Поставить в пьесу» is another part's (#1148).
- One player sounds: the notes' stops as the sheet comes (`coverNotes(.draft)`); the tempo's share goes to the sheet and back.
- The accessibility ids: `ml-more-drafts`, `ml-draft-take`, `ml-draft`, `ml-draft-bar`, `ml-draft-play`, `ml-draft-rows`, `ml-draft-change`, `ml-draft-new`, `ml-draft-copies`, `ml-try-…` (a change or an item of the menu), `ml-try-notes…` (the notes by hand).

Tests: `PolkaDraftTests`, `PolkaTryNotesTests`, `DraftPageContractTests`; `tests/shared/draft-rows.test.mjs`; `DraftNotationFacadeTests`.
