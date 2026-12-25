# 0044 · Labels of приёмы: the musician's words on places, kept in each piece's file (project file version 25)

Status: proposed (version 2.0 «Полка», «Лист на пюпитре» PR 7 «Метки приёмов», the engine and the file), 2026-12-22.
The brief for the implementation, sections 7.30, 4.11.10, 4.11.11, 6.8.2 item 10, rules 17 and 19 of 7.1, and 7.33
(a label is the musician's word; the app never proposes one and never finds similar places). Section 4.10.26 is
removed from the brief and is not built. The screens (the sheet of a place, the catalogue «Метки приёмов», «следующее
место с меткой») are PR 8; this record is the engine and the file.

## Context

The musician works on a place: a span of the piece they chose. «Полка» lets them put their own word on it («трель»,
«перелёт левой»), find every place with that word across the library, and go from one to the next. Nothing like it
was kept before: tags name a piece, bookmarks name a point, the path memory keeps doors passed at a place.

## Decision

### 1. A label is a word on a place, in the piece's file

`Projects.PlaceLabel` is a span of the working notes (`onset`, `duration`), a name and the time it was set. A place
may carry several labels; one name is on a place once. The piece keeps them in `Project.Labels`, written as
`workspace.labels` (`project-file.md`, "Labels"). The label belongs to the piece that has the place; beside the
pieces only its word is kept (section 2).

A name is the musician's text, cleaned as a title is (trimmed, spaces run together). Two names are the same label
when they differ only by case or by ё and е (`PlaceLabels.Key`): «Перелёт», «перелет» and «ПЕРЕЛЁТ» are one. The
spelling shown is the one first written; a later spelling of the same label takes it. No length limit is set (open
question 5).

### 2. The catalogue is gathered; the words are kept until deleted

`Projects.LabelCatalogue.Of(pieces, words)` gathers the labels of the library's pieces, given in the library's order: each
label with its places (piece, span, when marked). It is built each time from the pieces' files, as the list of tags
is, so it cannot disagree with them. A label has one number, how many places carry it; no other count and no status.

Changed 2026-12-25 (issue #1331; Andrei's finding on 1.26): a label no place carries stays, with 0 places, until the
musician deletes it, as the brief says (4.11.10, «метка без мест остаётся, пока музыкант её не удалит»); this record had
said that it does not exist. The words are kept in a library file of their own, `Labels.json`
([labels-file.md](../../labels-file.md)): the word and when it was put last, never a place, so the file cannot disagree
with the pieces. Not in the pieces' files: a word with no place belongs to no piece, and one kept in the piece it was
taken off would go with that piece. It is not sent to the musician's other iPads yet (left open there).

- The list is ordered by the number of places, most first, then by name (as the canvas draws it; open question 1).
- Last used: by the latest time a place got the label.
- Search: the labels whose name contains the typed text, those that start with it first; then, when no label has
  exactly that name, the name to create. The app proposes no other name.
- The places of a label: in the library's order (piece by piece, each in the order of its bars), or by date, the
  latest first (open question 2).
- The next place with a label: the one after the given place in that order, in another piece when the piece has no
  more, with the piece said. After the last there is none; it does not go round (open question 3). No «N из M».

Whether a place has a draft is answered `false` for now: a draft belongs to a place only once the drafts stage of
2.0 says how (open question 4).

### 3. The file: version 25, in place

`workspace.labels` is added to version 25 without a new number: no build or tag has written version 25 (the latest
tag, v1.23, writes version 24 with `minReader` 18; #1073 finalises 25). The field is left out while a piece has no
label, so every existing file and golden file is written byte for byte as before. `minReader` stays 25.

### 4. Sync

Labels are the player's data and merge on the project label by label (the place and the name's key), never a
conflict (`PlaceLabels.Merged`): a label only one copy has comes in, unless the copy both last agreed on had it and
the other side took it off; on both, the spelling of the copy kept and the earlier time hold. A rename on one device is
a removal and an addition, so a label added to another place under the old name on the other device stays under the
old name there. When other Notes become the working ones, or a page is put in, labels follow their bars as bookmarks
do (`FollowedWork`).

### 5. A change in every piece is one step

Renaming a label, or deleting it, changes every piece that has it. music-core makes the change to all the files in
one call (`library.labels.edit`): it reads them all, and when one cannot be read, or was written by a later build,
it refuses and changes none. It answers the new bytes of each changed file and each one's labels before, the step.
The iPad (`LabelFiles`) writes the files and, when a write fails, puts the ones already written back as they were,
so the library is never left with the label renamed in some pieces only. The label's
word changes in the same step (`LabelWordsRecord`). Undo sends the step back: each file's
labels are restored only while they are still as the step left them; otherwise the whole undo is refused. The piece
on the screen takes the same change in memory (`labels.edit`) and is saved by the app's own save.

Adding and removing a label on a place of the open piece is `labels.edit`, with the state before for Undo, as
`phrases.edit` does.

## Consequences

- A build of 1.x never sees labels: it refuses a version 25 file (0043).
- Nothing of labels goes to analytics. To the assistant they go under the consent that names them
  ([0045](0045-assistant-full-strength.md), 2026-12-22, assistant step A2).
- The catalogue costs one read of every piece's summary, which the library already makes; the bars of a label's
  places are read from the piece when the list of places is shown (`project.labels`).

## Open questions (for Andrei)

1. The order of the labels list: by the number of places, most first, as the canvas shows. Recommended: keep.
2. Places by date: the latest first. Recommended: keep.
3. «Следующее место» after the last place: none (the button has nothing to go to), not back to the first.
   Recommended: keep, as the brief gives no «N из M» to tell a round from a line.
4. The draft flag of a place: `false` until the drafts stage says when a draft is a place's.
5. A limit on a name's length: none in the engine. Recommended: the field limits typing, the engine does not cut.
