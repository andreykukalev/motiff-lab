# 0047 · The lines and pages of the notes, kept with the piece (project file version 27)

Status: accepted (build 1.28), 2026-12-25: Andrei's answers of 2026-12-25 to the plan of the note screen. Built in three
pull requests: the engine, the file and the calls (#1345, this record); the screen that lays the notes out by them
(#1347, #1348); the lines of pieces read before (#1349).

## Context

The page laid the notes out anew on each opening: Verovio put as many bars on a line as its width took. So the lines
were neither the paper's nor the same from one build to the next, a larger note size moved bars to other lines, and a
musician who knows where a bar stands on their sheet had to look for it. Andrei, 2026-12-25: «Запишите строки в саму
пьесу. Следующие обновления приложения и движка нот их не сдвигают.»

## Decision

### 1. The lines belong to the notes and are written into the piece

Each Notes keeps `layout` (`Projects.PieceLayout`): the choice «Тактов в строке», the lines and pages written down for
each choice (`Pieces.ScoreLines`), what they were read from, and how wide the bars are. Lines written down are never
written again. Nothing in it depends on the screen: which page of the iPad a line falls on, when the paper's pages are not
used, is the app's.

### 2. By tick

A line begins at a tick of the notes. A bar's number is a reading of the engine that may be corrected (#1346), the
music is not. A place that falls inside a bar gives the bar to the line where it began.

### 3. What the paper says

- **A PDF read on the device** marks each system's first bar (`print new-system`) and the size of its notes
  (`defaults`) in the MusicXML the reader writes. A bar an engraver tore across two lines, the first ending with no bar
  line and the two halves filling the meter, is one bar, on the line where it began (`Import.Vector.TornBars`).
- **A scan or a photo** takes the lines its engine marked, else the systems the page's evidence found its bars in
  (`Import.Scan.ScanPaper`).
- **A MusicXML file** takes the lines it marks. A file that marks only some of them (a line of more than 16 bars, a page
  with none and more bars than in any line marked) does not tell its lines.
- Lines are given whole or not at all: notes whose lines were not told stand on «Обычно» and say so (`linesUnread`).

### 4. Notes from before

Notes an earlier build read stand as they stood: «Как сейчас» is a choice for them, and the app writes down the lines it
shows on the first opening. They change to the paper's only when the musician chooses it.

Then the piece's own PDF is read again on the iPad, for its lines alone (`lines.read`, `Projects.LinesReadAgain`): the
bars of the piece are laid whole, one after the other, on those of the new reading (`Performance.PrintedBarMatch`), its
notes are let go, and each bar stands on the line its music stands on. The match that carries corrections over
(`ReadingMatch`) is not used: it takes the first of several places alike, and music comes back. The bars need not be
counted alike: half of a torn bar, once a bar of its own, stays on the line where the bar began, a page the piece has not
is left out, and a piece that is a part of its PDF takes the lines it is on. Bars of other music between two that are the
paper's are counted. The lines do not fit when a third of the bars or more are other music, or more than two at an end, when
a stretch of the piece is not on the paper, or when two ways to lay the bars are as good and a line begins otherwise in
them: the notes stand as before and say so (`linesUnread`). Better no lines than wrong ones, as lines once written stay.

### 5. The breaks go into the notation

`notation` of the whole piece writes a line or page break (`<sb/>`, `<pb/>`) before the bar each begins with. Verovio
lays the notes out by them with `breaks` `encoded` (or `line`, the pages left to the height) and ignores them with
`auto`, so a page that does not know them yet is as it was (`tests/shared/broken-lines.test.mjs`).

### 6. The size of the notes on the paper

The height of a staff and the length of a line, in millimetres, go with the lines: the app needs them to engrave the same
bars in the same line without the notes touching. A scan's paper is taken to be A4 wide.

### 7. The file

Version 27, `minReader` 25: the builds 1.25 to 1.27 open it only for reading and write nothing back. Before a file of an
earlier version is first written as 27 the iPad keeps a copy of it (`EarlierCopies`, "The copies of earlier files" in
docs/project-file.md).

### 8. A bar's number is the printed one

Until 1.28 a bar printed longer than its time signature was counted as two or three, so the numbers after it ran ahead of
the paper's (#1346). It is one bar now (`Time.MeterMap`, `longBars`), and a file of version 27 names bars by the numbers
of the paper. What a file keeps by tick stays where it is; what an earlier one keeps by a bar's number (bars confirmed and
marks on a scan, flags of Check, what was taken from a recording, the bars a draft came from) is renumbered as it is read
(`Projects/File/Legacy/BarsBefore27`), and a stroke kept against a part of a bar is kept against the whole one, at the
same moment. The bars a recording's frame names in the Notes are renumbered too, also where other Notes keep them. Numbers
inside names and notes the musician wrote are not touched.

What the iPad keeps beside the file goes by the same numbers. The assistant's conversations of then are renumbered once
(`bars.earlier`): the places an answer shows and plays, and the numbers in the words that name them. The rest of the words
stays, the model is told nothing of those conversations, and a draft not accepted is cancelled. The crops of a scan's bars
are kept by the notes' name, which is another one for notes with a long bar (`ScanRequest.NameOf`).

MIDI has no bar longer than its signature: an exported file writes one in a signature of its own length ("6/4") and
gives the one in force again after it. A version put together does the same (`TimeSignature.OfLength`).

A bar split at a repeat sign or an ending in the middle of it is still counted as two, as MusicXML writes it.

## Consequences

- A new engine of the notes, or a new Verovio, must lay out `tests/contracts/broken-lines.mei` as it is.
- A layout is no work of the musician's: two copies of a piece that differ in it merge without a conflict.
- A bar torn across two pages stays in two, as each page is read alone.
- The former size of the notes (`workspace.largerNotes`) is only read since #1348: it becomes a number of bars in a line as
  the piece is first laid out, or stays beside the lines of «Как сейчас», which stood at it.
