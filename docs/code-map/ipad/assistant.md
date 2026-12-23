# Code map: iPad `Assistant/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Assistant`. The decision behind it:
[0045](../../architecture/adr/0045-assistant-full-strength.md). Its screens went with the old interface at the 2.0
cutover (0041), so this is the kept layer; its only views are the consent's, and no 2.0 screen asks the
assistant until its panel (step A4).

## Files

- `AssistantConsent.swift` (v2.0 A2, 0045 section 4): `AssistantConsent`, the one consent on this iPad: `list` is
  music-core's (`assistant.consent`, read again by `refresh`) against the `agreement` kept in the settings
  (`ml-assistant-consent`; a word kept by 1.x counts as version "1"); `covering()`, the agreement a question goes under or
  nil; `agree`, `withdraw`. `AssistantConsentList`: what the card and the page «ИИ» show, `added` («Новое»), `asBefore`
  («Как и раньше»), `goes` (with the company once chosen); every key of its words starts with `AssistantConsentList.words`.
  `AssistantAgreement`: the version, the company and the days, as each turn names it (`json`).
- `AssistantConsentStatus.swift`: how the consent stands as the page «ИИ» says it (never, given, withdrawn, outdated),
  its words, pure. `AssistantConsentViews.swift`: the list's look, shared by that page
  (`Workspace/PolkaLibrary/PolkaAssistantPage.swift`) and the card of the first question, `AssistantConsentCard` (B-24d),
  which goes into the panel's content with `AssistantConsentButtons` as its footer; no screen shows the card until the
  panel (A4). The app's one `AssistantConsent` is `PolkaLibraryRoot`'s, in the environment of every screen: the panel's
  controller must be given that one, or a consent withdrawn in «Настройки» would not reach it.
- `AssistantController.swift`: what the assistant looks at (`scope`: `choose`; `pickShowingBars` also scrolls the score to
  the selected bars), `phase`, `standing` (`check`: `/assistant/status`), the piece's conversations, `open`, `ask`
  (consent → status → `assistant.context` for this question → turns; the question on its way shows only under its own
  conversation, `pendingShown`, E-assistant-1), `forget` (Try again), `start`, the assistant at the selection (`here`)
  and in a draft's place (`inDraft`). `AssistantAsk`: what a question is asked about; `fields` says it to music-core with
  the question's words, which may name other places. It is not extended: A4 takes its parts into types of their own.
- `AssistantTurns.swift`: one question's turns, tool calls run by `assistant.call`, all under one agreement.
  `AssistantChat.swift`: `JSONValue`, the turn's format 2 (`request`: the consent, the context, the history with the
  tool calls of this question only, and `leftOut`, the oldest questions left out beyond `maxEntries` or `maxBytes`),
  cited facts, a fallback's `reason` and its words. `AssistantRelay.swift`: `/assistant/status`, `/assistant/turn`.
- `AssistantStore.swift`: the conversations by piece, all of them, in `ConversationFiles` ([platform](platform.md)); each kept
  beside the others off the main thread, in order; a damaged file set aside, never written over (E-assistant-7).
- `AssistantStates.swift`: `AssistantScope` (the core's AskScope), `AssistantPhase` (no streaming), `AssistantStanding`,
  `AssistantRecovery`.
- `AssistantPractice.swift`: `AssistantPracticeOffer`, a `practice.suggest` result (to go with A5).
- `AnswerLinks.swift` (2026-12-09): `AnswerLink` (what a cited fact or a term opens: a chord, a key, a place, a term, from
  the item's "shows", "chord", "key", "bars" or the context's "terms"; `AnswerPiece.link`), `AnswerExtras` (the reply's
  "asks" and "actions"), `AnswerActionOffer`, `AnswerAction`, `AnswerText` (the words with links).
- `AssistantDraftPlace.swift` (ADR 0034 section 6): `AssistantDraftPlace` (a draft's place; `AssistantAsk.place` sends
  `drafts.context` and runs tools by `drafts.call`; `roles`), `AssistantInDraft` (the place's conversation),
  `AssistantPlaceProposal` (a step proposed, never applied; a too-dense turn says `mentor.placeTooLarge`, a context
  refused `placeTooLong` or `placeUnread`).
- `AssistantDrafts.swift`: the drafts a question's tools made, Accept by `corrections.acceptDraft`
  (`CheckModel.acceptAssistantDraft`).
- `Dictation.swift`: `DictationFlow`, `Dictation` (SFSpeech on the device only), used by the library's «Мои наблюдения»
  (`PolkaLibraryObservationDialog`); it expects `DictationFlow.musicWords`.
- `Words/Assistant.{en,ru}.json`: `mentor.*`, `padAssistant.*`; the consent's texts are `padAssistant.consent.*` (canvas
  B-24d, B-98, B-160), named in this folder alone, by the three files above.

## The contract others may rely on

- Nothing goes to the assistant without `AssistantConsent.covering()`; the API refuses a turn under another list or company
  (`RelayProblem.consent`). What is sent is music-core's alone: the app adds nothing to the context.
- A conversation stays until the musician deletes it or its piece (`LibraryModel.delete`); closing the assistant keeps it.

## The state it owns

`AssistantConsent`: the agreement and the list. `AssistantController`: `scope`, `phase`, `standing`, `inDraft` with the
question typed there and not sent (`unsentInDraft`, r-1), the piece's conversations, the question on its way (`pending`,
in `pendingIn`). `AssistantStore`: the conversations kept by piece.

## Baseline entries that protect it

ASST-01 (a template answer says why), ASST-03 (the consent). Tests: `AssistantConsentTests`, `AssistantTests`,
`AssistantStatesTests`, `AssistantActionsTests`, `DraftAssistantTests`, `AnswerLinksTests`. Quality ratchet: none.
