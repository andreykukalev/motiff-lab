# 0051 · A package of pieces is one file

Status: proposed 2027-01-01. Decided by Andrei: that there is a package, what goes in and what never does (2026-12-31,
2027-01-01; brief 4.1.23 to 4.1.25). Proposed here: the file's format and how it is written and read. The fields are in
[package-file.md](../../package-file.md).

## Context

A musician gives pieces to a student, a teacher or an ensemble, or moves their own PDFs and recordings to a second iPad,
by any way a file travels. There is no server, no sign-in and no Pro in it. A piece's notes are a few hundred kilobytes, its
PDF up to 50 MB and its recordings hundreds of megabytes, so a playlist can be gigabytes. The receiving app may be older than
the sending one, and the file may arrive cut short.

## Decision

### 1. A ZIP archive with a list inside

The notes are ordinary project files, each PDF and recording is stored as it was added, and `package.json` says what is
there. The app tells a package by its first bytes, never by its name. The extension and the app's name are not part of the
format: the format's own names (`motiff-lab-package`, the media type) stay if the app is renamed.

### 2. Written and read in music-core, through streams

`Projects/Packaged` writes a piece at a time and copies files in steps, so neither side holds more than one piece in memory.
The app opens the files, gives the streams and shows the progress. Nothing of a package crosses the JSON facade but its list.

### 3. What goes to another musician is listed, not what stays

`SharedPiece` makes a new piece from the parts that may go. A field the project file gains later therefore stays home until
someone decides otherwise; a test over every golden file holds this.

- Always: the working notes with the corrections the sender sees, where they came from, the title and composer, the tempo
  set for the piece. Bars the sender took from a performance go as corrections; the performance, which may be their own
  playing, stays home.
- By choice: each PDF, set of photos and recording; «Мои пометки» as one (pencil, margin notes, highlights, fingering,
  phrases and bookmarks) with a signature.
- Never: the stack, observations, takes, conversations, drafts, own versions and other Notes, and also what the sources do
  not name and is the sender's own work: labels, own chords, keys and sections, ideas, resume points, tags, settings, saved
  stretches of a recording, marks «что не так».

The reader makes the same copy again, so a package written by something else cannot bring in what this app would not send.

### 4. To the musician's own iPad everything goes

A package says whom it is for. For one's own iPad («Файлы для моего iPad», «Сохранить пакетом») it has no signature and
nothing in it is someone else's: either only the files, for pieces that came online, or pieces whole, drafts included, since
a piece too large to save online may be so because of them.

### 5. Nothing is added until all of it is whole

Opening checks the archive, the list and that every piece and file is there. Each file is checked against its fingerprint
while it is copied aside; only then is anything put into the library. Three refusals have their own words: another kind of
file, damaged, made by a later version (with that version's number).

### 6. Receiving

- From another musician a piece is already here when the same notes are in it, byte for byte as imported, whatever either
  musician corrected since: only then do marks find their places. A piece without notes is here when it is of the same file
  (`SamePiece.Keys`). From one's own iPad the id alone says it.
- A piece that is here keeps everything of the musician's; the sender's marks come beside as a layer, those on a PDF's
  pages only when that PDF is in the piece here. A new piece gets a new id, and the sender's marks are a layer of it too.
- Adding is made ready in a folder aside and put in place by the app at the end, so stopping it, a damaged file or no space
  leave the library as it was. Taking it back removes the new pieces and, from the others, the layer alone
  (`package.unmark`): work done since stays.
- Someone else's marks are never mixed with one's own. They are a layer of the piece with the signature and the date, shown
  and hidden apart, not editable, removed whole (`ReceivedMarks`). They are never sent on to a third musician.
- This is project file version 29 (docs/project-file.md, "Version 29"), which also takes the optional `given` of a draft's
  name, for the app in other languages. A piece is written as version 29 only while it holds one of the two; every other
  piece stays version 28, so an iPad not updated yet goes on working at it. `minReader` stays 28: 1.38 opens a piece of
  version 29 read-only and loses nothing (tried with its music-core), so no build has to learn to read it first, as 1.31
  did for version 28 (0048). music-core reads, keeps and merges both before anything in the app makes one.

## Rejected

- **One JSON file with everything inside**, as the project file holds its PDF: a third larger, and read whole into memory.
- **A project file with marks cleaned out of it**: each new field would leak until someone remembered it.
- **Encryption or a checked signature**: there is no account to check it against, and the musician sends the file where they
  choose. The screens say «подписаны», not «от».
- **Writing the archive in Swift**: iPadOS has no ZIP of its own to write with, and the rules of what goes are music-core's.

## Consequences

- The app reads each chosen file twice while making a package: once for the fingerprint, so a book shared by ten pieces
  goes once, and once to copy it.
- A package with a newer project file than the app knows is refused whole, even if the change is small.
