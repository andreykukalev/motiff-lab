# Code map: iPad `Assistant/`

Index: [`../ipad.md`](../ipad.md). Folder: `src/ipad/App/MotiffLab/Assistant`.

## Files

`AnswerLinks`, `AnswerLinkViews`, `AskField`, `AssistantChat`, `AssistantContextual`, `AssistantController`,
`AssistantDraftCard`, `AssistantDraftPlace`, `AssistantDrafts`, `AssistantPanel`, `AssistantPractice`, `AssistantPracticeChip`, `AssistantRelay`,
`AssistantSide`, `AssistantStates`, `AssistantStore`, `AssistantTurns`, `ChatFollow`, `Dictation`, `DictationButton` (`.swift`).

- v2.0 stage 0 (`docs/v20-kept-layer.md`): `AnswerLinks`, `AssistantDrafts` and `Dictation` keep no words or views;
  their views are `AnswerLinkViews` (`AnswerText.attributed`, `AnswerLinkCard`, `AnswerActionsRow`),
  `AssistantDraftCard` (`AssistantDraftOffer.words`) and `DictationButton`. The panel state stays on
  `AssistantController` until stage 1.

- `AskField.swift`: the chat's interaction model `AskFlow` (open → focus → keyboard → type → hide → go on), `AskField`
  (UITextView: wraps, grows from one line to `AskField.lines` then scrolls, top-leading text and placeholder; Scribble
  declined so the Pencil opens the keyboard; focused only by a press; return is Send), `AskInputRow` (the kit's field
  `DSFieldLook` with the microphone inside, Send under it at the trailing edge), `KeyboardRoom`. The keyboard rule itself: `Platform/TypingFocus.swift`.
- `Dictation.swift` (always on since v0.6.5): `DictationFlow`, `Dictation` (SFSpeech on the device only); its button `DictationButton.swift`.
- `AssistantStates.swift`: `AssistantScope` (core AskScope), `AssistantPhase` (no streaming), `AssistantRecovery`.
- `AssistantController.swift`: panel state, `scope` (`choose`; the chips' `pickShowingBars` also scrolls the score to
  the selected bars by `ScoreController.reveal`), `phase`, `standing` (`check`: `/assistant/status`), the piece's
  conversations, `open` (an Ask: the panel opens on no conversation, its field keeping an unsent question, v1.5; a conversation is made only by its first question, v0.9),
  `show` and `close` (the pill's «Ассистент»: the panel on the conversation it had, or closed),
  `ask` (status → `assistant.context` → turns; the question on its way shows only under its own conversation, `pendingShown`, and its answer opens nothing, E-assistant-1), `forget` (Try again), `start` (a conversation begun by «Продолжить в чате»).
- `AssistantTurns.swift`: one question's turns, tool calls run by `assistant.call`. `AssistantChat.swift`: `JSONValue`,
  the turn format v1, cited facts, a fallback's `reason` and its words (`AssistantExchange.reasonKey`, v1.2). `AssistantRelay.swift`: `/assistant/status`, `/assistant/turn`.
- `AssistantStore.swift`: conversations by piece in Application Support (never the project file).
- `AssistantPanel.swift`, `AssistantSide.swift`: the side panel, the consent, the list, `AssistantPendingView`,
  `AssistantProblemLine`. `AssistantContextual.swift`: the small chat at the selection (`SelectionCard` shows it, from «Спросить» in the shelf's «Ещё…»;
  «Продолжить в чате», `continueHere`, starts a conversation in the panel with its question and answer),
  `KeyboardLift`.
- `ChatFollow.swift`: `ChatFollow`, the one follow rule of both chats (a height change is growth, an end moved at the
  same height the player; scrolled up, nothing pulls back; a new answer from its start, the question on its way at the
  end), and `FollowingScroll`. The chat at the selection's card drags by its head only (`menuDragHandle`, Selection's
  `MenuDrag`), so its answer scrolls by finger and Pencil.
- `AssistantPractice.swift` (v1.2): `AssistantPracticeOffer`, a `practice.suggest` result; `AssistantPracticeChip.swift`,
  the answer's action chip (v2.0 stage 0: its own file), whose tap the screen routes to Workspace's `ScoreController.practiseSuggestion` (`ScorePractice.swift`).
- `AnswerLinks.swift` (the Assistant links, 2026-12-09): `AnswerLink` (what a cited fact or a term opens: a chord, a key,
  a place, a term, from the digest item's "shows", "chord", "key", "bars" or the context's "terms"; `AnswerPiece.link`),
  `AnswerExtras` (the reply's "asks" and "actions"), `AnswerActionOffer`, `AnswerAction` (every tap in an answer, routed
  by Workspace's `ScoreScreenContent.answerAction` in `ScoreScreenAnswers.swift`, a question to ask next by its own chat),
  `AnswerText` (the words with links; drawn in `AnswerLinkViews.swift`: accent and dotted underline only for a link), `AnswerLinkCard` (the card under the
  answer, a chord's `ChordGlance`), `AnswerActionsRow` (practice, the engine's actions, the questions to ask next).
  `AssistantExchangeView(acts:act:)` opens a card and rings its place (`ScoreController.ring`), the selection kept; in a
  draft (`acts` false) only the questions are taken. Dictation expects `DictationFlow.musicWords`.
- `AssistantDraftPlace.swift` (v1.2 step 8, ADR 0034 section 6): `AssistantDraftPlace` (a draft's place and its `basis`;
  `AssistantAsk.place` sends `drafts.context` and runs tools by `drafts.call`; `roles`: `placeAssembler`, `explainer`, a
  bridge place's `seamChooser`, v1.4), `AssistantInDraft` (v1.4: the place's conversation, an `AssistantChat` in one role,
  `AssistantController.inDraft`, `openInDraft`, `startInDraft`, `askInDraft`, `closeInDraft(unlessOffered:)`),
  `AssistantPlaceProposal` (a step proposed, never applied; `proposedAgain` before «Принять»; a too-dense turn says
  `mentor.placeTooLarge`, a context refused `placeTooLong` or `placeUnread`; `accept` with the screen's step, `refuse`).
  A turn leaves out the oldest exchanges beyond `maxBytes` too (`AssistantChat.request`, v1.4). Its own consent: `draftConsentKey`, `AssistantConsent.Wording.draft`. The view: Workspace's
  `DraftAssistant.swift`.
- `AssistantDrafts.swift` (the proposer, the only role since v0.6.5): the drafts a question's tools made, Accept by
  `corrections.acceptDraft` (`CheckModel.acceptAssistantDraft`).

## The contract others may rely on

Every Ask opens the real assistant, no switch (v0.6.3): selection menu → `AssistantHereCard`, others → the panel
(`open`), empty, ready for a question (v0.9); closing the panel keeps its conversation. «Продолжить в чате» is the small
chat's one way into the panel («Добавить в контекст» removed in v0.9).

## The state it owns

`AssistantController`: panel state, `scope`, `phase`, `standing`, the consent (`consented` names the list agreed to:
v1.2's; an earlier one is asked again once, `consentAskedAgain`; a draft's own, `draftConsentGiven`), `inDraft`, the question typed and not sent (`unsentInPanel`, `unsentInDraft`, r-1: a rotation
lays the fields out anew; the panel's also outlives closing it, v1.5, and goes once sent or with the piece), the piece's conversations, the question on its way (`pending`, in `pendingIn`); `AssistantStore`: the
conversations kept by piece.

## Baseline entries that protect it

UX baseline: not recorded yet. Quality ratchet: none.
