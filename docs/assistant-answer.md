# The assistant's answer: what the model writes and what the app reads

Status: living. The contract of decision record [0045](architecture/adr/0045-assistant-full-strength.md), section 6,
between the model, music-core, the API and the iPad. One full example for each board of the answer (B-24, B-24b, B-24c,
B-24e, B-24f, B-24g, B-24h, B-24i, B-24j) is in [`tests/contracts/assistant-answers.json`](../tests/contracts/assistant-answers.json):
music-core's test builds every reply there from the model's text, the iPad's test reads every one.

The model writes a light markup; music-core reads it, checks it and answers the shape below. The app draws the shape and
never reads the markup.

## The reply

`POST /api/assistant/turn` ends in one of four kinds. `toolCalls` and `error` stay as they are (the facade's
`assistant.answerCalls`; a refusal with its code).

```jsonc
{
  "kind": "answer",
  "text": "…",              // the checked answer as markup: the app keeps it as history and sends it back, never shows it
  "answer": {
    "said": "offSubject",   // only for a question off the subject: the app says its own sentence, everything else is empty;
                            // or "done": the app did what was asked, or put it on a card, and says so itself, above anything else the answer holds
    "lead": [ inline, … ],  // the point, one paragraph
    "more": [ block, … ],   // further paragraphs of an answer without parts, or before its first part; mostly empty
    "sources": [ "notes", "knowledge" ], // on a line under the opening; filled for an answer without parts, in this order
    "missing": [ "composer" ],           // the app's line «Композитор не указан» with its action, after the opening
    "parts": [ part, … ],
    "facts": [ … ],         // the context's own items (id, kind, certainty, text, shows?, chord?, key?, bars?, places?) the answer links
    "terms": [ … ]          // the glossary terms it links (id, name, line, opens)
  }
}
```

```jsonc
{
  "kind": "unanswered",     // there is no whole answer: the app says so in its own words and keeps the question
  "reason": "cutOff",
  "text": "…", "answer": { … } // the parts that were ready, when any were; never with "declined"
}
```

| Reason | What happened |
| --- | --- |
| `declined` | the model, or its provider's filter, refused |
| `cutOff` | the answer broke off at the most the model may write |
| `empty` | the model wrote nothing |
| `toolLimit` | the model only asked for tools, past the 8 a question may take |
| `timeout` | the model did not answer in the turn's time |
| `modelError` | the model's provider failed |
| `keyRefused` | Anthropic does not take the musician's own key |
| `modelNotAllowed` | that key is not allowed the model that answers |
| `noCredit` | that key's account has no money left, or reached the limit set for it |
| `rateLimit` | more went on that key in a short time than its account may send |

The last reply of the simple model, which answers once the month's 30 strong answers are used (0053), also holds
`"strongAgain": "2027-01-31T10:00:00Z"`: when the strong model answers again. Without it the strong one replied.

Nothing of an answer is shown before it is checked.

Every list is always there, empty or not; `said` and `undetermined` are left out when there is nothing to say. A reader
ignores a field it does not know, and a block or an action of a kind it does not know.

### As it is written

A device that sends `Accept: text/event-stream` gets the reply as events, each one line `data: {…}` and an empty line:
any number of `answering`, then one of the four kinds above, after which the stream ends. A refusal comes before any event,
as a status and its code. Any other device gets the last reply alone, as JSON; both read the same path to its end.

```jsonc
{ "kind": "answering", "text": "…", "answer": { … } } // all that is ready so far, in the shape above
```

Each `answering` holds everything the one before it held, at its place, word for word and mark for mark, and adds below
it; so does the whole answer at the end. What a later word could still change is held back (`AnswerAsWritten`):

| Of the answer | Is ready |
| --- | --- |
| the first paragraph and what follows it before the parts, with their sources | when the first heading stands. Until then the model may still call a tool, or say that the question is off the subject; an answer without headings, which is a short one, comes whole |
| a part, with its source, «Приложение этого не определило» and actions | when the next heading stands, since its marks may come on its last line |
| `missing`, and `said: "done"` | with the opening; named under a part, or after a tool below what was shown, at the end, as its line stands above the parts |

**However an answer breaks off, its last reply says what stands.** By `cutOff`, `timeout`, `modelError` or `toolLimit` the
parts that were ready stay, a paragraph included that no heading followed yet, and nothing half written is shown. Of a
`declined` answer nothing stands, as the providers ask: what was shown is taken away. When the connection is lost there is
no last reply, and what was shown stays.

A model may write part of its answer and then call a tool. The `toolCalls` entry then carries as `text` what this turn
showed, and only that: a word that was never shown is left out, for the model too. The device sends the entry back as it
came, so with several calls the model reads each piece once, beside the calls it came before. What was shown is checked
against what the app had told by then, so nothing the tool tells changes it (from rare words that would not
read back the same, a paragraph that is only «Из нот», the rest of the turn waits for its end), and the answer goes on
below it: what follows before a next heading is a part whose `heading` is empty.

A device that closes the connection stops the model's request too. Nothing is sent while the model thinks: a turn takes at
most two minutes (`Assistant:TimeoutSeconds`), and Azure Container Apps closes a connection only after four without a byte.

### A part

```jsonc
{
  "heading": "Аккорд в 8.",     // plain text; empty for what goes on after a tool with no heading of its own
  "source": "reading",          // "notes" «Из нот», "reading" «Прочтение», "knowledge" «Общие знания»
  "undetermined": "chord",      // only with "reading": the muted line «Приложение этого не определило» under the part;
                                // "key", "chord", "cadence", "return" or "rhythm"
  "blocks": [ block, … ],       // empty when the heading says it all, or for a comparison alone
  "actions": [ action, … ]      // in order; none is common
}
```

### A block

| Kind | Fields |
| --- | --- |
| `text` | `inlines`: one paragraph |
| `table` | `columns`: the head, plain texts, the first one empty when the first column names the rows; `rows`: a list of rows, each a list of cells as long as `columns`, each cell a list of inlines (empty for an empty cell) |
| `rows` | `rows`: each `{ "bars", "text" }`, a place and what is in it («2–4», «Am → E → Am»), which a tap plays once; `chords`: the texts are chords. Only a ready answer has them |
| `places` | `places`: each `{ "bars" }`, places a tap goes to, all of them ringed in the notes. Only a ready answer has them |

### An inline

`{ "text": "…" }`, with at most one link beside the text:

| Field | The text is | A tap |
| --- | --- | --- |
| `fact` | the words of an app's fact: a chord's name, or the model's own words for a fact with no name | what `facts` holds under this id |
| `term` | a glossary term | the card of `terms` with this id |
| `bars` | a place in numerals by the kit: «8.», «2–4», «0.3–4.2», «4.3–8», «6.2», «4.2½–8» | shows it in the notes |

`bars` is `{ "from": 0, "to": 1 }`, the bars as numbered in the notes with a pickup as 0, and `beats` beside them
(`{ "from": 3 }`, `"to"`: the last beat inside the place) when the answer names a beat, `"fromPart"` and `"toPart"` with the
sign of a beat's part («½») when an edge lies between two beats. The first beat of the first bar and the last one of the last
bar are left out, as the numerals do. For VoiceOver the app says the place itself from these numbers,
since a synthesiser reads «6.2» as a fraction. Spaces and punctuation around a link are in the neighbouring texts, so the
inlines are joined as they are.

### An action

| Kind | Fields | Does |
| --- | --- | --- |
| `play` | `label` «Сыграть 7–8», `bars` | plays the bars from the notes, at most eight |
| `compare` | `label` «Сыграть оба варианта», `bars`, `draft` | plays the bars as written, then as the draft has them |
| `playAll` | `label` «Послушать все места подряд», `places` (each `{ "bars" }`) | plays the places as written, one after another; only in a ready answer |
| `ask` | `label` «Где ещё в пьесе», `question`, the id of a ready question | asks it; only in a ready answer |

`draft` is `{ "call": "…", "index": 0 }`: the entry `index` of `drafts` in the result of the tool call with this id, among
the calls the app ran for this question. A draft that a comparison plays is not offered for acceptance.

The labels are written in the language of the app's words. The other sentences that are the app's own («Я здесь только
для музыки и этой пьесы.», «Композитор не указан», «Приложение этого не определило», the names of the sources) come as
ids: their words are the app's.

## A ready answer

The app answers some questions itself (`assistant.ready`, `Assistant/Ready`): about the place attached to the question, about
several (how the notes of two differ, what the harmony of all has in common), or about the whole piece with none, with no model, no network and nothing sent, so without Pro and the consent. Its answer has the shape
above and stands in «Готовые ответы», in no conversation, until the musician touches «Обсудить»: then a new conversation begins with it, and its
`text` goes to the model only as history, with a later question of the musician's own. Beside the lists above it has `actions` of its own (`answer.actions`; left out in the model's answers), since it
has no parts. It states what the notes give as a likelihood («Похоже, …»), and says what they do not tell. Nothing the
model writes makes `rows`, `places`, `playAll` or `ask`.

## What the model writes

Text with blank lines between paragraphs. Every mark is optional, and one that is badly written costs its mark, never the
text.

| Written | Read as |
| --- | --- |
| the first paragraph | the lead; an answer that opens with a heading and one paragraph under it at most has the heading as its lead («Ответ» and «Коротко», which say nothing, are left out) |
| `## Heading {notes}` | a part and its source: `notes`, `reading` or `knowledge`; the Russian names are read too. The `#` stand apart from the words: `D#` and `#5` are notes. A heading with nothing under it is a part without blocks |
| `{knowledge}`, `{notes, reading}` on a line of its own, before any part | the sources of an answer without parts |
| several marks in one part, or before the first one, in one line or in many | all of them: the opening names each, a part takes the one that claims least; a mark under a heading with no words belongs to the part above, as does all that stands there; a heading that is only a link to nothing has none |
| `{knowledge}` inside a paragraph or a table | a mark too, taken off the text |
| `{до, ми, соль}`, `(ноты)` at the end of a sentence | words. Only a heading or a line of its own takes a mark in other brackets, or drops one that nobody knows (`{facts}`) |
| `{plain}` on a line of its own | an answer that states nothing of the music (a question back, a place that is too long): no source |
| `[[chord.3.1]]`, `[[structure.recurrences\|ещё два раза]]` | a link to a fact by its id: shown as the app names it (`shows`), or with the model's own words after the bar when it has no name |
| `[[term.cadence\|каденцией]]` | a link to a glossary term |
| `[[bars:8]]`, `[[bars:2-4]]`, `[[bars:0.3-1]]`, `[[bars:4.3-8]]`, `[[bars:6.2]]` | a place, also in a heading; `[[2-4]]` is read too |
| `\| … \| … \|` lines | a table |
| `[[undetermined:chord]]` on a line of its own in a part | the part states what the app did not determine |
| `[[compare]]` on a line of its own in a part | the draft the model made last, to be heard against the notes |
| `[[noComposer]]` on a line of its own | the composer is needed and not known |
| `[[offSubject]]` at the start of a line | the question is not about music or this piece |
| `[[done]]` at the start of a line | the app did what the musician asked for; an answer to a question asked beside it may follow |

## The check

The check is one piece of code for the server and the device. It never replaces an answer and never shortens one. What it
passes is written as markup again (`text`), each fact with its words (`[[chord.3.1|E]]`), so the model reads in the next
turn what the musician saw.

A fact is linked by the id it was told under. The context's ids are its own; `facts.get` puts the bars and the hand it
read before each id (`23-26.melody.range`, `1-4.R.melody.range`), since the same fact is told differently of another
place. A tool may tell a fact of the context again under its id; an id told with two different texts links nothing.

Numerals follow the kit's «Такты числами»: a single bar carries a dot, «8.», and a sentence that ends on it has
no second one.

| Written | Shown |
| --- | --- |
| a part `notes` that links no fact of this question's context or tool results | the part, marked `reading` |
| a part marked twice, `notes` and `knowledge` | the part, marked `knowledge` |
| a part or a short answer with no source, or one nobody knows | marked `reading` |
| a link to an unknown fact or term | its words as plain text; an id with no words of its own is left out |
| a chord, a key or a bar linked with words that say something else | the app's name for it |
| a place outside the piece | its numerals as plain text, without a link |
| a beat the bar does not have | the place without the beat |
| `undetermined` in a part not marked `reading`, of another kind, or where the app did determine it | nothing |
| `noComposer` when the piece has a composer | nothing |
| `compare` without a draft made for this question | nothing |
| `offSubject` beside an answer | nothing; the answer stays. Beside one plain sentence, which is the model saying the same, the app's sentence stands instead |
| `done` where the app has no line of its own for this question: no action went through to it (a tool's `ok`, a card's `offer` among them, or the device's "could not" with `told`) | nothing; the model's sentence stays |
| `done` beside one plain sentence with no source, which is the model saying the same | the app's sentence alone; the model's too where music-core refused one of the calls, as only the model can say that |

What was done, or why it could not be, is always the app's own sentence, written on the device from what happened: the
result of an action's call holds `action`, what the device is asked to do, never a sentence.

The actions are music-core's own: under a part, the first place it links (in its heading or its text) of at most eight
bars, a longer one passed over, or the run of chords it links when it names no place; a single bar is played with the one
before it; a place that an earlier part already plays is not offered twice. In a draft's place none is offered: its bars
are counted from the place's own first bar and are not the piece's.
