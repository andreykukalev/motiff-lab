# 0043 · The musician's own phrases, the only phrases a piece has (project file version 25)

Status: proposed (version 2.0 «Полка», «Лист на пюпитре» PR 4 «Свои фразы»), 2026-12-22. The brief for the
implementation, sections 4.3.4, 4.3.11, 4.3.12, 4.3.14, 4.3.18 and 4.3.19, and rule 4 of 7.1 («Приложение само не
находит и не расставляет фразы, ни явно, ни скрыто»); Andrei's answers of 2026-12-21 (the arrows go by parts only while
a part is the place). It supersedes the decisions that had the app find the phrases: the three phrase levels of
[0018](0018-redesign.md), section 3, the automatic phrasing behind the phrase as the unit of work in
[0013](0013-interaction-model.md), and the phrase anchors of [0026](0026-project-continuity.md) C1 (#318).

Amended on 2026-12-22 by Andrei's answers on PR 4 (the brief's 7.32, items 8 to 12; PR 4b), in place, as no build or
tag had written version 25: the unmarked rest and the phrase closed at the piece's end (sections 1, 3 and 4), the copy
of the 1.x file and what 1.x does with a version 25 file (section 3), and no phrases to the assistant (section 5).

Amended on 2026-12-23 (version 2.0, stage 4 «Понять место и пьесу»; the brief's 4.6.1, 4.7.5 and 4.7.8): where the piece
stops and what comes back in it are read from the notes (`PieceStops`, `StructureAnalyzer`, `IdeaFinder`), the same with
any phrases and with none, so the map's closes and ideas and the assistant's facts of them no longer wait for phrases
(section 2). They are inferred readings of the music and set no phrase.

## Context

Until 2.0 music-core found the phrases itself (`Analysis/Phrasing`: boundaries from rests, cadences and returns, at
three levels, short units, phrases and sentences), and the musician corrected them: the project kept only the changes
(`phrases.added`, `phrases.removed`, the same for the short and the sentence level). Ideas and resume points were
attached to a found phrase through a stored anchor, and the form, the closes, the ideas of Piece DNA and several facts
were read over the found sentences.

«Полка» turns this over: a phrase is what the musician marks with the pencil, the app never proposes one, and a piece
nobody has marked has no phrases. The signs, the strip and the pencil are PR 5; this record is the engine and the file.

## Decision

### 1. One model, in music-core

`Pieces/OwnPhrases` is the only model of phrases. It keeps what the musician set and nothing else:

- `Ends`: the phrase boundaries, in ticks, each after the piece's start. The first phrase starts with the piece, its
  pickup included, each boundary ends a phrase and starts the next one when another boundary follows. Phrases therefore
  lie one after another with no gaps and are numbered by counting, never by a stored number.
- After the last boundary the piece is **unmarked** (brief 4.3.11, 4.3.18): that rest is not another phrase. It has no
  number, the strip draws it as a plain line, the phrase map leaves it out, and no arrow goes into it.
- `ToEnd`: the musician closed the last phrase with a boundary at the piece's end. The last of `Ends` is then that end,
  and `In(end)` reads the phrases against the end the piece has now: a closed last phrase ends there wherever the end
  was when it was closed (the notes read again, a page put in), and a last boundary that lies at the end counts as
  closed. The last boundary taken away or moved clears it; every other edit keeps it.
- `Cuts`: the boundaries of parts, each strictly inside a phrase («3а», «3б»; the letter is counted, in the language).
- `Names` and `PartNames`: a name by the tick its phrase or part starts at.
- `Remembered`: the tick of the phrase or part the musician stopped at. Since 23.12 the app neither sets nor shows it
  (Andrei cancelled «Продолжить с фразы N»); the field stays in the file as it is.

The edits are pure functions on it (`OwnPhrases.Edits.cs`): start a phrase, divide one, remove a boundary, move one (a
name and the remembered place go with it), name, remember. A boundary lands on a note's start (`phrases.edit` snaps
it). `Neighbour` is the shelf arrows' rule, moved here from Swift: the neighbouring phrase counted from the chosen
place's start or, with none, from the cursor; by parts only while the place is a part.

Each list merges value by value between two devices, so a merge can leave a cut or a name where no phrase holds it.
Those are kept as they came and read as nothing; the next edit on the device drops them.

### 2. Nothing finds phrases

`Analysis/Phrasing` is deleted whole (the boundary finder, the three levels, the short units, the sentences and their
grouping, the edit algebra over found boundaries), with the phrase anchors (`ProjectAnchors`, `PhraseAnchor`,
`phrases.reattach`) and the written phrase marks the finder read from MusicXML. No analysis segments a piece into
phrases in their place, seen or hidden. What used to read the found phrases now reads the musician's, and does without
when there are none:

| What | With the musician's phrases | With none |
| --- | --- | --- |
| `phrases` | their phrases, parts, names, the place stopped at; the sections over them | empty lists |
| How a phrase ends (`PhraseCloses`, the fact `phrase.close.N`, was `sentence.N`) | read from its last notes | none |
| Where the piece stops (`PieceStops`, `dna` closes) | from the notes | the same |
| Form (`FormAnalyzer`, `dna` sections, the Contents) | runs of phrases that end on a full close, lettered by shared material | no sections |
| Ideas of Piece DNA (`IdeaFinder`): the openings that come back | from the notes: the piece's start and where it goes on after each stop | the same |
| Ideas by what they are (`MusicalIdeas`, an experiment) | over the phrases | none |
| `structure.phrases`, `melody.phrases` facts | the musician's boundaries in the passage | left out |
| The assistant's digests | nothing of the phrases (section 5) | the same |
| The fingering strategy "phrases" | by the musician's phrases | as one stretch |
| Motifs inside a phrase (`motifs` in the phrases answer) | gone | gone |
| Ideas and resume points | lie by their own ticks; no anchor | the same |

Anything read over the phrases (how one ends, sections) is still inferred and says so; the phrases themselves are the
musician's and are not marked inferred.

### 3. The project file, version 25

`workspace.phrases` becomes

```json
"phrases": { "ends": [2880, 5760], "cuts": [4320],
                          "toEnd": true,
             "names": [ { "at": 2880, "name": "Ответ" } ], "partNames": [ { "at": 4320, "name": "повтор" } ],
             "remembered": 4320,
             "before25": { … } }
```

`toEnd` is written only when true: with it the last phrase runs to the end of the piece, without it the piece is
unmarked after the last of `ends`. So the file tells «фраза до конца пьесы» from «дальше не размечено» without the notes.

`minReader` becomes 25: the meaning of `phrases` changed, so a build of 1.6 to 1.23 must not open the file read-only and
show found phrases over it; it refuses it as a file of a later version.

**What a build of 1.x does with a version 25 file** (checked on 2026-12-22 against the tag `v1.23` and its music-core
run on such a file; the paths are in `docs/project-file.md`, "Older builds"): it refuses it before reading any field
and never writes it, on the device or online. Every call that takes a project file reads it first and answers an
error; the sync skips such a file here, fetches and then refuses such a copy online, and sends its own only with the
ETag it last saw, so the API answers 412 rather than write over a newer copy. The API reads only the envelope.

**The copy of the 1.x file:** before 2.0 can save a piece, the iPad copies its file as 1.x left it to the folder
`Before 2.0` beside the project files, once (`Before20Copies`; `docs/project-file.md`, "The copy of a file from before
2.0"). `before25` below keeps the old phrasing inside the file; this is the whole file.

**Migration (any earlier version):** a boundary the musician set or moved at the phrase level (`added`; a moved
boundary is one removed and one added) and a phrase boundary they ended a sentence at (`sentences.added`) become
`ends`. A cut they set at the short level (`short.added`) that lies before the last boundary and is not one becomes a
part's boundary. The found boundaries, and so `removed`, disappear, and the anchors with them: an idea and a resume
point keep their own span. A file with no such edits opens with no phrases. After the musician's last boundary the
piece is unmarked: in 1.x the last found phrase ran to the piece's end by itself and no boundary could be set there, so
nothing says the musician meant a phrase to the end; only a boundary of theirs lying at the piece's end itself is read
as closing it.

**The way back:** when the old file held an edit or an anchor, what it held is kept in the file as it was, in
`phrases.before25`: `{"phrases": <the old object>, "anchored": {"observations": {id: anchor}, "resumePoints": {id:
anchor}}}`. Nothing reads it; it is written back on every save and merges as one value. A rollback tool can restore a
1.x file from it.

**Sync:** `ends` and `cuts` merge as sets of ticks, `names` and `partNames` entry by entry by `at`, `toEnd`,
`remembered` and `before25` as single values (`MergeRules`).

### 4. The facade, contract 18

`phrases` and `phrases.edit` answer `{phrases: [{number, name, onset, end, firstBar, lastBar, bar, beat, selectable,
parts: [{index, letter, name, …}]}], remembered, unmarked, state, sections}`; `unmarked` is the rest after the last
boundary, `{onset, end, firstBar, lastBar}` (the whole piece while there are no phrases), or null once the last phrase
is closed at the piece's end, and `phrases.edit` "start" past the last note sets the boundary at the piece's end; `phrases.edit` takes `start`, `split`, `remove`,
`remember` (a tick), `move {from, to}`, `name {at, part, name}` or `restore` with `expected` (the state before and
after a step: Undo and Redo), and adds `previous`. `phrases.neighbour {place?, cursor, after}` answers the place an
arrow goes to. `phrases.reattach` is removed. `understand` answers `phrase` in place of `sentence`.

### 5. The assistant does not get the phrases

**Replaced by [0045](0045-assistant-full-strength.md) (2026-12-22; Andrei, the same day, 13:03 UTC):** the phrases and
their parts go to the assistant with their names, under the consent that names them (built in assistant step A2). What is
read over them (form, closes, ideas) still does not. The rest of this section is what held before.

Sending the musician's phrases to the assistant and the consent text that names them come together (brief 4.14.6;
Andrei's answer 4 of 2026-12-22). Until then the assistant is given nothing of them: the open piece's
`AssistantPiece` is read with no phrases, so the piece's digest has no phrase items and neither digest carries a form,
a close or a phrase fact read over them. When they go, only the numbers and the bars go, never the names, and the
consent is asked again, as its list changed.

## Consequences

- A piece opened for the first time shows no form, no closes and no ideas in Piece DNA until the musician marks
  phrases. That follows from rule 4 of 7.1; whether the form should later get a segmentation of its own that is not
  called phrases is an open question for Andrei, not decided here.
- A 1.x file loses the found phrases on its first save by 2.0. The player's own edits survive as phrases, and the old
  data stays in `before25`.
- A file saved by 2.0 does not open in 1.x.
- The iPad reads the new answers (`PiecePhrases`, `PhraseUnit`, `PhraseState`); its neighbour rule is deleted for
  music-core's. The signs, the strip and the pencil's gestures come with PR 5.

## Answered (Andrei, 2026-12-21 and 22; the brief's 7.32)

1. Boundaries are kept in ticks, on a note's start: stands.
2. Phrase 1 starts with the piece, pickup included, and phrases have no gaps; the end of the piece is not a boundary
   until the musician sets one there (sections 1 and 3).
3. Boundaries the musician set or moved in 1.x become phrases, the found ones go, the old phrasing is kept (section 3).
4. Anchors are dropped; ideas and resume points keep their span.
5. `minReader` 25, with the copy of the 1.x file and the check of what 1.x does (section 3).
6. The assistant gets no phrases until the consent names them (section 5; it does since 0045).
7. Cadences, repetitions and returns must not depend on the musician's phrases (brief 4.6.1, 4.7.12): they will be
   read from the notes in the stage «понять место и пьесу», and form sections are set by the musician. Until then no
   2.0 screen shows the closes, the form or the ideas read over the phrases (section 2's table), and none says there
   are none.
