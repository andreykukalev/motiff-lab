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

## Consequences

- A new engine of the notes, or a new Verovio, must lay out `tests/contracts/broken-lines.mei` as it is.
- A layout is no work of the musician's: two copies of a piece that differ in it merge without a conflict.
- A bar torn across two pages stays in two, as each page is read alone.
- The former size of the notes (`workspace.largerNotes`) is only read since #1348: it becomes a number of bars in a line as
  the piece is first laid out, or stays beside the lines of «Как сейчас», which stood at it.
