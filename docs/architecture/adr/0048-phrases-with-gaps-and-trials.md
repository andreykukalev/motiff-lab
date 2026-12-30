# 0048 · Phrases with gaps, a trial in its place and the exact tempo (project file version 28)

Status: accepted, 2026-12-30: the plan of builds 1.30 to 1.36 agreed by Andrei on 2026-12-29 (build 1.31, #1427; build
1.32, #1430 to #1432). Build 1.31 reads the file and never writes it; build 1.32 writes it.

## Context

The musician marks a phrase where they work, not from the first bar on (the assignment of 2026-12-29, section 4, item 4):
the music between two phrases belongs to neither. The file of version 25 (0043) keeps where phrases end, each starting
where the one before ended, so it cannot say that. The same week brings a trial of a draft that stands in its place in
the piece (build 1.35) and a tempo that is an exact share, not a whole percent (build 1.32). Both iPads are updated in one
day at best, and in between one of them meets files the other wrote.

## Decision

### 1. One change of the file for all three

Version 28 holds the three together (`docs/project-file.md`, "Version 28"), so the file does not change again in 1.35:
`workspace.phrases.spans` in the place of `ends`; `workspace.tries`, the trials that stand in the piece; `tempoShare` of a
resume point in the place of `tempoPercent`. The main notes of a place need nothing in the file, and a bookmark's name
stays as it is.

### 2. `minReader` is 28, and 1.31 reads 28

A build before 1.31 would read a file without `ends` as damaged, so it is told the file is newer. Build 1.31 is told the
shape beforehand (`ProjectFile.Readable`): it opens such a file read-only, shows and plays the piece on the phrases as they
lie, and writes all of it back as it came. It still writes version 27, and still refuses any file whose `minReader` is
above 28.

A trial is not played there: where one stands, the notes as written are shown and heard. The tempo is the nearest whole
percent that build plays.

### 3. Nothing is changed in a piece a later build saved

Until now only the calls that answer the file refused such a piece, so a change was made on the screen and lost with it.
Every call that changes the musician's work now answers `readOnly` before it changes anything (`Facade/LaterBuildsPiece`),
in the musician's language, saying why and what to do.

### 4. What was done on the iPad not updated yet waits for the update

A copy a later build saved online takes the piece, read-only. What this iPad had changed meanwhile was kept beside as a
second piece (the 1.6 plan's decision 39): nothing was lost, but the library held the piece twice and its phrases were
never together again. It now **waits** (`project.resolve` "waits"; the iPad's `WaitingCopies`): the copy and the one both
last agreed on stay on this iPad, outside the library, and are merged with the piece on the first pass after the update,
as any two copies are.

### 5. The edits of phrases that lie apart (build 1.32)

A boundary two phrases share is one: moved or taken away, it is so for both. One with music no phrase holds beside it is its
phrase's own: it moves for that phrase alone, up to the next phrase, and taken away the phrase goes with it (`OwnPhrases.Edits`).
A place is made a phrase as it lies, and refused over another phrase; a phrase taken away leaves those beside it as they
are. Two copies' phrases merge by the tick each starts at (`LaidMerge`); one that would lie over another is a conflict, so
the previous copy is kept beside, and nothing is cut to fit. A phrase is kept with its name and parts, whichever copy it is
from. A page put in before the piece's first bar moves the phrase there as it moves a bookmark, where a phrase of version 25
began with the piece; other Notes with a bar more at the start leave it at the piece's start, as before (the acceptance
scenario n of `ReadingAgain`).

## Consequences

- Build 1.32 changed the reader's gate, not the shape: `Version` 28, `MinReader` 28, the conversion from 27, the merge of
  `spans` and `tries`, and the edits of phrases that lie apart. The trials themselves come in 1.35.
- Notes deleted from a piece that keeps its PDF stay in the file for their return (#1435; docs/project-file.md, "Removed
  notes"): two fields on an entry of `notes`, which build 1.31 keeps and shows as other notes.
- The merge of a waiting copy first runs in build 1.32, but it is written and tested here, by the build that keeps such
  copies.
- A waiting copy is on one iPad only. Deleting the piece there deletes it; removing the app loses it, as it does any
  piece not sent yet.
- Builds up to 1.30 refuse a file of version 28. An iPad left on one of them does not open such a piece until it is
  updated; its own copy stays as it is.
