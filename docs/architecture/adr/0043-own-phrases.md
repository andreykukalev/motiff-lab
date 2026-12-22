# 0043 · The musician's own phrases, the only phrases a piece has (project file version 25)

Status: proposed (version 2.0 «Полка», «Лист на пюпитре» PR 4 «Свои фразы»), 2026-12-22. The brief for the
implementation, sections 4.3.4, 4.3.11, 4.3.12, 4.3.14, 4.3.18 and 4.3.19, and rule 4 of 7.1 («Приложение само не
находит и не расставляет фразы, ни явно, ни скрыто»); Andrei's answers of 2026-12-21 (the arrows go by parts only while
a part is the place). It supersedes the decisions that had the app find the phrases: the three phrase levels of
[0018](0018-redesign.md), section 3, the automatic phrasing behind the phrase as the unit of work in
[0013](0013-interaction-model.md), and the phrase anchors of [0026](0026-project-continuity.md) C1 (#318).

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

- `Ends`: the phrase boundaries, in ticks, each after the piece's start. The first phrase starts with the piece, each
  boundary ends a phrase and starts the next one when another boundary follows; after the last boundary nothing is
  marked. Phrases therefore lie one after another with no gaps and are numbered by counting, never by a stored number.
- `Cuts`: the boundaries of parts, each strictly inside a phrase («3а», «3б»; the letter is counted, in the language).
- `Names` and `PartNames`: a name by the tick its phrase or part starts at.
- `Remembered`: the tick of the phrase or part the musician stopped at («Продолжить с фразы N»).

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
| Closes (`PhraseCloses`, the fact `phrase.close.N`, was `sentence.N`) | how each phrase ends, read from its last notes | none |
| Form (`FormAnalyzer`, `dna` sections, the Contents) | runs of phrases that end on a full close, lettered by shared material | no sections |
| Ideas and motifs of Piece DNA (`IdeaFinder`, `MusicalIdeas`) | the openings of the phrases that come back | none |
| `structure.phrases`, `melody.phrases` facts | the musician's boundaries in the passage | left out |
| The assistant's piece digest | the phrases by number and bars | no phrase items |
| The fingering strategy "phrases" | by the musician's phrases | as one stretch |
| Motifs inside a phrase (`motifs` in the phrases answer) | gone | gone |
| Ideas and resume points | lie by their own ticks; no anchor | the same |

Anything read over the phrases (closes, sections, motifs) is still inferred and says so; the phrases themselves are the
musician's and are not marked inferred.

### 3. The project file, version 25

`workspace.phrases` becomes

```json
"phrases": { "ends": [2880, 5760], "cuts": [4320],
             "names": [ { "at": 2880, "name": "Ответ" } ], "partNames": [ { "at": 4320, "name": "повтор" } ],
             "remembered": 4320,
             "before25": { … } }
```

`minReader` becomes 25: the meaning of `phrases` changed, so a build of 1.6 to 1.19 must not open the file read-only and
show found phrases over it; it refuses it as a file of a later version.

**Migration (any earlier version):** a boundary the musician set or moved at the phrase level (`added`; a moved
boundary is one removed and one added) and a phrase boundary they ended a sentence at (`sentences.added`) become
`ends`. A cut they set at the short level (`short.added`) that lies before the last boundary and is not one becomes a
part's boundary. The found boundaries, and so `removed`, disappear, and the anchors with them: an idea and a resume
point keep their own span. A file with no such edits opens with no phrases.

**The way back:** when the old file held an edit or an anchor, what it held is kept in the file as it was, in
`phrases.before25`: `{"phrases": <the old object>, "anchored": {"observations": {id: anchor}, "resumePoints": {id:
anchor}}}`. Nothing reads it; it is written back on every save and merges as one value. A rollback tool can restore a
1.x file from it.

**Sync:** `ends` and `cuts` merge as sets of ticks, `names` and `partNames` entry by entry by `at`, `remembered` and
`before25` as single values (`MergeRules`).

### 4. The facade, contract 18

`phrases` and `phrases.edit` answer `{phrases: [{number, name, onset, end, firstBar, lastBar, bar, beat, selectable,
parts: [{index, letter, name, …}]}], remembered, state, sections}`; `phrases.edit` takes `start`, `split`, `remove`,
`remember` (a tick), `move {from, to}`, `name {at, part, name}` or `restore` with `expected` (the state before and
after a step: Undo and Redo), and adds `previous`. `phrases.neighbour {place?, cursor, after}` answers the place an
arrow goes to. `phrases.reattach` is removed. `understand` answers `phrase` in place of `sentence`.

## Consequences

- A piece opened for the first time shows no form, no closes and no ideas in Piece DNA until the musician marks
  phrases. That follows from rule 4 of 7.1; whether the form should later get a segmentation of its own that is not
  called phrases is an open question for Andrei, not decided here.
- A 1.x file loses the found phrases on its first save by 2.0. The player's own edits survive as phrases, and the old
  data stays in `before25`.
- A file saved by 2.0 does not open in 1.x.
- The iPad reads the new answers (`PiecePhrases`, `PhraseUnit`, `PhraseState`); its neighbour rule is deleted for
  music-core's. The signs, the strip and the pencil's gestures come with PR 5.

## Open questions (for Andrei)

1. Boundaries are kept in ticks, on a note's start, not in bars.
2. Phrase 1 always starts with the piece, and phrases have no gaps between them.
3. Which 1.x edits become phrases (section 3): a single boundary at tick T gives one phrase from the start to T.
4. Anchors are dropped; ideas and resume points keep their span.
5. `minReader` 25.
6. The assistant's piece digest now carries the musician's phrase numbers and bars (their own marks, no note
   content); the consent text may need a word.
