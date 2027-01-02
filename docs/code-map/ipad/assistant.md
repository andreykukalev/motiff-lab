# Code map: iPad `Assistant/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Assistant`. The decision behind it:
[0045](../../architecture/adr/0045-assistant-full-strength.md). The assistant without its panel: what is asked, what
stands in the way, the conversations, the consent and its card. The panel that draws it is
`Workspace/PolkaPiece/PolkaAssistant*` ([polka-piece](polka-piece.md)).

## Files

- `AssistantConsent.swift` (v2.0 A2, 0045 section 4): `AssistantConsent`, the one consent on this iPad: `list` is
  music-core's (`assistant.consent`, read again by `refresh`) against the `agreement` kept in the settings
  (`ml-assistant-consent`; a word kept by 1.x counts as version "1"); `covering`, the agreement a question goes under or
  nil, by the model it is asked of; `stands`, asked before each of its turns; `agree`, `withdraw`. `AssistantConsentList`: what the card and the page «ИИ» show, `added` («Новое»), `asBefore`
  («Как и раньше»), `goes` (with the company once chosen); every key of its words starts with `AssistantConsentList.words`.
  `AssistantAgreement`: the version, the company and the days, as each turn names it (`json`).
- `AssistantModelChoice.swift` (0045 section 4, 2026-12-26): `AssistantModelSource` (the app's model, or Claude on the musician's
  own key, with the company its consent names) and `AssistantModelChoice`, `AssistantConsent.model`: what was chosen
  (`ml-assistant-model`), the key in a `KeySafe` ([platform](platform.md)), of which only the end is shown, and `route`, what a
  question goes with (`AssistantRelay.answered(by:)`). `AssistantConsent` keeps an agreement for each company. The card on
  the page «ИИ» is `Workspace/PolkaLibrary/PolkaAssistantModelCard`.
- `AssistantConsentStatus.swift`: how the consent stands as the page «ИИ» says it (never, given, withdrawn, outdated),
  its words, pure. `AssistantConsentViews.swift`: the list's look, shared by that page
  (`Workspace/PolkaLibrary/PolkaAssistantPage.swift`) and the card of the first question, `AssistantConsentCard` (B-24d),
  which goes into the panel's content with `AssistantConsentButtons` over the field (`Platform/Polka/PolkaDecisionButtons`,
  the two buttons that answer a card's question, B-24h's too). The app's one `AssistantConsent` is
  `PolkaLibraryRoot`'s, given to the piece's assistant by `PolkaAssistantLinks`.
- `AssistantController.swift`: the assistant of one open piece: makes `conversations`, `desk`, `ready`, `tabs` and `observationCards` over the consent, no
  state of its own. A new concern is a type it makes, never a member of it (0045 section 9).
- `AssistantDesk.swift`: `AssistantDesk`, the panel's question on its way: `places` (what the next question is about, changed only by `place`), `asked` (`askedHere`
  under its own conversation only, E-assistant-1; it grows with the answer's parts), `phase`, `standing` (why there is
  no answer now), `hasPro`; `opened`, `accountChanged` and `check` (`/assistant/status`; a gate is said only once a question is sent,
  E-assistant-12), `send`, `agree`, `notNow`, `leave` (the piece closes, E-assistant-13; its panel closed,
  the answer is written on, E-assistant-15), `stop` («Остановить», E-assistant-26), `askAgain` (VoiceOver's action of a question with no answer; the canvas has no button).
  `AssistantQuestion`: the field's words, up to 1000; sent, they stand in the conversation, and with no answer they are back in the
  field, or in the conversation where other words were written meanwhile (E-assistant-27).
- `AssistantPlaces.swift` (1.33, #1450; canvas NT-14, NT-15): `AssistantPlaces`, pure: the places attached to the question or the
  whole piece, and what a place chosen in the notes, «+», a cross and «Отметить в нотах» do to them (E-assistant-32 to 34).
- `AssistantReady.swift` (1.33, #1181): `AssistantReadyQuestions`, the one owner of the ready questions about the attached places or the
  piece (`read`, off the main thread; `listed`, `question`, `scope`), each with its answer from music-core's `assistant.ready`, and of the one
  open in «Готовые ответы» (`answer`, `answered`, `close`), in no conversation until `AssistantConversations.discuss`.
- `AssistantTabs.swift` (1.40): `AssistantTabs`, which part of the panel is open, kept for the piece on this iPad (E-assistant-40).
- `AssistantConversations.swift`: the piece's conversations and the one open: `load`, `startNew`, `open`, `discuss` («Обсудить»), `join`,
  `kept` and `finished` (what the app did for a question the piece closed on), `takeBack` (a question kept with no answer), `rename`, `delete` and `putBack`, `decide` on a draft, `unread` (the file
  is there and not read). Each change is made to the list and to the file alike. `AssistantEarlierBars.swift`: a conversation
  kept before 1.28 (`AssistantChat.printedBars` is nil) takes the paper's bar numbers once, as `load` reads it (`renumber`, over
  `Platform/EarlierBars`, `bars.earlier`).
- `AssistantObservationOffer.swift`, `AssistantObservationCards.swift` (v2.0 A6, canvas B-24h): what the musician asked to
  remember, kept with its exchange (`offered`, `declined`, `written` with the observation's id), and what they do with its
  card: `write`, `decline`, `takeBack`, `keep` of words corrected and not written. Only these write an observation for the
  assistant, through `Platform/ObservationsRecord`; the card is `Workspace/PolkaPiece/PolkaAssistantObservationCard`.
- `AssistantAsker.swift`: `AssistantAsker`, one question taken to its answer in the order of brief 4.14.6 (status,
  consent, `assistant.context` with the musician's observations read from their file, turns), for the desk and a draft's place alike, telling `grown` what the app did and the
  parts as they are ready; cancelled, it stops the relay's request; `AssistantAsk`, what a question is asked about, said to music-core by
  `fields` with the question's words, which may name other places.
- `AssistantNoteDrafts.swift`: Accept, Undo and Cancel of a draft of the notes; waits for stage 6's screens.
- `AssistantAnswerSeen.swift`: the bars of an answer in a draft, which the model counts from the place's first, as the piece numbers them (`question.seenFirst`).
- `AssistantTurns.swift`: one question's turns, tool calls run by `assistant.call`, all under one agreement; an answer
  that breaks off keeps what was shown (`Outcome.brokenOff`, E-assistant-9).
- `AssistantActing.swift` (0045 section 5): `AssistantActing`, what the screen of the piece gives a question so that it can
  act (`act`, then `told`, the app's line of what was done, kept as `AssistantExchange.done`); `AssistantActCall`, a tool's
  answer that asks something of the app and what the model reads of it: done or not, never the app's state. No action runs
  once the piece or the panel has closed; a question the app did something for leaves the field whatever came after it
  (E-assistant-19). The piece's side is `PolkaAssistantActs` ([polka-piece](polka-piece.md)).
- `AssistantChat.swift`: `JSONValue`, the turn's format 2 (`request`: the consent, the context, the history with the
  tool calls of this question only, and `leftOut`, the oldest questions left out beyond `maxEntries` or `maxBytes`),
  `AssistantExchange` (a question with what it was about, `scope` and `named`, and its answer, why there is none, or both for one that broke off), `AssistantReply`
  (`answering`: `AssistantWritten`, all that is ready). `AssistantAnswer.swift`: the answer as it is drawn ([assistant-answer](../../assistant-answer.md)).
  `AssistantRelay.swift`: `/assistant/status`, `/assistant/turn`, read as events while the model writes, or whole from
  an API that does not send them.
- `AssistantStore.swift`: the conversations by piece, all of them, in `ConversationFiles` ([platform](platform.md)); `change`
  edits what is kept by then, off the main thread, in order; a damaged file set aside, never written over (E-assistant-7).
- `AssistantStates.swift`: `AssistantPhase`, `AssistantStanding` (the note of
  what the API says), `AssistantBrokenOff` (the line under the parts of an answer that broke
  off), `AssistantRecovery` (what to do about a note; `isGate`, `isOfQuestion`).
- `AnswerLinks.swift` (2026-12-09): `AnswerLink`, what a cited fact or a term opens (a chord, a key, a place, a term), by
  `AssistantAnswer.link(of:)`; the panel shows a term's line and a fact's bars, the chord's and the key's cards wait.
- `AssistantDraftPlace.swift` (ADR 0034 section 6): `AssistantDraftPlace` (a draft's place; `AssistantAsk.place` sends
  `drafts.context` and runs tools by `drafts.call`),
  `AssistantPlaceProposal` (a step proposed, never applied; its `offer` is what the draft's sheet shows and puts, [polka-draft](polka-draft.md); a too-dense turn says `mentor.placeTooLarge`, a context
  refused `placeTooLong` or `placeUnread`).
- `AssistantDrafts.swift`: `AssistantDraftOffer`, a draft a question's tools made, taken by `corrections.acceptDraft`
  (`CheckModel.acceptAssistantDraft`); `AssistantComparedDraft`, one the answer only compares with the notes, heard by
  `playback` "of": "draft".
- `Dictation.swift`: `DictationFlow`, `Dictation` (SFSpeech on the device only), behind the shared `PolkaDictateButton`
  ([polka-shared](polka-shared.md)); it expects `DictationFlow.musicWords`.
- `Words/Assistant.{en,ru}.json`: `mentor.*`, `padAssistant.*`; the consent's texts are `padAssistant.consent.*` (canvas
  B-24d, B-98, B-160), named in this folder alone, by the three files above.

## The contract others may rely on

- Nothing goes to the assistant without `AssistantConsent.covering`; the API refuses a turn under another list or company
  (`RelayProblem.consent`). What is sent is music-core's alone: the app adds nothing to the context.
- A conversation stays until the musician deletes it or its piece (`LibraryModel.delete`); closing the assistant keeps it.

## The state it owns

`AssistantConsent`: the agreement and the list. `AssistantModelChoice`: the model chosen and the end of its key. `AssistantDesk`: the places it is about, the question on its way, what stands in the way,
whether the account has Pro; `AssistantQuestion`: the words in the field. `AssistantConversations`: the piece's
conversations, the one open and the one deleted last. `AssistantObservationCards`: which cards are being written and why
the last touch of one did nothing. `AssistantReadyQuestions`: the ready questions offered now. `AssistantStore`: the conversations kept by piece.

## Baseline entries that protect it

ASST-01 (no answer says why), ASST-03 (the consent). Tests: `AssistantDeskTests`, `AssistantPlacesTests`, `AssistantStopTests`, `AssistantConversationsTests`,
`AssistantStatesTests`, `AssistantTests`, `AssistantAnswerTests`, `AssistantConsentTests`, `AssistantModelChoiceTests`, `AssistantActionsTests`,
`DraftAssistantTests`, `AnswerLinksTests`, `AssistantActingTests`, `AssistantObservationTests`, over `AssistantFixture`. Quality ratchet: none.
