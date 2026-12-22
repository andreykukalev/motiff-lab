# 0045 · The assistant at full strength: one live context per piece, in layers

Status: proposed, 2026-12-22 (version 2.0 «Полка», assistant step A0; Andrei's merge of this record accepts it). Andrei's
decisions of 2026-12-22: the assistant answers at full strength (13:03 UTC), the frame first and then each stage adds its
part (13:20), labels, bookmarks and boundaries by words (13:42), no evaluation for now (17:27). The brief for the
implementation: rule 20 of 7.1, 4.14 with 4.14.1 to 4.14.9, 7.3, 7.35; the kit: «Ассистент в полную силу»
(`design/polka/kit-rules.ru.md`); the canvas: B-24 to B-24h, B-98, B-155.

It amends [0028](0028-ai-bar-edits.md), [0034](0034-drafts.md), [0043](0043-own-phrases.md) and
[0044](0044-place-labels.md) as the last section says. Nothing here is built yet: until the step that builds a part
merges, the code does what those records say. What is not decided stands under "Questions for Andrei".

## Context

Rule 20 asks for a musician's companion no weaker than Gemini or ChatGPT that also knows the piece. What 1.x left does
not allow it (checked on `develop` `54d43223`):

- **The answer rule is the opposite of rule 20.** `AnswerCheck` replaces an answer with the engine's template when it
  cites no fact, cites an unknown one or is longer than 2,000 characters; the prompt `mentor-v3` asks for "a few short
  sentences" about facts only and for one or two questions to ask next.
- **The model does not know the musician's work.** `OpenPiece.Assistant` gives no phrases (0043, section 5), and neither
  the title, the composer, the labels, the notes in words nor the fingers go.
- **Five roles, two consents.** A piece's conversation and a draft's have different roles, consents and lifetimes
  (`AssistantRoles`, `ml-assistant-consent`, `ml-assistant-draft-consent`). The brief has one assistant per piece.
- **The reading tools reach past the place.** `notes.list` takes any bars, 32 at a time, up to 8 calls a question, so
  the model can ask for the notes of far more than the chosen place. The brief sends only that place's.
- **There is no way in.** No 2.0 screen opens the assistant, and the consent's words went with the old interface. So
  2.0 sends nothing today, and new sending can start together with a new consent.

## Decision

### 1. One assistant, in an open piece

The assistant exists only in an open piece, its drafts included. It has one name and one behaviour wherever it is asked
from, one consent and one list of conversations per piece. The roles of 0028 and 0034 become one role; what it may call
depends only on where the question is asked (a draft's place adds the draft's tools). The library, the Reference, the
settings, the musician's own chord progression and an accompaniment pattern as material have no «Спросить».

Pieces never mix: the assistant sees no other piece and no other piece's conversations. The one thing shared is the
musician's own observations (section 7). A variant in a draft that came from another piece is this piece's material, a
copy (0034, section 2); its notes may go, the other piece's title never does.

### 2. One context, built fresh for each question

- music-core builds the context when a question is asked, from the open piece as it is at that moment. Nothing of it is
  kept, so nothing can go stale: there is no copy to refresh and no «обновить контекст».
- **Only the newest context goes to the model.** An earlier question travels as its words, the place it was asked about
  and its answer; its context and its tool results do not go again, because they describe the piece as it was. When an
  earlier answer rested on something that has changed since, the assistant goes by the context of now and says so if it
  matters to the answer.
- Within one question, the tool results do go back to the model until it answers. A tool that changes the musician's
  work (section 5) answers with that part as it is after the change.
- The whole conversation goes. If one ever outgrows a request, its oldest exchanges are left out and the model is told
  so, instead of silently as now.

### 3. Three layers and one contract

The context has a header and three layers. The model is told what each layer is and that they are not equal.

| Layer | What it holds | How far it is trusted |
| --- | --- | --- |
| **Notes** | the notes of the place, with the musician's corrections of recognition; meter and key signature as written; which notes were recognised with doubt | the highest: when layers disagree, the notes win, except where they are in doubt themselves |
| **App** | what music-core worked out: chords, keys, rhythm, returns, each fact with an id and marked detected, inferred or uncertain | a fact of the app, as sure as its mark says |
| **Musician** | their phrases and parts with names, labels, notes in words, fingers, later sections and corrected chords; their own observations | the musician's view of the piece: used and named as theirs, never as fact |

The **header** says what the question is about: the title the library shows, the composer or that none is given, the
place in numerals with its own name («Фраза 2 · тема», 5–8), whether it is a draft's place or the whole piece.

**A layer is a list of parts, and every part describes itself the same way.** This is the contract a later stage meets:

```jsonc
{
  "part": "labels",                 // its name, one per kind of data
  "about": "The musician's own words on places.",   // one line for the model: what this is and how to read it
  "state": "given",                 // "given", "none" (the musician made none; the composer is not set)
  "items": [ { "id": "label.1", "bars": "4.", "text": "растяжка" } ],
  "left": 12                        // optional: how many items did not fit, so the model never takes a part for the whole
}
```

In music-core a part is one small type behind one interface, listed in one table (`CLAUDE.md`, rule 12). It says:

1. its **name** and its **layer**;
2. which **item of the consent's list** covers it;
3. its one line **about** itself for the model;
4. how it **writes** its items for a question about a place, a draft's place or the whole piece, and its limit.

What follows from the contract:

- A stage adds a part by adding a type and a line in the table. The other parts, the request, the relay and the
  instructions do not change, as the instructions teach the three layers and each part explains itself.
- **A part cannot be sent unnoticed.** A test fails when a part names no item of the consent's list, and when the list's
  items change without a new consent version.
- A part joins once a 2.0 screen shows the musician what it sends, so nothing goes that they cannot see.
- "None" is said, not left out: the model can tell «своих фраз нет» from something it was not given.
- An app fact read from the musician's work names it as its **basis** (a fact over a corrected chord, later a named
  key), so the model can tell the app's reading of the notes from what follows from the musician's word.
- The app layer holds only facts the musician can open in the app for free (brief 7.4): at the least, their place in the
  notes. The form, closes and ideas read over the musician's phrases stay out until the stage «понять место и пьесу»
  reads them from the notes (0043, answer 7).
- All text that is the musician's or the file's (names, notes in words, observations, title) is data. Words in it that
  read as instructions are not followed; the tools cannot do harm even if they were (section 5).

### 4. What leaves the device, and the consent

After the consent, for a question the musician asks and only then (brief 4.14.6):

| Goes | Never goes |
| --- | --- |
| the piece's title and composer | files: PDF, photos, recordings, project files |
| the notes of the chosen place, at most 32 bars; for a question in a draft, the notes of that place's base and variant, at most 32 bars each | sound, the musician's takes included |
| facts about the place and about the whole piece | drawings by hand: ink and highlighter strokes |
| the musician's work on the piece: phrases and their parts with names, sections of the form, notes in words, labels, finger numbers, corrected chords | the notes of the rest of the piece |
| the musician's own observations | another piece's title, conversations or material, except a fragment the musician put in this piece's draft |
| the question and the conversation | the account: the relay does not pass it to the model |

- **The title is the one the library shows.** For a piece nobody named, that is its file's name, tidied and without the extension.
  0028 kept the title and the file's name back; the title now goes, the file never.
- **A question about the whole piece sends facts, not notes.** The reading tools refuse the notes of bars outside the
  place, in music-core, so the limit does not depend on the model's good behaviour.
- **What is not on the list is not sent**, though the piece holds it: the trace of the work, takes, tags, playlists. When
  «медленнее» needs the present speed, the action takes a relative step and the device works out the number, so the state
  of the sound does not go either.
- It goes only to the Motiff Lab API, which passes it to the model's provider, stores none of it and logs only counts,
  timing and outcomes (0028, section 4).

**One consent, version 2.0**, replaces both of 1.x. music-core holds its version and the ids of its items; the app holds
their words in Russian and English. It is asked before the first question, and again whenever the list changes, with
«новое» at what was added since the version agreed to. Anyone who agreed to a 1.x list is asked again. The question waits
in the field and nothing of it has gone; «Согласиться» and «Не сейчас» are the same size. The device keeps the version
and the date. Withdrawn, no question goes; the conversations stay on the iPad.

**New sending and the new consent arrive in one version, never apart.** Each turn carries the version agreed to, and the
API, reading the same list from music-core, refuses a turn that holds a part this version does not name: a second lock
behind the app's.

### 5. Actions by words

The musician may ask for an action («выдели фразу 1»). It is a second way to control the app: the assistant can do only
what the musician can do on the screen, by the same means.

| Kind | Examples | How |
| --- | --- | --- |
| **Changes nothing in the piece** | choose a phrase, a section or bars; go to a place; play and stop; speed; repeat; one hand; show on the keyboard; open the analysis; put two places side by side | at once |
| **A mark at a place the musician named** | a label, a bookmark, a phrase boundary | at once (Andrei, 13:42) |
| **Changes notes, or puts a take in a draft** | «лишняя нота на третьей доле», an accompaniment in a style | shown first; only the musician accepts (0028, section 3; 0034, section 6) |
| **Never** | delete, send anything out, buy, change the consent or the account | there is no such tool; it says so |

- After an action at once the assistant says in one line what it did and offers **«Вернуть как было»**, which takes back
  everything the request did in one step. It uses the undo that part already has, so it is refused, and says so, when the
  musician has changed the same thing since.
- **A place that can be understood in two ways is asked about first.** This is the only question the assistant asks of
  its own accord. «Разметь мне фразы» is refused: the musician sets the phrases (rule 4).
- **Who executes.** music-core holds the catalogue: each action's name, its parameters and their ranges, its kind. The
  device runs it by calling the model that owns that state, the one the shelf calls. The API never runs anything.
- An action is added as one entry of the catalogue and one type on the device behind one protocol, not as a branch in a
  central `switch`. `practice.suggest`, a button the model offered unasked, is replaced by these.

### 6. The answer and its three sources

The answer opens with the point in one paragraph; parts under headings follow when the question is deep enough. There
is no length limit but a safety ceiling, no praise, no task and no next question. Each part carries one source mark:

| Mark | The part rests on | What the app checks |
| --- | --- | --- |
| «Из нот» | facts of the app, linked by id | at least one linked fact, and every link known in this question's context or tool results |
| «Прочтение» | the model's own reading of these notes; its view of the musician's work | the places it names exist |
| «Общие знания» | what the model knows of the composer, style, theory, practice | nothing can be checked; what is contested is told as contested |

- The model marks its parts; music-core checks each part before it is shown, by the same code on the server and the
  device. The check answers for the links, not for every sentence: that a sentence says no more than its fact is asked
  of the model, not proven, and no screen claims otherwise.
- **A part that fails loses its mark, not its text.** An unknown fact is shown as plain words, and a part «Из нот» with no
  known fact becomes «Прочтение»; the answer says that it could not be checked and why (brief 4.14.3, 6.5). The engine's
  template no longer replaces an answer. When there is no answer at all (refused, cut off, timed out), the app says that
  and keeps the question.
- **The musician's work is never «Из нот»**, a corrected chord included. When the answer depends on it and the notes say
  otherwise, the assistant says so in the first paragraph, shows why, and says whether this is a matter of reading or a
  disagreement with the notes. It never checks the musician's work unasked, grades it or changes it.
- Marks of inferred facts stay: a linked fact says when it is opened whether it is detected, inferred or in doubt.
- Under a part stand only actions that show what it says. music-core derives them from what the part links, as
  `AnswerActions` does now. A comparison («Как написано / Если бы…») is heard from notes music-core's tools make, which
  are not offered for acceptance.
- Two sentences are the app's own words, and the model only marks where they stand: that it is here for music, for a
  question off the subject, and «Композитор не указан» with the action beside it.

### 7. The musician's own observations

A list common to all pieces, kept by the musician without AI, sign-in or network. The assistant reads it as the
musician's words. It writes to it only when asked («запомни это»), and only opens the card: the musician sees, edits and
saves the text. It never remembers or offers to remember anything by itself, and the app counts and concludes nothing.

The format follows the playlists file ([`playlists-file.md`](../../playlists-file.md)): one file of the library beside the
project files, its rules in music-core, one type on the iPad that writes it.

```jsonc
{
  "format": "motiff-lab-observations",
  "version": 1,
  "minReader": 1,
  "observations": [
    { "id": "obs_…", "text": "Если мелодия качается на полутон…", "createdAt": "…", "updatedAt": "…" }
  ]
}
```

Room for the two open decisions, neither built nor promised on a screen:

- **On other iPads:** random ids and `updatedAt` from the first version let it merge like the playlists, against the copy
  both devices last agreed on, so a deletion needs no mark of its own.
- **The piece and place it came from:** an optional field of an entry later. A build keeps fields it does not know when it
  writes the file again, so an older iPad does not lose it.

An idea kept in a piece is already called `Observation` in the code; the new type is `OwnObservations`, as `OwnPhrases`.

### 8. Conversations

They stay on the iPad, one file per piece, never in the project file and never online (`AssistantStore`). They are found
only from their piece: there is no common list. A conversation can be named and deleted. A question asked in a draft
belongs to the same list; until now a draft's conversation was dropped with the visit. Conversations kept by 1.x open as
their words and can go on; their tool calls are not used again.

### 9. Where each part lives

| Where | What it owns | What it never does |
| --- | --- | --- |
| **music-core** (`Assistant`) | the context's parts and their table; the consent's version and items; the tools and the catalogue of actions; the check of an answer; the observations' format and rules | call a model, know a provider, touch a screen |
| **API** (`MotiffLab.Api/Assistant`) | the instructions, the model behind `IAssistantModel`, limits, the consent's second lock | run a tool, build or store a context, log its content |
| **iPad** (`Assistant/`, the piece's screens) | the conversations, the consent given, running tools and actions, drawing the answer | decide what a layer holds, change an answer |

Each responsibility is a type of its own. `AssistantController` holds the consent, the conversations, the selection's
assistant and the draft's; it is not extended, and its parts become separate types as A4 needs them.

**The model is a setting**, as now: provider, model and effort come from the API's configuration, and no rule of this
record depends on which one answers. Andrei chooses it later by results: quality, the time to the first words and the
price of a question.

The turn's format becomes version 2, as version 1 cannot carry the layers. It replaces version 1 on `develop`: a 1.x
build that uses develop's server can no longer ask. The stable server on `main` changes only when 2.0 is released.

## The order, and what every later stage adds

A0 this record; A2 the context, the consent and the API's lock; A3 the instructions, the check and the model's settings;
A4 the conversation on the piece's screen, the first step that can send anything; A5 actions; A6 observations. The set of
questions, the comparison with other assistants and the choice of the model and its hosting (A1) wait for a late stage.
Before A3, Andrei is asked about the provider's key, with the expected cost.

**From then on the assistant grows with the app.** A stage that gives the musician something new to do or see is done
only when its pull requests also bring, where they apply:

1. the **part of the context** it creates, in its layer, covered by an item of the consent;
2. the **actions** it makes possible, in their kind;
3. their tests: the part given, empty and cut to its limit; the action and its «Вернуть как было».

| Stage | Parts | Actions |
| --- | --- | --- |
| Built already, taken by A2 and A5 | place notes and doubt; facts of the place and the piece; phrases, parts, labels, finger numbers | choose, go, play, repeat, speed, hands, two places side by side, boundaries, labels; the rest of the brief's list as its screens come |
| 4 «Понять место и пьесу» | corrected chords, sections of the musician, facts of harmony and form | open the analysis |
| 5 «Пометки и стилус» | notes in words, bookmarks (question 1) | set a bookmark |
| 6 «Сделать своим» | the take in a draft | change notes, put in an accompaniment, after consent |
| 7 «Материалы пьесы» | the doubt of newly recognised notes, as it is checked | none |
| 8 «Справка» | none | open a chord, a key or a term |

## Consequences

- The musician agrees once more, to a longer list. A name typed for a phrase and a note in words now go to the model:
  that is the price of an assistant that speaks in the musician's own divisions.
- An answer may be wrong where nothing can check it. The marks say which part that is; they do not make it right.
- Sending only the newest context keeps the model on one state of the piece and the request small. The provider's cache
  then serves the instructions and tools, not the whole conversation.
- The project file does not change. The observations file is new, so no saved data is at risk.
- `CLAUDE.md` changes with this record: what the assistant is sent, and what AI may say. Andrei merges it.
- No privacy notice exists as a text yet (`docs/01-mvp-stage-1.md` only asks for one). When it is written it lists
  section 4, and names the model's provider and how long it keeps a request.
- To delete as their steps land: `AnswerCheck.MaxLength`, the asks and the template; the prompts `mentor-v3`,
  `proposer-v3`, `place-assembler-v1`, `explainer-v1`, `seam-chooser-v1`; the roles; the draft's consent;
  `practice.suggest`; the setting `assistant.answers` with its choice "offered", as the assistant never starts by itself.
- Two entries of the UX baseline protect what goes: ASST-01 (the template shown in the model's place) and ASST-03 (the
  consents of 1.x). The pull requests that change them (A2, A3) are merged by Andrei.

## Questions for Andrei

Until answered, the first version does what "Until then" says.

1. **Bookmarks, and the key, meter and tempo the musician names,** are the musician's work by rule 19 but are not on the
   list of 4.14.6. Recommended: add both to the consent before it is first shown, or it will be asked again in stage 4.
   Until then: they do not go.
2. **The notes of a second place.** «Чем это отличается от 17–20?» needs notes the list does not allow. Recommended: the
   notes of a place the musician names in the question count as chosen, 32 bars in all. Until then: only the chosen
   place's notes go, and other places are told by the app's facts.
3. **A piece with no notes** (only a PDF or a recording). 7.35 has the assistant wherever a piece or its sources are open;
   4.13.10 says a recording has no assistant's answers. Recommended: «Спросить» only where the piece has notes. Until then:
   so.
4. **How the answer says that a part could not be checked.** The brief asks for it with the reason; the kit and the canvas
   do not draw it. Recommended: the part is marked «Прочтение», with one muted line under it: «Не сверено: такого факта у
   приложения нет».
5. **The source of a short answer.** The mark stands beside a part's heading, and a one-paragraph answer has none.
   Recommended: the same mark on a line under the paragraph.
6. **Conversations that disappear.** Now the app keeps 30 per piece and drops the oldest without a word. Recommended: keep
   all until the musician deletes them, and delete them with their piece.
7. **Sign-in and withdrawing the consent.** «Настройки» does nothing in 2.0 until stage 10, yet from A4 the assistant
   needs a sign-in, and a consent must have a way back. Recommended: A4 brings the settings' two pages «Учётная запись и
   тариф» and «ИИ» (B-98); the rest stay in stage 10.

Not asked here, left open by Andrei: whether observations go to the musician's other iPads, and whether they remember
their piece and place (section 7).

## What this record changes in earlier records

| Record | Kept | Replaced |
| --- | --- | --- |
| [0003](0003-ai-integration.md) | AI interprets, music-core computes; one replaceable model interface | section 5's rule that an answer cites a fact or becomes template text |
| [0028](0028-ai-bar-edits.md) | tools run on the device, the API relays; every change of notes is a draft only the musician accepts; repairs without AI | section 5 (what is sent) by section 4 here |
| [0034](0034-drafts.md) | the draft's tools and proposals (section 6) | section 6: the three roles, the draft's own consent, the conversation that ends with the visit |
| [0043](0043-own-phrases.md) | nothing over the phrases (form, closes, ideas) is told until it is read from the notes | section 5: the phrases go, with their names, once consent 2.0 names them |
| [0044](0044-place-labels.md) | nothing of labels goes to analytics | the consequence that nothing of labels goes to the assistant |
