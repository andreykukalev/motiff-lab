# The project file (`.motiff.json`), versions 28 and 29

**Status (2026-11-16):** the web app is archived ([0032](architecture/adr/0032-ipad-first-web-archived.md)); the file stays the contract between the iPad app, the API and the web when it returns. While the web is frozen, a new version ships with the iPad alone, and the frozen web refuses files newer than it knows.

**Version 17 (2026-11-19, [0034](architecture/adr/0034-drafts.md); version 1.1):** keeps the layout of version 16; a piece with no notes may be only its recording (finding 29, "A piece with no notes"), and the piece's drafts come (`workspace.drafts`, "Drafts") with music-core's drafts step; nothing else changes. Builds since version 1.1 write version 17.

**Version 18 (2026-11-27, #314, #315; version 1.6):** keeps the layout of version 16 and adds `minReader`, the oldest version that may read the file (18); a file of a later version whose `minReader` this build meets opens read-only ("Files of a later version"). Unknown fields are kept in every workspace entity, and an unknown per-piece setting or variation operation is kept rather than damage ("Unknown values"). The piece's phrase level (`phrases.granularity`) is gone: the score shows every level, and a file of version 17 or earlier loses the override on reading. A scan keeps the pages no engine read (`scan.unread`, `scan.read`) and the player's marks «что не так» (`scan.marks`). The phrases what the player keeps is attached to are stored anchors (`phrases.anchors`, an idea's and a resume point's `anchor`, "Phrase anchors"). Builds since version 1.6 write version 18.

**Version 19 (2026-11-28, Andrei's decision 3 of the 1.7 plan; version 1.7):** keeps the layout of version 16 and adds the piece's «Ноты крупнее» step (`workspace.largerNotes`, "Larger notes"); a file of version 18 or earlier has none and opens at the A4 layout, as before. `minReader` stays 18: a build of 1.6 opens a file of version 19 read-only, keeping the step as an unknown field. The other part of version 19, playlists as a record of the library of their own (the 1.7 plan, item p-2), is not in this file: it is the playlists file beside the project files ([playlists-file.md](playlists-file.md)), made once from the pieces' `metadata.playlists`. Since the iPad's library switched to the playlists file (item p-4, the lead's decision 11, still within version 19) `metadata.playlists` is read, for that move, and never written: a file of an earlier build written again loses it, and `project.metadata`'s "playlists" stays in the open piece only. Builds since version 1.7 write version 19.

**Version 20 (2026-12-02, [0037](architecture/adr/0037-recording-notes-by-the-pieces-notes.md), Andrei's go on the 1.8 plan, 2026-12-01; version 1.8):** keeps the layout of version 16; a Notes heard in a recording may keep the frame its bars were taken from in the piece's Notes (`frameReference`) and the metre, tempo and pickup the player entered (`frameEntered`), both at the Notes entry's top level beside `transcription`, and its Check flags may name the seams of that frame (`ReferenceLeft`, `ReferenceBack`, `ReferenceJump`). A file of version 19 or earlier has neither and opens with its bars kept as before. `minReader` stays 18: a build of 1.6 or 1.7 opens a file of version 20 read-only with its bars as kept (the grid is in `transcription.bars`, which it knows) and keeps the frame whole, as unknown fields of the Notes entry, written back as they were, so the file it writes again, or answers to `project.pulled`, is the same file byte for byte. A seam flag on the working notes it keeps whole as an unknown one; other recording Notes that carry one it hides, their entry kept whole as unknown. Builds since version 1.8 write version 20.

**Version 21 (2026-12-03, [0038](architecture/adr/0038-guitar-versions.md) section 8, Andrei's answer 2 of the 1.9 plan, 2026-12-02 22:37 UTC; version 1.9):** keeps the layout of version 16; a draft may be a guitar draft («Сохранить для гитары»): it keeps the guitar version it was saved with (`guitar`: the instrument, the capo, the level, the fingering and each note's string and fret as the engine chose them) and the player's «другая струна» as steps of its journal (`kind` `string`, "Drafts"). A file of version 20 or earlier has none and opens as before. `minReader` stays 18: a build of 1.6 to 1.8 opens a file of version 21 read-only, shows a guitar draft with no «другая струна» as a draft of its notes and keeps `guitar` as its unknown field, and keeps a draft with a `string` step whole as an unknown one, both written back as they were. Builds since version 1.9 write version 21.

**Version 22 (2026-12-08, [0040](architecture/adr/0040-path-memory.md), the 1.16 plan's lead decision 1; version 1.16):** keeps the layout of version 16 and adds the path memory (`workspace.path`, "The path"): each place the player worked at, the doors passed there and the one passed last. A file of version 21 or earlier has none and opens as before. `minReader` stays 18: a build of 1.6 to 1.15 opens a file of version 22 read-only, keeping `path` as an unknown field of the workspace, written back as it came (checked with the music-core of 1.15, `Golden/README.md`). Builds 1.16 and 1.17 write version 22.

**Version 23 (2026-12-08, [0040](architecture/adr/0040-path-memory.md) as amended, the 1.18 plan; version 1.18):** keeps the layout of version 22 and adds the door «Сам» (`tryFirst`) to a place's `doors` and `last` ("The path"). A file of version 22 or earlier has none and opens as before. `minReader` stays 18: a build of 1.6 to 1.17 opens a file of version 23 read-only, keeping a place with that door whole as an unknown one, written back as it came (checked with the music-core of 1.17, `Golden/README.md`). Builds 1.18 and 1.19 write version 23.

**Version 24 (2026-12-16, [0042](architecture/adr/0042-recording-segments-and-sound.md), the brief of version 2.0, 4.13.10; version 2.0):** keeps the layout of version 16 and adds, to a recording's entry of `originals`, the segments and marks the musician saved on it (`segments`) and how it sounds (`sound`: speed, a pause between laps, pitch), "A recording's segments and sound". A file of version 23 or earlier has neither and opens as before. `minReader` stays 18: a build of 1.6 to 1.19 opens a file of version 24 read-only, keeping both as unknown fields of the entry, written back as they came (checked with the music-core of 1.19, `Golden/README.md`). Builds since version 2.0 write version 24.

**Version 25 (2026-12-22, [0043](architecture/adr/0043-own-phrases.md), the brief of version 2.0, 4.3 and rule 4 of 7.1; version 2.0):** keeps the layout of version 16 and replaces `workspace.phrases`: it holds the musician's own phrases and their parts ("Phrases"), not changes to phrases the app found, which are gone with the phrase anchors. A file of version 24 or earlier is converted ("From version 24 (and earlier) to 25") and what it held is kept in `phrases.before25`. `minReader` is 25: `phrases` means something else now, so a build of 1.6 to 1.23 refuses a file of version 25 as one of a later version ("Older builds"). Amended in place on 2026-12-22, before any build or tag wrote version 25 (Andrei's answers of 22 December on PR 4): `phrases.toEnd` tells a last phrase that runs to the piece's end from a piece unmarked after the last boundary, and the iPad keeps a copy of each earlier file before 2.0 first saves it ("The copy of a file from before 2.0"). Builds since version 2.0 write version 25. Added in place on 2026-12-22, still before any build or tag wrote version 25 ([0044](architecture/adr/0044-place-labels.md), PR 7): `workspace.labels`, the musician's labels on places ("Labels"), left out while there are none.

**Version 26 (2026-12-23, [0046](architecture/adr/0046-own-reading.md), the brief of version 2.0, 4.6.4, 4.7.8 and 4.7.17; version 2.0):** keeps version 25 as it is and adds `workspace.ownReading`, the chords, keys and sections the musician set ("The musician's reading"), left out while there are none. `minReader` stays 25: a build that reads version 25 keeps the field whole and never saves the file ("Older builds").

**Version 27 (2026-12-25, [0047](architecture/adr/0047-kept-lines-and-pages.md), Andrei's answers of 2026-12-25; build 1.28):** keeps version 26 as it is and adds, to a Notes entry, `layout`: which lines the musician reads the notes on, the lines and pages written down for each choice, and how wide the bars are ("The lines and pages"), left out while nothing is written down. `minReader` stays 25: a build that reads version 25 keeps the field whole and never saves the file ("Older builds"). The iPad keeps a copy of each piece's file before it first writes it as version 27 ("The copies of earlier files").

**Version 28 (2026-12-30, [0048](architecture/adr/0048-phrases-with-gaps-and-trials.md), the plan agreed on 2026-12-29; read since build 1.31, written since build 1.32):** keeps version 27 as it is, with three changes in the workspace: the musician's phrases say where each starts and ends, so music may lie between them (`phrases.spans` in the place of `ends`); a resume point keeps the exact tempo (`tempoShare` in the place of `tempoPercent`); and a draft's trial may stand in its place in the piece (`tries`). `minReader` is 28: a build before 1.31 refuses the file as one of a later version. Build 1.31 writes version 27 and opens a file of version 28 read-only ("Version 28"). The iPad keeps a copy of each piece's file before it first writes it as version 28 ("The copies of earlier files").

**Version 29 (2027-01-01, [0051](architecture/adr/0051-packages.md) section 6, the names of drafts in every language):** keeps version 28 as it is and adds two things, each left out while there is none: `workspace.received`, what other musicians marked on the piece, and `given` of a draft, what the app named it by ("Version 29"). Only a piece that holds one of them is a file of version 29; any other stays one of version 28, and a piece whose last layer is taken away is one again. `minReader` stays 28: a build of 1.32 to 1.39 keeps both whole and never saves the file ("Older builds").

The project file is what a player keeps of a piece. Since version 16 ([0030](architecture/adr/0030-originals-notes-piece.md), version 0.6) it is laid out in three layers: the piece's **originals** (files as they are, never changed), the **notes** made from them (each with its provenance, corrections and Check flags) and the **workspace** (which notes are the working notes, and everything the player made on them). It is written and read by `MotiffLab.MusicCore.Projects.ProjectFile`, by hand, so the same project gives the same bytes. The web app saves it in IndexedDB and, when the player turns saving online on, sends it to the API ([0014](architecture/adr/0014-hosted-scan-server.md)); the iPad app reads and writes the same file through the facade. A file of any earlier version opens and is converted on reading; the rules are at the end ("Opening an older file").

Ticks are integers at 480 per quarter ([0002](architecture/adr/0002-canonical-time.md)). A span is `onset` and `duration` in ticks. Times are ISO 8601 with offset. Enum values in the file are the C# names (`Carmine`, `PianoRoll`) unless a section says lower case; the facade answers them in lower camel case.

## The document

```jsonc
{
  "format": "motiff-lab-project",
  "version": 18,
  "minReader": 18,                 // the oldest version that may read the file (version 18)
  "id": "p_…",                    // the project's id
  "formerIds": [ "p_0003" ],       // optional (version 18): the ids the project had before it was re-keyed, oldest first
  "fileName": "minuet.musicxml",   // the piece's file name: how the working notes' music is read (by its extension), and its title when nothing else names it
  "createdAt": "…", "lastOpened": "…",
  "originals": [ … ],              // every original of the piece, and the tombstones of removed ones
  "notes": [ … ],                  // every Notes of the piece: the working notes, other Notes and the ones compared with them
  "workspace": { … }               // the working notes and the player's work
}
```

Each layer is an object or array of objects; a reader that meets a field it does not know at the top level, in the workspace, in a Notes, in an original, in a provenance and (version 18) in a motif, a variation, an idea, a bookmark, a bookmark category, a resume point, a draft and the settings keeps it and writes it back unchanged after the fields it knows (0026 S6). Unknown fields elsewhere are still dropped on writing, except inside an entity kept whole as unknown ("Unknown values").

### Files of a later version (`minReader`)

A file of version 18 or later carries `minReader`, a whole number from 1. A file whose `minReader` is above this build's version (even one of version 18), or of a later version without `minReader`, is refused; for a file of a later version the bound is the newest version this build was taught to read (`ProjectFile.Readable`, 28 since build 1.31 and 29 since 1.40, which today's builds also write). It is refused with "This project was saved by a newer version of Motiff Lab" before any other field is read (#315, criterion 4). A file of version 18 or later without `minReader`, or with one that is not a whole number of 1 or more, is damaged. A file of a later version whose `minReader` this build meets is read as this layout (one of version 28 as "Version 28" says), every unknown field, setting and operation kept, and opens **read-only** (`Project.Newer`, `Project.IsReadOnly`): it is shown and played, and written again as it came, its `version` and `minReader` the larger of its own and this build's, but never saved (`ProjectFile.Save` refuses it, and so does every facade call that answers the file, with the error `readOnly`); since build 1.31 every call that would change the musician's work in it answers `readOnly` too, before anything changes (`Facade/LaterBuildsPiece`). The iPad says so in one line under the bar of every view of the piece. #315 criterion 3 (a later version alone opens read-only) conflicts with criterion 4; this build follows 4.

### Ids (`id`, `formerIds`)

A project's id is `p_` and 32 lowercase hex digits (0026 S3), a new GUID for a new project. Every entity the player makes in it gets an id of its prefix and 32 random hex digits too (`o_`, `r_`, `b_`, `pb_`, `c_`, `n_` for a margin note, `h_`, `m_`, `v_`, `d_`, `pl_`, `g_` for a group of steps, `n_` for Notes, `perf_` for a version compared, and an original's stem and `_` for every original but the first PDF, `src_rec_…`), from the `IdSource` the app gives music-core (#317), so two devices working offline never make the same one; ids are only compared whole, and the numbered ids of earlier builds (`o_0003`, `n_2`, `perf_1`, `src_pdf_2`) stay valid (V1) and are not re-keyed: each was made on one device before the piece went anywhere else, so every copy means the same thing by it. Ids that must come out the same on every read stay fixed or numbered: the first Notes (`n_1`), the first PDF (`src_pdf`, the piece's PDF), a variation kept hidden, a carried note.

An id that is `p_` and digits alone (`p_0003`, made by a counter in each run by earlier builds, V8) is re-keyed when the app opens the file naming its projects saved online (`open`'s "onlineIds"; the iPad does not send it yet), unless the project is among them (the 1.6 plan's decision 9: the sync re-keys those): the new id is `p_` and the first 32 hex digits of the SHA-256 of `{old id}|{createdAt}|{fingerprint}` in UTF-8, `createdAt` as the file writes it and the fingerprint the SHA-256 (64 lowercase hex digits) of the working notes' music, else of the PDF, else the one the PDF's description keeps, else of no bytes (`ProjectIds.Rekeyed`, 0026 C4; the golden `v18-rekeyed.motiff.json`). The old id goes last into `formerIds`, so whatever names the piece by it can follow it. One file re-keyed on two devices gets one id; two pieces that carried one numbered id get two; a re-keyed id is not re-keyed again. `formerIds` is written only when there is one, is a list of distinct texts that are not blank, else the file is damaged, and the project's own id in it is dropped; in the sync it is bookkeeping.

## Originals (`originals`)

Every original of the piece, in order: the first PDF (`src_pdf`), the file the notes were imported from (`src_file`), then the others in the order they were added; the tombstones of removed originals after them. Only descriptions go online; the bytes stay on the devices (version 0.3, local-first; Andrei 2026-11-11 21:20 UTC, amending 0026 C3).

```jsonc
"originals": [
  { "id": "src_pdf",                       // stable within the piece: "src_pdf", "src_file", a version's id for its recording or MIDI file, "src_book", "src_sound", …
    "kind": "pdf" | "images" | "audio" | "midi" | "musicxml",
    "name": "…",                           // optional: the player's name for it
    "fileName": "Nocturne.pdf",
    "folder": "Шопен/Ноктюрны",            // optional: where the file was inside the folder the player imported
    "sha256": "<64 lower-case hex digits>",  // optional: the fingerprint of the bytes as picked; the original's version
    "bytes": 123456,                       // optional
    "pages": 3,                            // optional: a PDF's or photos' pages
    "durationMs": 61000,                   // optional: a recording's length
    "addedAt": "…",
    "kept": "file" | "device" | "link",
    "held": [ { "device": "ipad" | "web", "at": "…" } ],   // optional: the devices that hold the bytes, each writing only its own mark
    "data": "<base64>",                    // only an original kept "file" whose bytes are not a Notes' music: the bytes, byte for byte
    "marks": { "ink": [ … ], "bookmarks": [ … ] },   // only a PDF or photos with the player's marks on its pages
    "removed": { "at": "…" },              // only a tombstone: the player removed the original
    "segments": [ … ],                     // only a recording (version 24): its saved segments and marks, see below
    "sound": { … } }                       // only a recording (version 24): how it sounds, where not as recorded
]
```

- **`kept`**: `file`, the bytes are in this project file on the device and never online: a PDF's in `data`, an imported MIDI or MusicXML file's as the `music` of the Notes imported from it (so they are not kept twice); `device`, beside the project file on the device only (a recording's sound); `link` (version 0.5, «Импорт папки»), in the player's own folder (a folder on the computer, Files on the iPad, a cloud folder synced there), read in place. **The player's file is never changed**, renamed, moved or deleted, its properties never written and no folder made (Andrei, 2026-11-12); the bytes of a linked original are never written into the file, and neither is its page map then. The 50 MB limit of a PDF kept in the file does not apply to a linked one.
- **`sha256`** is the original's version: other bytes are always another original. A picked file is linked again to the original with its fingerprint (`Project.RelinkDocument`, «Привязать»); any other file is refused. A device that has the bytes works out a missing fingerprint once (`Project.Fingerprinted`).
- **`held`** is bookkeeping that only its own device writes: a pull takes this device's mark from its own copy and every other device's from the online copy. The iPad marks the PDF it keeps when it sends the copy online (`project.online`).
- **`folder`**: each name between the `/` is non-empty and not `.` or `..`, with no `\`; anything else is damage. A fresh look at the folder finds each file at its place and links again the ones moved or renamed (`LibraryRelink`).
- **`data`** of a PDF or photos must start with `%PDF-`; of another original (a second PDF, a MIDI or MusicXML file added without being imported, version 0.6) it is any bytes, never empty. Only the first PDF is in memory as `Project.Document`; the others' bytes are `Project.Sources.Data`. No `data` goes online: the online copy (`Project.ForOnline`) leaves it out and the page map with it (see "The PDF online"), and a pull keeps this device's bytes.
- **`marks`**: the player's marks on the PDF's pages ([0023](architecture/adr/0023-pdf-pieces.md)), apart from the marks on the notes, so the PDF view and the Notes view each keep their own: `ink` holds strokes in the shape of `workspace.marks.ink`, except that `bar` is the number of the page the stroke starts on (from 1), `u` its place across the page (0 to 1) and `v` its distance below the page's top edge in the page's own spaces (a hundred and twentieth of its width); `bookmarks` holds `{ "id": "pb_0001", "page": 3, "name"?: "Coda", "createdAt" }`, at most one per page, in page order. Left out when there are none. Every PDF or photos original carries its own marks (`Project.PageMarksOf`; `src_pdf`'s are `Project.DocumentMarks`), so a second PDF takes the pen apart from the first; a pull never clears the marks of an original the online copy does not describe.
- **`removed`**: a tombstone. The bytes left this device (a linked file was only unlinked), the description and the page marks stay, and a recording's segments and sound (version 24), so the Notes made from it keep their provenance and the state "removed", and adding the same file again (the same `sha256`) revives the original with its marks, or its segments and sound. A tombstone has no `data` and no `held`.
- An unknown `kind`, `kept` or `device` keeps the description whole as an unknown entity (S6).

**A piece with no notes** is a piece when it has a live PDF original (in the file, linked in a folder or on another device): the library lists it (`project.summary`), and the facade's `open` answers `originalAway` until the file is here (`Project.RelinkDocument`, by fingerprint). Since version 17 (version 1.1, finding 29; Andrei, 2026-11-19) it is a piece too when it has a live recording original: a recording added as it is, free, on the device (`Project.CreateRecording`: the original `src_rec`, kind `audio`, kept `device`, held by the device that added it, with its `durationMs`, `sha256` and `bytes` when known; the piece's `fileName` is the recording's name with `.mid`, so its title is the recording's name and stays when its notes are heard). It has no notes until the player recognises the recording («Распознать · Pro»), and the notes heard become its working notes. A file with no Notes and neither a live PDF nor a live recording original is damaged, and so is a file of version 16 or earlier with no Notes and no PDF original, recording or not: the builds that wrote one knew no such piece.

### The PDF online

Since version 0.5 (Andrei, 2026-11-12, 17:45 UTC, amending 0026 C3) a piece that is only a PDF syncs too, without the PDF: its online copy (`Project.ForOnline`) is the piece without `data` and without the working notes' page map, with every original described (the PDF with its `sha256`, worked out then if the file had none, its `kept`, `folder` and `held`) and the page marks. A device without the PDF keeps the copy as it comes and opens it once the same file is linked there. The device that has the PDF keeps it, and its page map, when the online copy comes back (`ProjectSync.Pulled`). Page marks are written only by a device that has the PDF (`Project.WritesDocumentMarks`), the iPad when both have it, so two iPads with the PDF both write them; a pull gives every device the online copy's, except that an online copy with no marks never clears a device's marks, and when both copies changed they merge by kind, three-way against `base` and a union without it (`ProjectMerge`, see "Sync" below; v1.6 r-3: a pull kept the writer's own and dropped another iPad's). The web shows such marks read only.

### A recording's segments and sound (`segments`, `sound`, version 24)

What the musician made on a recording ([0042](architecture/adr/0042-recording-segments-and-sound.md); `Projects.RecordingWork`, `File/RecordingCodec`), in the recording's own entry (kind `audio`), live or removed, after every other field this build knows:

```jsonc
"segments": [
  { "id": "sg_…",                          // unique within the recording
    "name": "Bridge",                      // optional: the musician's name, trimmed, at most 80 characters
    "startMs": 42000,                      // whole milliseconds of the recording, 0 or later
    "endMs": 58500,                        // optional, after startMs; without it the entry is a mark at a point
    "createdAt": "…" }
],
"sound": { "speedPercent": 70,             // 25 to 150, the pitch unchanged; each setting only when not as recorded (100)
           "pauseMs": 2000,                // 0 to 3000: the pause between laps of a segment (0)
           "semitones": -2,                // -12 to 12 (0)
           "cents": 15 }                   // -50 to 50 (0)
```

- **One list** for segments and marks, in time order: by `startMs`, then by where it ends (a mark before a segment from the same point), then by `id`. `segments` is left out when there are none, `sound` when every setting is as recorded; an absent setting is as recorded. The limits are `RecordingSound`'s and `RecordingSegment`'s and nowhere else.
- **Never `marks`**: builds 1.6 to 1.19 read `marks` of an original as the marks on a PDF's pages, so a recording's entry has no field of that name.
- **Damage**: a segment with no `id`, two with one `id`, a `startMs` before 0 or no whole number, an `endMs` not after its `startMs`, a `name` that is no text, no `createdAt`; `segments` that is no list; a `sound` that is no object or holds a value that is no whole number. A sound value outside its limits is not damage: it reads as the nearest limit.
- **The recording's length** (`durationMs`) holds a segment only when it is made or changed (`0 ≤ startMs < endMs ≤ durationMs` while the length is known). The reader does not check it: two devices' copies merged may hold a segment past the length one of them knew, and the file still opens.
- **On an original that is no recording** this build reads neither field: they are kept as unknown fields of the entry and written back (S6).
- **A file of a later version** (read-only) keeps both fields as they came and writes them back unchanged, whatever is in them; what this build cannot read of them it leaves out of what it shows (an entry of another shape, a sound that is no object).
- **Removed and revived** with the recording: a tombstone keeps both, and the same file added again brings them back.

## Notes (`notes`)

Every Notes of the piece: the working notes first, then the other Notes (read again from a PDF, or the working notes until other Notes were made the working ones) in the order they were added, then the ones compared with them (the versions of [0022](architecture/adr/0022-score-and-performance.md)) in the order they were added. A Notes keeps its own music, so it stays valid when its original is removed.

```jsonc
"notes": [
  { "id": "n_1",                             // stable within the piece; a compared Notes keeps its version id ("perf_1")
    "provenance": { … },                     // where the notes came from (below)
    "music": "<base64>",                     // the notes as made: the working notes' MusicXML or MIDI, read by the piece's "fileName"
    "edits": [ … ],                          // the working notes: their corrections ("Note corrections")
    "check": [ … ] | null,                   // the working notes: their Check flags ("Check")
    "scan": { "confirmedBars": [3, 7], "pages": [ … ], "unread": [4], "read": [2], "marks": [ … ] },  // notes recognised from a PDF or photos
    "transcription": { "bars": { … } | null, "seams": [ … ], "sentFromMs": 754000 },   // notes heard in a recording
    "pageMap": { "original": "src_pdf", "starts": [0, 15360, 29760] },    // where each page of a PDF starts in these notes
    "frameReference"?: { … }, "frameEntered"?: { … },                      // notes heard in a recording: their frame (version 20)
    "layout"?: { … } },                      // the lines and pages the notes stand on (version 27)
  { "id": "n_2", "name": "homr 0.8",          // other Notes: name optional
    "fileName": "Nocturne.musicxml",         // what their music is read by, as the piece's fileName for the working notes
    "provenance": { … }, "music": "<base64>", "edits": [ … ], "check": [ … ] | null, "scan": { … }, "pageMap": { … }, "layout"?: { … },
    "marks": { … } },                        // optional: the marks on the score drawn while they were working, as workspace.marks
  { "id": "perf_1", "name": "Live at the National Gallery",
    "provenance": { … },
    "music": "<base64>",                     // a compared Notes: MIDI
    "performance": { … } }                   // how it is compared with the working notes ("Compared notes")
]
```

- **The working notes** are the Notes `workspace.working` names; they carry `edits` and `check`, and never `performance`. A piece with no notes yet (a PDF to read as it is) has no working notes and an empty `notes`.
- **`music`**: the working notes' bytes are read by the piece's `fileName`, as before: MusicXML (`.musicxml`, `.xml`, `.mxl`) or MIDI (`.mid`, `.midi`); a scan's notes are its MusicXML, a transcription's the engine's MIDI. A compared Notes' music is MIDI: the engine's MIDI, the player's MIDI file as it was, or a score written out as MIDI. The imported file of a piece imported from a file is the working notes' music byte for byte, so its original (`src_file`, kept `file`) has no `data` of its own.
- **`scan`** (with `"op": "pdfRecognition"`): the bars the player checked and said look right (`confirmedBars`), and the raw numbers of the scan server's report on each page (`pages`, version 0.4): `{ "page", "rotation", "sharpness", "contrast", "staves", "noteheads", "barLines", "spacePx", "measures" }`, never the music. A page's quality (good, weak, poor) is worked out from them on every read (`PageReport.Quality`), so the thresholds change without a migration; a field a report lacks reads as 0; `page` is the page's place in the notes, from 1. On open the bars of a weak page are less sure (0.5) and those of a poor page flagged `PageQuality`. `pages` is left out when there are no reports. `unread` (version 18) are the PDF pages, from 1, no engine read when the notes were put together, and `read` the ones of them put in since (`scan.insert` with `pdfPage`); both are distinct and sorted, never share a page, and are left out while `unread` is empty, so the iPad can offer the pages still to read after the scan queue is gone (`check` answers `unreadPages`, `readPages`). `marks` (version 18, «Как напечатано» step 3) are the player's marks «что не так», what the page prints where the reading went wrong, by bar, then kind, then staff: `{ "kind", "bar", "last", "staff", "value" }`, `kind` one of `meter` (`value` "5/4", from `bar` on to the next meter mark, `last` = `bar`), `key` (`value` the sharps or flats, "-7" to "7", likewise from `bar` on), `clef` (`staff` from 1, `value` "treble" or "bass"), `octave` (`staff`, `value` "8va" or "8vb"), `triplets` (`value` "yes" or "no"), `hands` and `badlyRead` (no `value`); `staff` only on a clef or octave mark. They change no note: the next reading of the same pages (`sources.notes.recognise`) puts them in and the new Notes keep them, on the bars their music moved to (`ReadingMarks`). Over bars, a mark of a kind and staff joins those of the same value it overlaps and takes its bars from those of another value, so each bar takes it once. The bars of a mark carried to notes read again are those of the new notes. A mark of a kind this build does not know whose kind is a name (a later build's) is kept as written and written back (S6); a kind that is no name, a known kind with a value it cannot say, or such a mark where the reader keeps no unknown values (other Notes: kept whole as an unknown entry; a file before version 16) is damage. Left out when there are none; files without it read as before.
- **`transcription`** (with `"op": "audioRecognition"`): the bars and tempo worked out for the notes heard ([0016](architecture/adr/0016-bars-for-transcribed-notes.md)), `null` to keep the engine's 120 BPM and 4/4: `{ "origin", "sixteenthMicroseconds", "signature", "barStarts", "stepsPerBeat", "beats", "meters"? }`. `meters` (version 0.5) says where the bars change signature: each change is at one of `barStarts` after the first (`at`, in 16ths from the origin), after the one before, with bars of whole 16ths, and may name a signature the grid's search does not offer, such as `7/8`; any other change is damage. `seams` (when a long recording went in parts): where each part after the first takes over, in milliseconds from the start of the stretch sent, ascending; the Check layer flags the bars on either side (`PartSeam`); left out for one part. `sentFromMs` (version 0.5): where, in the recording file, the stretch sent started, 0 or more; the workspace's `partOf.ms` counts from it, so another device that has the file (the same `sha256`) finds the piece's sound there; left out when not kept.
- **`frameReference`** (version 20, [0037](architecture/adr/0037-recording-notes-by-the-pieces-notes.md)), beside `transcription` and after the other fields, where a build of 1.6 or 1.7 keeps the fields it does not know of a Notes entry and writes them back: when the transcription's `bars` were taken from the piece's Notes, where from, kept rather than worked out again on opening (0037, section 4), so a better algorithm later moves no note written and removing those Notes leaves the bars as they are: `{ "notes": "n_1", "sha256"?, "name", "anchors": [[tick of the Notes, microseconds of the stretch heard], …] in the order played, "numbers": [each written bar's number in the Notes: a number, [number, inserted] for «12а», null outside the Notes], "matched": percent, "transposed"? (semitones, left out at 0), "barsEntered"? (true when the player's metre or pickup laid the bars), "keys"? ([{"at", "fifths", "mode"?}]), "places"? (each written bar's rhythm in the Notes, `{"beat", "shift", "offsets", "shortest"}` in ticks, null for a bar with none), "overtones"? (the ids of the notes written grey) }`; `notes` is left out for a frame from Notes outside the piece, `sha256` when their original has none. Without `transcription.bars`, or on Notes not heard in a recording, it is damage. **`frameEntered`** (version 20, 0037 case 2), after it: what the player entered for the recording, each left out when not: `{ "signature": "3/4" (one a grid offers), "quarterNotesPerMinute": 1 or more, "pickup": 16ths, 0 or more }`, damage otherwise and on Notes not heard in a recording; it comes before the Notes and the guess when the bars are written again (`sources.notes.frame`).
- **`pageMap`**: the rough link the PDF and Notes views switch by: where each page of `original` starts in these notes, in ticks, page 1 at 0, each page after the one before. A page starts at the first bar the scan server marked with `<print new-page="yes"/>`, or, without such marks, the bars are shared evenly between the pages. With `"project": "p_…"` the PDF is in another piece: notes read from a PDF piece into a project of their own between 2026-11-05 and 2026-11-07 (0023); no build writes such notes any more. Without `project`, the original must be this piece's PDF and the map is written only while the PDF's bytes are here.
- **Other Notes** (version 0.6) carry everything the working notes do, and `fileName`, so they can be made the working notes with nothing lost (`NotesOperations.MakeWorking`, «Сделать рабочими»; Andrei, 2026-11-14, amending 0030 section 1). Made working, the piece keeps its own `fileName` with the extension of theirs, and the working notes until then become other Notes under their id with the piece's `fileName`. Motifs, their variations and kept variations made on the notes until then wait with them: a motif and an idea name them (`notes`), they stay in the file and are left out on opening until those notes are working again. The marks on the score (`workspace.marks`) stay with the notes they were drawn on: the notes until then take them as their `marks`, and the Notes made working bring theirs (sources sheet, 2026-11-14). Phrases, bookmarks (a title still by their bars retitled), resume points, ideas without a variation and the versions compared (anchors, `dismissed`, their Check flags) stay with the piece and follow the music into the new working notes by bars (v1.5 c-11b, `FollowedWork`: a place in a bar with no match is kept where the music before it went); the file's fields do not change. Refused while bars are taken from versions or an assembly is applied.
- An entry with `edits` or `check` and no `fileName` that is not the working notes, or one that is neither the working notes nor other Notes nor has `performance`, comes from a later build: it is kept whole as an unknown entity and written back where it stood.

### The lines and pages (`layout`, version 27)

The lines and pages a Notes stands on ([0047](architecture/adr/0047-kept-lines-and-pages.md); `Projects.PieceLayout`), so that neither a later build nor another engine of the notes moves a bar to another line. Of the working notes and of other Notes alike; it stays with them when others are made the working ones.

```jsonc
"layout": {
  "choice": "bars",                  // «Тактов в строке»: usual («Обычно»), source («Как в PDF», the file's own lines), now («Как сейчас»), bars
  "barsInLine": 4,                   // with "bars" alone: 1 to 16
  "spacing": "dense",                // optional: even («Ровные») or dense («Плотные»); left out while the musician has not chosen it for the piece
  "linesUnread": true,               // optional: the PDF, scan or photo was read and did not tell its lines
  "kept": [                          // the lines written down, one entry for a choice at most, in the order above
    { "for": "source",
      "from": "pdf",                 // for "source" alone: pdf, scan or musicXml
      "lines": [0, 9600, 19200],     // where each line begins, in ticks; the first at 0, each after the one before
      "pages": [0, 19200],           // where each page begins: each the beginning of a line; left out until they are told
      "size": { "staff": 7.03, "line": 189.82 } }   // optional: the height of a staff and the length of a line on that paper, in mm
  ]
}
```

- **By tick, never by a bar's number:** a bar's number may change with a later engine, the music does not. A line that begins inside a bar (the bar was counted otherwise when it was written) begins with the next bar: the bar stays whole on the line where it began.
- **Bars by number** (version 27): where the file names a bar by its number, it is the number on the paper: a bar printed longer than its time signature is one bar. Builds before 1.28 counted such a bar as two or three; a file of an earlier version is renumbered as it is read, its strokes on a part of such a bar kept against the whole one (`Projects/File/Legacy/BarsBefore27`).
- **Written once:** the lines of a choice are never written again, only their pages when they were not told yet. The lines of `bars` are counted again when the number changes. When the bars of a recording's notes are written again (`sources.notes.frame`), its lines are taken out and the choice stays; two copies of the piece whose bars differ do not take each other's lines.
- **`now`** exists only for notes an earlier build read from a PDF or a scan: they open on the lines that build showed, which the app writes down on the first opening.
- **A page put in** ("`scan.insert`") stands on its own lines and moves those after it on; **a part** of a collection takes the lines of its stretch.
- A choice, a spacing or a kind of source this build does not know makes the file damaged, except in a later version's file, whose `layout` is then kept whole and written back as it came.

### Provenance

One shape for every Notes ([0030](architecture/adr/0030-originals-notes-piece.md), section 2), and for a kept variation ("Ideas"):

```jsonc
"provenance": {
  "op": "pdfRecognition",            // pdfRecognition (a PDF or photos read by a scan engine), audioRecognition (a recording heard),
                                     // import (a MIDI or MusicXML file), manual, assembly, split, or a later build's own name
  "from": [ { "original": "src_pdf",     // an id in this piece's originals (or, with "project", another piece's)
              "sha256": "…",             // optional: the original's fingerprint when the notes were made from it
              "pages": [1, 2],           // optional: the pages used, from 1, both ends included
              "ms": [0, 245000],         // optional: the stretch of a recording used, in milliseconds, from < to
              "project": "p_…" } ],      // optional: the original is another piece's
  "inputs": ["n_1", "perf_2"],       // optional: the Notes these were made from (assembly, split)
  "engine": "homr 0.7.0",            // optional: the algorithm and its version as it reported them; required for pdfRecognition and audioRecognition
  "params": { … },                   // optional: what changes the result; kept as it is
  "at": "2026-11-13T12:29:00Z"       // optional: when
}
```

- `op` is a name (ASCII letters and digits, starting with a letter). An `op` this build does not know is kept with everything in its provenance and written back unchanged; the Notes then open as notes of their own, as an import's do. A later build's assistant variations and notes use `"op": "assistant"` with `request` and `model` in `params` (research 4.6), with no change to the format.
- `from` is empty when the original is not known (notes read before version 0.3, or from photos not kept). Its first entry is the original the notes were made from, as the facade names it.
- `from[].sha256` is what makes "file changed" visible: an original whose fingerprint is not the one its Notes were made from (the player's file in the folder was edited, or a PDF was replaced before version 16).
- `pages` or `ms` on the original a part of a collection was made from repeats the workspace's `partOf` (below); a stretch whose end is not known (a recording sent from `sentFromMs` on) has no `ms`.
- The states the apps show — here, on another device, file changed, removed — are worked out on every open from `from`, the originals and this device, never stored (0030, section 3).

## The workspace (`workspace`)

The working notes and everything the player made on them, in their ticks.

```jsonc
"workspace": {
  "working": "n_1",                 // the working notes, an id in "notes"; left out for a piece with no notes yet
  "metadata": { "title": "…", "composer": "…", "tags": ["…"] },   // optional: only what the player set in the library ("playlists" read only, before version 1.7)
  "partOf": { "original": "src_book", "pages": [6, 11] },   // optional: only a piece made from a collection; or "ms": [from, to]
  "editsOff": true,                 // optional: only while the player has turned the corrections off
  "tempo": { "quarterNotesPerMinute": 92 },   // optional: only once the player set the piece's tempo
  "largerNotes": 7,                 // optional (version 19), only read since 1.28: the notes' former size, 1 to 10; left out at 0
  "motifs": [ … ],                  // the working selection first; a motif made on other Notes than the working ones names them ("notes": "n_1")
  "variations": [ … ],              // chains of steps on a motif; an optional "key" { "fifths", "mode" } the steps read
  "observations": [ … ],            // ideas
  "phrases": { "spans": [ … ], "cuts": [ticks], … },   // the musician's own phrases and their parts (version 25, with a start and an end each since 28), see "Phrases"
  "marks": { … },
  "bookmarks": { … },
  "resumePoints": [ … ],
  "assembly": { … },                // absent while the piece has no assembly
  "drafts": [ … ],                  // the piece's drafts (version 17); absent while it has none
  "tries": [ … ],                   // the drafts' trials that stand in the piece (version 28), see "Version 28"; absent while there are none
  "received": [ … ],                // what other musicians marked (version 29), see "Version 29"; absent while there is nothing
  "settings": { … },
  "hiddenViews": ["src_pdf_2", "perf_1"],  // optional: the views hidden from the switch, only while the player hid one
  "path": [ { "onset": 960, "duration": 3840, "doors": ["listen", "howToPlay"], "last": "howToPlay", "at": "…" } ]   // optional (version 22): the places worked at
  "labels": [ { "onset": 960, "duration": 3840, "name": "трель", "at": "…", "sign": { "tick": 1920, "above": 250 } } ],   // optional (version 25; "sign" since build 1.32): the musician's labels on places
  "ownReading": { "chords": [ … ], "keys": [ … ], "sections": [ … ] }   // optional (version 26): the chords, keys and sections the musician set, see below
}
```

A save never loses a saved variation (#821): the facade writes the selection as the working motif (the first motif, which the piece opens on) and the chain shown under the id of the variation it was opened from, written over only its own earlier save; every other variation stays as it was. A chain that goes (another chip tried, the same passage chosen again, the variation left, a correction) leaves its saved copy as it was, and the next one is saved beside it; trying chips without a save in between adds no variation. Once the player chooses another passage or brings back an idea on one, a working motif that has variations saved stays as it was, with all of them, and the passage is saved beside it under a new id; the same passage again stays the working motif.

### Views hidden from the switch (`hiddenViews`)

The switch at the top of the score lists every view of the piece: each PDF original with the Notes read from it, each other Notes, and each recording with its sound as a Performance view (Andrei, 2026-11-14), and since version 17 each draft ("Drafts"), after them. The player can hide any of them from the switch in the Sources sheet, except the working notes. `hiddenViews` is the ids hidden, originals', Notes' or (version 17) drafts', distinct and in the order of their ids; a draft deleted leaves it; written only while one is hidden. An id this build does not know is kept, so a view a later build shows stays hidden; an id that names the working notes is kept and not applied while they are the working ones. A value that is not a list of distinct texts is damage. In the sync it is the player's data, as the rest of the workspace: the copy saved last says it.

### Title, composer, tags and playlists (`metadata`)

What the player wrote about the piece in the library (version 0.2; Andrei approved it on 2026-11-11): its title, its composer, their own tags and the playlists it is on. Each is the player's: nothing is copied into it from the source file. Every text is one line: runs of white space are one space and the ends are trimmed, so an empty text is none. Tags and playlists keep the player's order and are distinct whatever the letter case ("Exam" and "exam" are one tag, the first spelling kept). A playlist is its name: it exists while a piece is on it. Since version 1.7 the library's playlists are a file of their own ([playlists-file.md](playlists-file.md)), made once from these names; since item p-4 `playlists` is read only, never written. A field is written only when it is set, and `metadata` only when one is.

What a library card shows (`Project.Details`, the facade's `title`, `composer`, `tags` and `playlists`) is the player's value where there is one, else what the imported file says (a MusicXML score's `<work-title>`, else `<movement-title>`, else a title credit; its `<creator type="composer">`, else a composer credit), else for the title the file's name without its extensions. The file's values are read from the music on every summary and never written into `metadata`, so clearing the player's value shows the file's again. A scanned or transcribed piece and a PDF piece take no title or composer from their notes, but from a score whose notes were removed ("Removed notes").

### Pieces of a collection (`partOf`)

Where a piece made with «Пьесы в файле» (version 0.4) is in its collection: the collection's original, an id in this piece's own `originals`, and either `pages` (the pages the piece takes, from 1, both ends included) or `ms` (the stretch of the collection's recording, in milliseconds, from < to). Each piece is an ordinary project with its own notes and bytes; `partOf` is only the link. Exactly one of `pages` and `ms`; one with neither (another kind of place, from a later build) reads as none. `PieceParts` sets it on each part: pages for a PDF, photos or a scan with pages, `ms` for a recording heard (a recording that describes no original is then described as `src_book`, kind `audio`, held by no device), none for a score cut by bars without pages. It stays in the workspace, not in a provenance, because a part can be only a PDF, with no notes.

A piece cut by time from a concert heard (`PieceParts` with `FreshBars`, `HeardCut`) has bars and a tempo of its own, found from its stretch alone, its own Check flags and `partOf` with `ms`. Its own stretch of the sound, cut on the web, is described as `src_sound`, kind `audio`, kept `device`, `<title>.wav` with `bytes`, `durationMs` and `sha256` of the WAV, held by the device that cut it (`PieceParts.WithSound`). The pieces layer is bookmarks in the category with the reserved id `pieces` (`PieceLayer`).

### Corrections off (`editsOff`)

«Мои правки: вкл / выкл» (version 0.5): the piece opens with the working notes as made, their `edits` kept as they are. Written only when true; `false` reads as left out, any other value is damage. The facade opens a piece so when `open` asks for `"edits": "piece"`.

### The player's tempo (`tempo`)

The tempo the player set for the piece (version 0.5.4, #511 section 17), such as "♩ = 92" read from the printed notes when the scan could not read it: a whole number from 20 to 300; any other value is damage. It replaces the tempo at the start, whatever its source (notated, inferred from a recording, or the default assumed), and is the player's from then on: played, marked on the score as "♩ = 92" and named as the player's in the tempo control (`MotiffLab.MusicCore.Playback.PlayerTempo`). A tempo the notes state later on stays as stated; the tempos worked out from a recording follow it in proportion. Nothing the file imported changes: clearing it plays the piece as it states again. The playback tempo the player chooses while practising (25 % to 150 %) is not this field: it stays a whole percentage on each resume point (`tempoPercent`).

### Larger notes (`largerNotes`)

The size of the notes chosen for this piece before build 1.28 («Ноты крупнее», then «Размер нот»): a whole number from 1 to 10, each step 10 % larger notes than the A4 layout (`Projects.LargerNotes`: step 7 is 170 %, 10 is 200 %). Left out at 0. Since 1.28 the piece's `layout` says how large its notes are, and this step is only read, as `former` of the facade's `lines`: as the app lays the piece out for the first time it chooses the number of bars in a line nearest to those the step gave, and the step goes with that choice. It stays only while «Как сейчас» is one of the piece's choices, since those lines stood at that size, and the app says it anew with them once where 1.27 showed a page whole, whose lines were longer (`lines.set` "former"). Nothing else sets it any more. On reading, a whole number below 0 reads as 0 and one above 10 as 10; any other value (a fraction, `7.0` too, as for `tempo`, a text, `null`) is damage. In a file of a later version, opened read-only, the value is also kept as the file held it and written back unchanged, as its unknown fields are ("Unknown values"). In the sync it is bookkeeping, as `editsOff`: the copy saved last says it and it is never a conflict.

### The path (`path`, version 22; «Сам» version 23)

The path memory ([0040](architecture/adr/0040-path-memory.md), the 1.16 plan's item 4): for each place the player worked at, a span of the working notes of any length the player selected, the doors of the path passed there and the one passed last (`Projects.PathMemory`). A place is `onset` and `duration` (the same span is the same place, one entry), `doors` (each passed, once, in the order the shelf offers them, lower camel case: `listen` «Послушать», heard whole; `tryFirst` «Сам» (version 23), once the player opened the notes the door closed; `howToPlay` «Как сыграть»; `understand` «Понять»; `own` «Своё»; `next` «Дальше»), `last` (the door passed last, one of `doors`) and `at` (when). Only that a door was passed is kept, never how well: no score, grade or count. The name of a place is never kept: music-core names it by its role in the form each time it is shown (`path` in the facade). Places are in time order (onset, then length); at most 200, a step past that drops the place passed longest ago. Written only while there is one. On reading, two places on one span are one, their doors united and the later `at` saying `last`; a place with no door, a door twice, a `last` not among its doors or a span that is no span is damage; one with a door that is a name this build does not know is kept whole as unknown (type `PathDoor`, "Unknown values"). When other Notes become the working ones, or a page is put into the notes, the places move with their bars as bookmarks do and tell nothing (`FollowedWork`). A view only shown (other Notes, a version, a draft) keeps none: the facade refuses `path` and `path.step` there. In the sync the path is the player's data, merged place by place (below).

### Labels (`labels`, version 25)

The labels of приёмы ([0044](architecture/adr/0044-place-labels.md)): the musician's own words on places of the piece (`Projects.PlaceLabel`). An entry is a place, `onset` and `duration` in ticks of the working notes, a `name` and `at` (when it was set, the "O" format). A place may have several entries, one for each label; one label is on a place once. Two names are one label when they differ only by case or by ё and е; the name is kept as it was first written, trimmed, with runs of spaces as one. Entries are in time order (onset, then length, then `at`, then the name). Written only while there is one. On reading, two entries of one label on one place are one, the earlier `at` kept; an entry with a blank name, no `at` or a span that is no span is damage. When other Notes become the working ones, or a page is put into the notes, labels move with their bars as bookmarks do (`FollowedWork`). The library's catalogue of labels is not in any file: it is gathered from the pieces' files each time (`Projects.LabelCatalogue`). In the sync labels are the player's data, merged label by label (below).

`sign` (since build 1.32, optional, in place; #1434) is where the musician led the place's sign: over the note at `tick`, inside the place, its top `above` hundredths of a staff space over the top of the line. All entries of one place have the same one. Left out, the page places the sign; a place moved to other bars loses it, and one whose bars moved keeps it at the same note. Build 1.31 does not know it: it places the sign itself, and never saves the file, as it is of version 28. A `sign` without both whole numbers is damage.

### The musician's reading (`ownReading`, version 26)

What the musician says about the music where the app reads otherwise or says nothing ([0046](architecture/adr/0046-own-reading.md); `Analysis.OwnReading`). The app's reading is never in the file. Written only while something is set:

```jsonc
"ownReading": {
  "chords": [ { "onset": 8640, "duration": 720, "step": 2, "alter": 0, "quality": "Major", "at": "…" } ],   // E: step 0 (C) to 6 (B), alter -1 to 1, quality a ChordQuality
  "keys": [ { "from": 0, "fifths": 0, "mode": "Minor" } ],          // holds until the next one
  "sections": [ { "onset": 0, "duration": 16560, "name": "Тема",    // the name only when they gave one; two may bear one name
                  "home": { "notes": "n_…", "onset": 0, "duration": 18000 } } ],   // where it was set, only when on other Notes than the working ones
  "waiting": [ { "chord": { …, "home": { … } } } ] }                // or "key" or "section": not found in the working notes
```

Each list is in time order and, like the others, left out when empty. Chords do not lie over each other, nor do sections, and one key starts at a tick. On reading, a place that is no span, a root or `fifths` out of range, or a blank name is damage; a chord or a key of a kind a later build added is kept whole as unknown. When other Notes become the working ones, or a page is put in, the reading moves with its bars (`FollowedWork`, `FollowedReading`): a chord or a section lies over those of its bars the other notes have, a key holds from the first of them, and each keeps in `home` the Notes and the place it was set on (a key's `home` as far as it held). What is not found there, or has no room, is kept in `waiting` with its `home`, looked for again each time other Notes work, and is damage without one. With the Notes it was set on it lies there again and has no `home`. Deleting Notes takes what waits with them. A field a later build adds inside a chord, a key or a section is not kept; one beside the lists is.

## Sync

The online copy is the file without the bytes of originals (0026 C3, as amended), so the Stage 1 rule of `CLAUDE.md` holds. What each field is in the merge (0026 S8) is `ProjectSync.Fields`; a test fails for a field with none.

- **Originals** are the player's data: a pull unites both copies by fingerprint, else by id (a different original with an id the other copy uses gets the next free one, `src_a_2`); `held` marks as above. A tombstone wins over a live description of the same original (by fingerprint, else by id) unless that copy added or held it again after the removal (its `addedAt` or a `held` mark later than `removed.at`), which revives it; Notes made from it meanwhile on another device stay, in the state "removed".
- **Notes** merge by id (`ProjectSync.Resolve`): the copy kept takes the other Notes and versions only the other copy has, and the corrections of notes only the other copy corrected, in the working notes and in other Notes alike, while both are the same Notes with the same `music` (S9 and its source guard). The same note corrected on both copies is a conflict: the copy saved last keeps its corrections, the other's stay in the previous copy kept beside. With the copy both last agreed on (`base`, when the app keeps one, 0026 S5), Notes removed and corrections undone on one side since then go through; without it the merge is a union with no deletions (S4), so they come back. What an import brought (`scan.pages`, `transcription.bars.meters`, `transcription.sentFromMs`) is kept from this device when the online copy has none and the notes are the same (the same `music`).
- **A Notes' `layout`** (version 27, 0047) is bookkeeping, never a conflict (`PieceLayout.Merged`): the copy that changed it since `base` says it, else the copy saved last, and the lines only the other has written down come in. A copy a build before 27 saved online without it takes it back from this device while the notes are the same.
- **The workspace** is the player's data, except `editsOff`, `largerNotes` (version 19) and `lastOpened` (bookkeeping, the copy saved last says it) and `check` (derived).
- **Drafts** (version 17) merge by id, as Notes do: the copy kept takes the drafts only the other copy has; the same draft changed on both copies is a conflict, the copy saved last keeps its draft and the other's stays in the previous copy kept beside. With `base`, a draft removed on one side since then goes through; without it, it comes back. A guitar draft (version 21) both copies changed since `base` by «другая струна» alone, each on other notes, is not a conflict: its journal keeps both, the steps of the copy saved last under their numbers and the other's numbered on after them, each still a place the version lists for its note with the first copy's notes where they are (`GuitarDraft.Joined`); one note put on a string on both, a step no longer playable, or a step grouped as one of the other side's is a conflict as above. `MergeCheck` holds such a draft as kept when every field but `steps` and `next` is as the copy left it and each of its steps is in the journal kept under some number, every other step kept a `string` one.
- **The rest of the workspace merges entity by entity** (version 1.6, #322, `ProjectMerge`): motifs, variations, ideas, resume points, bookmarks and their categories, ink, margin notes and highlights by `id`, fingering by `noteId`, the names of phrases and parts by `at` (version 25); the boundaries of the parts and `hiddenViews` value by value; `settings` setting by setting; `metadata`, `tempo`, `assembly` and every field this build does not know (a later build's, S6) as whole values. An entity or value changed on one side only since `base` takes that side; one added on either side comes in; one removed on one side and unchanged on the other goes; removed on one side and changed on the other, the change stays. Changed differently on both (or added on both under one id), the copy saved last keeps its own and the merge records a conflict (`project.resolve` "conflicts": `{"in": "workspace.observations", "id": "o_…"}`; for a correction `"in": "notes.edits"` and the note's id; a Notes' `name`, `fileName` or `marks` changed on both, `"in": "notes.name"` and the Notes' id). `"id"` is null for a field merged whole (`{"in": "workspace.metadata", "id": null}`) and for every correction of the other copy when its notes are others (S9's source guard, `"in": "notes.edits"`). The other copy is kept beside whenever there is a conflict, and only then, since the merge holds every other change it made (nothing is lost, the lead's decision A, checked below). A field that is not the player's (`ProjectSync.Fields`: bookkeeping such as `working`, `editsOff` and `sessions`, what is derived, `partOf` and what else an import brought) is the copy saved last's and never a conflict. The originals of both copies are kept (by fingerprint, with their tombstones, as a pull unites them), so an original added on the copy that lost (a recording) stays. Which merge rule takes each of the player's fields is in `MergeRules`; a test fails for a field of the player's with none. An entry kept that names one that went (a variation its motif, an idea or a resume point its anchor, a bookmark its category) takes it back. Two anchors that come to share a span are made one, the smaller id kept ("Phrase anchors"). `lastOpened` is the later of the two, `version` and `minReader` the larger, `formerIds` both copies' ids. The working notes' marks «что не так» (`scan.marks`) merge by kind, bar and staff (the 1.6 plan's decision 16), while both copies are the same notes. The merge checks itself (0026 C5, #322 criterion 6, `MergeCheck`): the result must hold every change each copy made since `base` (all of each, without it) to the player's fields, by the rules above, except the conflicts recorded, and read back as a project file that still holds them. A merge that fails is not sent (the lead's decision B): the copy saved last is kept here with the other's Notes and corrections as above; the other copy is kept beside unless it adds nothing; "merged" is false and "upload" false. An app that sends its own copy rather than the one merged (`project.resolve` without "sendsFile", the iPad before c-17b) sends only when its copy was saved last, and then the online copy is kept beside unless it adds nothing, as before version 1.6; when it does not send, its own copy is kept beside unless it adds nothing to the online one, since the file it keeps is never sent and the next download writes over it. The marks on a PDF's pages (`originals[].marks`, version 0.4, written by every iPad that holds the PDF) merge by kind, a stroke by `id` and a bookmark by `page`, the online copy bringing its own. With `base` the merge is three-way, as for every entity: a stroke erased on one side and unchanged on the other stays erased, a mark added on either side comes in, and the same page bookmarked differently on both is a conflict. Without `base` it is a union by kind (S4), the same page on both a conflict. That is the trade-off without `base`: a mark erased on one iPad comes back from the other's copy, as an idea or a Notes removed does, rather than a mark only the other iPad made being lost; it can be erased again. A pull takes the online copy's marks unless the online copy has none (a build before 0.4 leaves them out), so a pull never clears this device's marks, even when the other iPad erased every one (v1.6 r-3: a pull kept this device's own and dropped another iPad's). A field this build does not know, in a Notes, an original or the workspace, is the player's and merges whole. Two copies of one project are those with one id, or one re-keyed from the other's (`formerIds`); the merged project keeps the online id (the 1.6 plan's decision 9).
- **The path** (version 22) merges place by place, by span (`PathMemory.Merged`), never a conflict: a place changed on one side only since `base` takes that side; one on a single side comes in, unless it is as `base` had it and the other side dropped it; changed on both, its doors are united and the later `at` says the last door. Without `base` it is a union. `MergeCheck` holds a place as kept when the place kept on its span has every door the copy passed there and an `at` no earlier.
- **Labels** (version 25, 0044) merge label by label, by place and name (`PlaceLabels.Merged`), never a conflict: a label one copy has comes in, unless `base` had it and the other side took it off; on both, the spelling of the copy kept and the earlier `at` hold. Without `base` it is a union. `MergeCheck` holds a label as kept when the one kept on its place has an `at` no later.
- **The musician's reading** (version 26, 0046) merges entity by entity (`OwnReadingMerge`): a chord and a section by its place, a key by `from`. One changed on one side only since `base` takes that side; one on a single side comes in, unless `base` had it and the other side took it away. Changed differently on both, or a chord or a section of the other copy that would lie over one kept, the copy saved last keeps its own and the merge records a conflict (`{"in": "workspace.ownReading.sections", "id": "<onset>|<duration>"}`; a key's id is its `from`), so the previous copy is kept beside. The same chord set on both is one, with no conflict. What waits merges value by value, as a set. A copy whose working notes are others has its reading placed in the working notes of the copy saved last first (`FollowedWork`).
- **The musician's phrases and the trials** (version 28, 0048) merge by the tick each starts at (`LaidMerge`): one changed on one side only since `base` takes that side; one on a single side comes in, unless `base` had it and the other side took it away. Changed differently on both, or one of the copy that lost that would lie over one kept, the copy saved last keeps its own and the merge records a conflict (`{"in": "workspace.phrases.spans", "id": "<onset>"}`, `"in": "workspace.tries"`), so the previous copy is kept beside. A phrase is compared and kept whole, with its name, its parts and their names: called or cut anew on one side, it is changed, so a removal on the other side does not take it away, and what is said of a phrase that did not stay is not put on the one kept over it. A name, a part or its name changed on one side while the phrase is on both merges by its own tick, as the workspace's entities above.
- **What other musicians marked** (`received`, version 29, 0051) merges layer by layer, by `id`, each as a whole: one that came on one iPad comes in, one taken away since `base` goes. The Notes a layer came for since `base` stay, or come back, when the other copy deleted them, and the marks on the pages of a PDF added on both follow it to the id the united originals know it by.
- **A recording's segments and sound** (version 24, 0042) are the player's data, merged in the recording's entry of both copies (matched by fingerprint, else by id): `segments` entry by entry, by `id`, as the workspace's entities above (a conflict is `{"in": "originals.segments", "id": "sg_…"}`); `sound` setting by setting, an absent `sound` standing for no setting changed, so a reset on one device and another setting changed on the other both hold (a conflict is `{"in": "originals.sound.speedPercent", "id": "src_rec"}`, the recording's id). The same recording added on two devices under two ids keeps both devices' work under the id the united originals know it by. A pull of a copy changed only online keeps the online copy's. A recording removed on one device is removed on both, and its tombstone keeps the work as that device had it. A recording both copies had removed and one added again comes back on both with the work its tombstone kept, and what that device changed or removed of it since holds against `base` (`SourcesMerge.WithTombstones`: the copy that still has the tombstone takes its work onto the revived recording before the merge compares the two).
- **A copy saved by a later build** (version 1.6, the plan's decision 14) is fetched and kept here read-only, with all it carries, and never sent: `project.online` refuses it, and `project.join` leaves it out. It is never merged with this device's copy, as a merged file no build sends would be written over by the next download: the online copy is kept here as a pull keeps it (read-only when it is the later build's, "readOnly": true); "merged" and "upload" are false. This device's own copy, when it holds what the later one lacks or no longer holds what the `base` of both did, **waits** ("waits": true, since build 1.31, [0048](architecture/adr/0048-phrases-with-gaps-and-trials.md)): the iPad keeps it with the `base` of both outside the library (`WaitingCopies`, one pair of files for each project in `sync-waiting/` beside its records), and on the first pass after the update, when the file here is one that build saves, merges the two by the rules above, the later copy as the online one. Until 1.31 it was kept beside as a second piece. A later build's copy here that meets an earlier one online still goes beside, read-only, never sent; one that meets a later build's online gives way to it, and waits unless it is the `base` of both (it is not this device's work, so where a copy waits already it goes). A different piece online under the same old id is kept beside when either is a later build's.
- **Removing a piece** on a device deletes its online copy (`project.sync` "deletedHere" → "deleteOnline", sent with the ETag last seen, `If-Match`), unless it changed online since (then it is fetched again). The first upload of a piece only creates it online (no `If-Match`): when the API has that id already it answers 412, a conflict to resolve, never a success (#321).

## Marks (`marks`)

Everything the player writes on the score, kept with the piece ([0018](architecture/adr/0018-redesign.md), prep item 1). The pencil layer and the project file share one shape for strokes, so the iPad app passes them through unchanged.

```jsonc
"marks": {
  "ink": [                      // strokes, in the pencil layer's shape (Scripts/score/pencil-marks.ts)
    { "id": "m…", "tool": "pen" | "highlighter",
      "colour": "graphite" | "carmine" | "blue" | "forest" | "ochre" | "violet" | "amber" | "pink",   // lower case here; the pen's first six, the marker's amber, blue, pink, forest
      "size": 0.16,             // thickness in staff spaces
      "bar": 1920,              // the tick where the bar the stroke starts in begins
      "u": 0.25, "v": -1,       // where it starts: share across the bar, staff spaces below the bar's top line
      "points": [dx, dy, pressure, …],   // the points after the first, three numbers each, in staff spaces
      "pressure": 0.5 }
  ],
  "notes": [                    // margin notes: text about a passage
    { "id": "n_0001", "onset": 0, "duration": 3840, "text": "…", "createdAt": "…" }
  ],
  "highlights": [               // a passage, and the notes in it, under the highlighter
    { "id": "h_0001", "onset": 0, "duration": 1920, "noteIds": ["…"], "colour": "Amber" }
  ],
  "fingering": [                // one finger per note
    { "noteId": "…", "finger": 3 }
  ]
}
```

A stroke's anchor is its bar's start tick, so marks follow the piece through a new layout, the as-written and as-played scores and the PDF. Notes, highlights and fingering anchor to a span or to note ids, which the importers keep stable.

A stroke begun in the margin of a line (version 0.4, same shape) is kept against the line's first bar with `u` below 0, or its last bar with `u` above 1. The apps draw such a stroke from that edge of whatever line its bar is on in the layout shown, so after another layout it stays in the margin rather than over a neighbouring bar's notes; a build before 0.4 draws it from its bar's edge, the same place while the bar is still at the line's edge. Music-core keeps every stroke an app hands in thinned (`InkThinning`: points within 0.02 staff spaces (0.05 before 1.29) of the line through the others, and within 0.1 of its pressure, are left out); a file is read with its points as written.

## Bookmarks (`bookmarks`)

The contents of the piece in the player's own order (prep item 2): four built-in categories, each with an ink of the design kit, and any number of the player's own.

```jsonc
"bookmarks": {
  "categories": [
    { "id": "practise",    "ink": "Carmine" },    // built-in: no name in the file; named in the app's language
    { "id": "performance", "ink": "Forest" },
    { "id": "structure",   "ink": "Graphite" },
    { "id": "teacher",     "ink": "Ochre" },
    { "id": "c_0001", "name": "Exam", "ink": "Forest" }   // the player's own: a name, any ink but amber
  ],
  "items": [                    // in the player's order; the app also sorts them by place
    { "id": "b_0001", "title": "Theme", "category": "structure",
      "onset": 0, "duration": 3840,
      "fromPhrase": true,       // made from a phrase; since 1.2 it stays put when a phrase boundary changes
      "createdAt": "…" }
  ]
}
```

Bookmarks may overlap. A bookmark keeps its span when the phrases change, one made from a phrase (`fromPhrase`) too (the phrases spec, version 1.2; until then it took the span of the phrase that contained its onset). Removing an own category moves its bookmarks to Practise; built-in categories cannot be removed or renamed.

## Resume points (`resumePoints`)

Where the player can come back to (prep item 3). One is made when a piece is opened and brought up to date as the player works; the player can name any number of them. There is no intent and no "end": a resume point is a place, not a session.

```jsonc
"resumePoints": [
  { "id": "r_0001", "name": "Coda",         // name optional
    "at": 7680,                              // the cursor's tick, in the passage or outside it (until 1.25 the passage's start, or the tick in view)
    "passage": { "onset": 7680, "duration": 3840, "filter": { "hand": "Right" } },   // the selection; absent for none
    "focused": false,                        // phrase focus on
    "overlays": ["PianoRoll", "Insights"],   // open panels: PianoRoll, Insights, Contents, Check
    "tempoShare": 0.673611,                  // of the piece's own tempo (version 28; "tempoPercent", 25–150, before it)
    "hands": "Left",                         // absent for both
    "loop": true,
    "createdAt": "…", "lastActive": "…" }
]
```

## Ideas (`observations`)

An idea is an observation kept on a passage ([0009](architecture/adr/0009-exploration-layer-and-notebook.md)): a variation, the steps that made it, a note, and the fact it came from (0018, prep item 4).

```jsonc
"observations": [
  { "id": "o_0001", "name": "Give the melody more space",
    "factId": "motif.contour.arch",          // the fact of the Understand digest the experiment was built on; optional
    "note": "Airier.",                       // optional
    "createdAt": "…",
    "phrase": { "onset": 0, "duration": 3840, "filter": { … } },
    "experiment": { "id": "…", "alternative": 0 },   // optional
    "variation": { … },                      // the kept chain, with the ids of the notes it was built on; optional
    "notes": "n_1",                          // with a variation: the Notes it was built on
    "provenance": { … } }                    // optional: how it was made, in the shape of a Notes' provenance
]
```

Any number of ideas can sit on one phrase. An idea lies by its own passage (`phrase`); until version 25 it also named a phrase anchor (`anchor`), gone with the found phrases (0043) and kept only in `phrases.before25`.

### Phrases (`phrases`, version 25)

The only phrases a piece has are the ones the musician set ([0043](architecture/adr/0043-own-phrases.md), `Pieces/OwnPhrases`, `Projects/File/PhrasesCodec`); the app finds none. A piece nobody marked has `"phrases": { "spans": [], "cuts": [], "names": [], "partNames": [] }`.

```jsonc
"phrases": {
  "spans": [ { "onset": 0, "duration": 2880 }, { "onset": 2880, "duration": 2880 } ],   // where each phrase starts and ends, in time order (version 28; "ends" before it)
  "toEnd": true,                                     // only when the last of "spans" runs to the piece's end
  "cuts": [4320],                                    // the boundaries of parts inside the phrases («2а», «2б»)
  "names": [ { "at": 2880, "name": "Ответ" } ],      // a phrase's name, by the tick the phrase starts at
  "partNames": [ { "at": 4320, "name": "повтор" } ], // a part's name, by the tick the part starts at
  "remembered": 4320,                                // optional: where the phrase or part the musician stopped at starts
  "before25": { … } }                                // optional: what a file before version 25 held, see the migration
```

- A phrase lies anywhere, none over another; two may touch, and then one boundary ends the first and starts the second. The music no phrase holds, before the first, between two and after the last, is **unmarked**: it has no number, is not in the phrase map, and no arrow stops in it. Numbers go by the order in the piece. Numbers («фраза 3») and letters («3а») are counted, never kept.
- **The end of the piece** (brief 4.3.11, 4.3.18; Andrei's answer 2 of 2026-12-22). The last phrase may end with the piece: the file then says `"toEnd": true`, and the last of `spans` ends where the piece did then. Without `toEnd` (it is written only when true) the piece is unmarked after the last phrase. An open piece reads the phrases against its own end (`OwnPhrases.In`): with `toEnd` the last phrase ends where the piece ends now, also when the notes were read again or a page was put in since; a last phrase that ends where the piece does counts as `toEnd`; and `toEnd` with a piece that ends at or before the last phrase's start is dropped. Taking the last phrase away or moving its end off the piece's clears `toEnd`.
- A cut divides the phrase it lies strictly inside. A cut or a name that no phrase holds (two devices' edits merged) is kept as it came and read as nothing; the next edit on a device drops it.
- Merge: `spans` as "Sync" says, `cuts` value by value, `names` and `partNames` entry by entry by `at`, `toEnd`, `remembered` and `before25` as whole values.
- Damage: `toEnd` that is neither `true` nor `false`.

### A variant of a phrase («Что если», version 0.6)

A variant the player kept from the «Что если» panel (the AI companion study, sections 2.4 and 4.6; `MotiffLab.MusicCore.Assistant.Variants.VariantRecord`) is an idea whose `variation` is its whole chain of steps from the phrase's notes, whose `notes` are the Notes it was built on, and whose `provenance` is its record, with no field of its own:

```jsonc
"provenance": {
  "op": "variation",                 // a «Что если» chip, no AI; "assistant" when the assistant chose the steps (0028)
  "from": [],
  "params": {
    "chip": "v12.pedal",             // optional: the Try chip that made the last step
    "request": "…", "model": "…",    // optional: "assistant" only, the player's words and the model that chose the tool calls
    "seed": 0,                       // the seed the steps ran with
    "parent": "o_0001",              // optional: the variant it was made from, an idea's id
    "barChange": 1,                  // optional: whole bars added (or, negative, taken away) at its end, -8 to 8
    "base": [ { "id": "n_0024", "pitch": 45, "onset": 2880, "duration": 120, "velocity": 80 }, … ]
                                     // the notes under it when it was made, in the order of variation.noteIds;
                                     // a note that was missing then has its id alone
  },
  "at": "2026-11-15T10:01:00Z"       // when it was made
}
```

- The keys are written in this order, only those that are set, so the same variant gives the same bytes.
- `base` is what tells that the notes under a variant changed, and what it is made again over: the working notes when they still hold those notes as they were, else the notes before the assembly (`assembly.before`), else the working notes with those notes given back their values. Taking a variant into work is a carry of the assembly journal whose `source` is `variant:` and the idea's id; after a reload the carry's music is the variant made again so, from this record.
- Whether a variant is in the working notes is worked out from the journal, never stored.
- An idea with no record (any earlier file, a provenance of another `op`, or `params` that do not read as a variant's) reads as before: its steps over the notes under its passage as they are now. This build keeps any provenance as it came and writes it back.


## Check (`check`)

What the scan server, the transcription or a performance left for the player to look at, as data, in one format for all three (prep item 6).

```jsonc
"check": [
  { "bar": 12, "source": "Scan" | "Transcription" | "Performance",
    "reason": "BarTooLong" | "BarTooShort" | "StavesDiffer" | "OutOfPianoRange" | "GraceNotes"   // scan
            | "PartSeam" | "TempoUncertain" | "DenseCluster" | "HandsGuessed"                     // transcription
            | "RecordingOctave" | "RecordingBarLength"                                            // a performance (version 13)
            | "PageQuality"                                                                         // scan: a bar on a poor page (version 0.4, within 15)
            | "EnginesDisagree"                                                                     // scan: no two engines agree on a staff (version 1.3, within 17)
            | "CorrectionUnfit"                                                                     // scan: a correction not carried to notes read again (version 1.5, within 17)
            | "MarkUnfit"                                                                           // scan: a mark «что не так» notes read again could not take (version 1.6, 18)
            | "ReadAgain"                                                                           // scan: a bar marked read badly, read again from another engine (version 1.6, 18)
            | "ReferenceLeft" | "ReferenceBack" | "ReferenceJump",                                  // transcription: seams of the frame from the Notes (version 1.8, 20)
    "resolved": false }
]
```

`EnginesDisagree` (version 1.3, within version 17, Andrei 2026-11-24; [0035](architecture/adr/0035-scan-jobs-four-engines.md), section 5) flags a bar of a page several engines read where no two of them read some staff alike. The merge marks such a measure in the scan's MusicXML with a hidden direction (`<other-direction print-object="no">Motiff Lab scan: engines disagree</other-direction>`), so the flag is worked out from the notes' bytes like the other scan reasons; which engines gave each staff is not kept in the file. A build before 1.3 keeps the flag whole as an unknown one and writes it back (S6).

`CorrectionUnfit` (version 1.5, within version 17, «Как напечатано» step 2, Andrei 2026-11-26) flags a bar of other Notes read again from the PDF (`sources.notes.recognise`) where a correction of the working notes was not carried to them: the new reading gives the note neither as the player found it nor as they corrected it. The correction stays with the notes it was made on, which stay beside; the flag is the bar where its music lies in the new reading. It is stored with those Notes' other flags, which are then written out (`check` is no longer null for them). A build before 1.5 reads other Notes with no tolerance for an unknown value (`NotesCodec.ReadOtherNotes`), so it keeps those Notes whole as an unknown entry: it does not list them in Sources, and writes them back unchanged, nothing lost. Once they are made the working notes, such a build reads the working notes tolerantly and keeps the flag whole as an unknown one (S6).

`MarkUnfit` (version 1.6, project file 18, «Как напечатано» step 3) flags a bar of other Notes read again from the PDF where a mark «что не так» of the working notes could not be put in: the bar's music has no bar in the new reading, or the reading has no such staff (a hand mark on one staff, a clef or octave mark on a staff it does not have) or writes the staff in a clef other than treble or bass. A triplets mark does not fit a bar where a voice runs neither to the bar's end nor, re-timed by the mark, to it; a bar read badly where no engine's reading of it was taken in place of the earlier one. The mark stays on the new Notes; it is stored with their other flags, as `CorrectionUnfit` is.

`ReadAgain` (version 1.6, project file 18, «Как напечатано» step 3) flags a bar the player marked as read badly that the merge of its page read again took from another engine than the one taken before (`scan.join` with the page's readings and its bad bars). The merge marks the measure with a hidden direction (`<other-direction print-object="no">Motiff Lab scan: read again from another engine</other-direction>`), so the flag is worked out from the notes' bytes as `EnginesDisagree` is; a build before 1.6 keeps it whole as an unknown flag (S6).

`null` only in a file written for a project that was never opened since it was read from an older version; opening such a project works the flags out from the piece (`CheckFlag.FromScan`, or `CheckFlag.FromTranscription` for a transcription) and marks the bars the player had confirmed as resolved (`scan.confirmedBars` of the working notes).

A transcription's flags (prep item 12) are worked out from the notes the engine heard and the bars worked out for them: `PartSeam` for the bars on either side of a seam; `TempoUncertain` for a bar where at least half of four or more onsets sit more than 30 ticks off both the 16th and the triplet-8th grids; `DenseCluster` for a bar with four onsets within a 16th or a chord of three or more notes a second apart; `HandsGuessed` for a bar with two or more notes whose hand was guessed with confidence below 0.6. A reason other than `PartSeam` that would flag more than a quarter of the bars is left out, since it then says more about the recording than about a bar. Resolving a flag on a scanned piece also confirms the bar in `scan.confirmedBars`, so older readers see the same thing.

A transcription whose bars were taken from the piece's Notes (version 20, 0037) also flags every seam of that frame, as `PartSeam` never left out: `ReferenceLeft` on the first bar written by the recording after a bar of the Notes («Шов опоры: с такта N такты по записи»), `ReferenceBack` on the first bar of the Notes after bars by the recording («… с такта N снова по нотам»; «Опора: с такта N такты по нотам» when no bars before followed the Notes, after free playing), and `ReferenceJump` on a bar of the Notes that is not the next after the one before, a repeat or a skip, an inserted bar «12а» aside («Переход в нотах: такт 23 → 10», the Notes' numbers from `reference.numbers`). A build before 1.8 keeps such a flag whole as an unknown one and writes it back (S6).

A performance added to a scanned piece raises its own flags (source `Performance`, [0022](architecture/adr/0022-score-and-performance.md), section 6): `RecordingOctave` where at least three quarters of a hand's notes are played 12 semitones from the scan for two bars or more, and `RecordingBarLength` where the scan flagged a bar too long or too short and the performance measures it at the meter's length at the neighbouring bars' tempo. Removing the last performance drops them.

## Compared notes (`performance`)

Notes compared with the working notes ([0022](architecture/adr/0022-score-and-performance.md), section 8): the anchors that line them up with the working notes, the bars the player said are not a difference, and the bars taken into the working notes. A recording's sound is never in the file; it stays on the device under the Notes' id.

```jsonc
{ "id": "perf_1", "name": "Live at the National Gallery",
  "provenance": { "op": "audioRecognition", "from": [ { "original": "perf_1", "sha256": "…" } ], "engine": "transkun 2.0.1", "at": "…" },
  "music": "<base64>",
  "performance": {
    "source": "Recording" | "Midi" | "Score",   // Score: a written score such as MusicXML, kept as MIDI
    "recordingStart": 0,                 // microseconds into the recording where the transcribed stretch starts
    "anchors": [[0, 0], [1440, 1500000]],   // [score tick, microseconds], both strictly increasing
    "dismissed": [7],                    // bars marked "not a difference"
    "taken": [
      { "bar": 5,
        "removed": ["n_0031"],           // working notes the performance does not play
        "added": [ { "id": "perf-perf_1-n_0042", "pitch": 79, "onset": 4560, "duration": 120,
                     "velocity": 64, "track": 0, "hand": "Right" } ] }   // hand absent when unknown
    ],
    "merge": {                           // optional: the merge draft's choices, read and written back as they were
      "appliedAt": "2026-11-07T12:30:00.0000000+00:00",   // null after "Undo the merge"; the choices stay
      "bars": [ { "bar": 5, "choice": "Version" },        // Mine, Version, Own or NotADifference
                { "bar": 7, "choice": "Own", "own": { "bar": 7, "removed": [ … ], "added": [ … ] } } ] } } }
```

The provenance's `op` follows `source`: a recording heard is `audioRecognition` (its original is the version's own audio original), a MIDI file `import`, a written score `import`, or `pdfRecognition` when it was read from a PDF with an engine. `merge` was written when the player applied a merge draft (0022, section 5): applying it set `taken` to the bars the draft took and added its "not a difference" bars to `dismissed`; undoing the merge emptied `taken` and set `appliedAt` to null. The draft left the iPad in version 1.1 (ADR 0034, section 8) and no build writes a new `merge`; a file that has one reads it and writes it back as it was.

The working notes a project opens with are their music, then their corrections, then the taken bars: removed ids are left out (an id that is no longer there is ignored) and added notes come in marked user-edited. Bars cannot be changed while bars are taken.

## Assembly (`assembly`)

The assembly of the player's own version from the piece's sources (version 15, [0024](architecture/adr/0024-assembling-a-version.md), section 7): the journal the player's notes are rebuilt by, and after «Сделать нотами» the notes the piece plays since then and the notes before the first apply. Left out while the piece has none.

In the model of [0030](architecture/adr/0030-originals-notes-piece.md) the applied notes are Notes made by `"op": "assembly"` from the compared Notes they carry; in version 16 they stay here, in the workspace beside their journal, until the assembly is reworked (0028).

```jsonc
"assembly": {
  "next": 4,                                  // the number the next step takes
  "steps": [
    { "number": 1, "at": "…", "kind": "carry",
      "source": "perf_1",                     // a compared Notes' id
      "from": { "onset": 2880, "duration": 1200 },        // in the source's own ticks
      "to": { "start": { "note": "n_0031", "offset": 0 },  // a place held by notes: the note's onset plus offset
              "end": { "note": "n_0037", "offset": 240 } }, // null end: insert at start
      "transpose": 0,
      "keep": true },                         // only from a recording: the place's notes stay, what they lack is added
    { "number": 2, "at": "…", "kind": "note", "note": "c1.n_0042", "semitones": 2 },   // semitones null: the note removed
    { "number": 3, "at": "…", "kind": "transpose", "place": { … }, "semitones": -2 }
  ],
  "applied": { "notes": [ … ], "bars": [ … ], "tempos": [ … ], "keys": [ … ] },   // only after «Сделать нотами»
  "before":  { … },                                                           // the notes before the first apply
  "appliedAt": "…"
}
```

A note in `applied` and `before` is `{ "id", "pitch", "onset", "duration", "velocity", "track", "voice"?, "hand"?, "handAttribution"?, "attribution": { "provenance", "confidence" } }`, with the provenance in lower camel case; a bar is `{ "onset", "duration", "beats", "beatType" }`, the bars following one another without gaps; a tempo is `{ "at", "microsecondsPerQuarter" }`; a key is `{ "at", "fifths", "mode"? }`. A carried note's id is its source note's id behind the step's number (`c1.n_0042`). A carry with `keep` (a fragment of a recording, «оставить ваши ноты, добавив то, что исполнитель играет иначе») replaces nothing: the place keeps its length, bars and notes, the fragment is fitted into it, and only its notes no note of the place sounds (the same pitch within a 16th) are added. `keep` is left out when false, and a reader before it took it as an ordinary carry. The recording's sound is never in the file (0024, section 9).

The notes a project opens with: with `applied`, those notes, its bars and tempo, then the edits made since (the taken bars of compared Notes are part of them); without it, as before. The journal builds from `before` once there is one, otherwise from the notes the project opens with. A file before version 15 reads as no assembly.

## Drafts (`drafts`)

The piece's drafts (version 17, [0034](architecture/adr/0034-drafts.md)): the player's own versions put together from fragments of any Notes, of this piece or another, without changing them. Left out while the piece has none. A draft is not the working notes: nothing in it is played, analysed or synced as the piece's notes, and no other part of the file names it but `hiddenViews`, while the player hides it from the switch.

```jsonc
"drafts": [
  { "id": "d_1", "name": "Предложение 1", "createdAt": "…",   // after "name", "given" when the app named it (version 29)
    "places": [                                   // in order; the draft's bars are numbered from 1 through them
      { "id": "pl_1", "base": "v_1",              // the variant that gives the place its bars, meter, key and tempo
        "variants": [ { … }, { … } ],             // at least one; the base among them
        "marks": { … } },                         // optional: pencil marks on the place, as workspace.marks, in the place's ticks
      { "id": "pl_2", "base": "v_3", "variants": [ { … } ],
        "bridge": true }                          // optional: a place made for a seam, its variants the bridge candidates
    ],
    "shelf": [ { … } ],                           // variants not in a place; empty when none
    "next": 6,                                    // the number the next step takes
    "steps": [ … ],                               // the journal, oldest first
    "guitar": { … } }                             // optional: a guitar draft's guitar (version 21, below)
]
```

A **variant** is a copy of a fragment, with where it came from:

```jsonc
{ "id": "v_2", "addedAt": "…",
  "from": { "notes": "perf_1",                    // the Notes it was copied from
            "project": "p_…",                     // optional: only when they are another piece's
            "span": { "onset": 23040, "duration": 7680 },   // in those Notes' ticks
            "bars": [9, 12],                      // optional: their bar numbers, both ends included, for the label
            "ms": [72000, 84500],                 // optional: the stretch of the recording, from < to
            "part": "all" },                      // all, right, left or melody
  "provenance": { … },                            // those Notes' provenance, copied as it was (below)
  "music": { "notes": [ … ], "bars": [ … ], "tempos": [ … ], "keys": [ … ] },   // the fragment's own notes, from 0
  "anchors": [ { "place": 1920, "variant": 2160 } ] }   // optional, in a place's variant that is not the base: the ticks the player confirmed match
```

- **`music`** has the shapes of the assembly's `applied` ("Assembly"): notes with their attribution and hand, bars following one another from 0, tempos and keys. A tempo also says where it comes from, `"source"`: `notated`, `inferred` (worked out from the playing), `player` or `default` (the piece's, taken where nothing states one), as the facade names them; left out when assumed (a recording's own clock), and a file without it reads every tempo as assumed. So a tempo worked out from a recording is never read back as stated. A variant's notes keep their ids; in a place they are named `<variant id>.<note id>` (`v_2.n_0042`), as a carried note is in the assembly. The music is a copy, so the variant stays whole when its Notes, their original or their piece is removed.
- **`provenance`** is the provenance of the Notes copied, with the shape of "Provenance"; from another piece, every entry of its `from` gets that piece's `project` when it has none. So an original's `sha256` follows the fragment, and the draft shows whether its source is here, changed or removed, worked out on open as for any Notes (0030, section 3). The sound of a recording is never in the file: it is played from the original on the device when it is there (`ms`).
- **`part`**: `melody` only when the voices of the fragment were cleanly split; its notes are marked inferred, as the engine found them.
- **A bridge candidate** (a variant of a place with `bridge`, version 1.2, [0034](architecture/adr/0034-drafts.md) section 5) is music-core's own bar, not a copy: its `provenance` is `{ "op": "variation", "params": { "bridge": "dominant" }, "at": "…" }` (`dominant`, `commonChord` or `bassWalk`: the rule that made it, as a «Что если» variant's provenance names its chip), its `from` names the Notes and `span` of the base of the place after its seam, whose meter, tempo and key it follows (no `bars` or `ms`; `part` `all`), and its notes and their hands are marked inferred. Nothing is added to the format for it.
- **A carried приём** (version 1.4 c-3b, Andrei's answer of 2026-11-26) is a variant music-core built for a place from a приём of another place: the place's base with the приём done in the bars it fits. Its `provenance` is `{ "op": "variation", "params": { "carry": "octave", "place": "pl_0001", "variant": "v_0002", "bar": 2 }, "at": "…" }` (the приём's kind, the place and variant it was read from and the bar it was read at), its `from` names the Notes and `span` of that place's base (no `bars` or `ms`), and the notes it puts in and their hands are marked inferred. Each note put in follows the base note it is read against by whole scale steps of the key there (natural minor in a minor key) and keeps the semitones left over: a note a scale step count does not reach from a chromatic base note keeps that difference, so the A put over an F♯ in C major (two steps up, A♯, less a semitone) is an A♭ over an F. A carry that would take out every note of the place is not made. The same carry is found again by its `params` as JSON values, however the file spaces them. Nothing is added to the format for it.
- **A try** (build 1.35, #1146) is a variant of a place too, its music whole, so an older build shows and plays it as any variant. Its `provenance` is `{ "op": "variation", "params": { "try": { "from": "v_0001", "name": "…", "pattern": "leftChords", "rhythm": "otherMeter", "meter": [6, 8], "octave": 1, "semitones": 3 } }, "at": "…" }`: `from` is the variant it starts from (the base, music an older draft holds there, or `result`, what that draft's steps make), and only what is changed is written. Since build 1.37 (#1147) `pattern` may be `bassOctaves` or `bassSingle`, `rhythm` may be `earlier`, `later`, `swing` or `straight`, and there are `"rhythmOnly": true` and `"ornaments": false`; build 1.35 shows such a try and does not change it. The notes the musician changed by hand are `"edits"` (build 1.37), in the form of a Notes entry's `edits`, laid over the pattern and the rhythm and before `rhythmOnly`, the octave and the key: the ids and values are those of the music at that point; a build before it shows and plays such a try and does not change it. A change makes the music again from `from`, so the changes add to one another in any order; when the base is cut again over other bars its tries are made again too, and one its new notes cannot take keeps its music. A `try` with a field or value this build does not know is shown and kept, never changed. An accompaniment (build 1.37, #1152) is a try with `"accompaniment": { "style": "boogie", "chords": [{ "step": 5, "alter": 0, "quality": "minor" }, {}, { "unnamed": true }] }`: `style` is `boogie`, `stride`, `alberti` or `backbeat`, and there is a chord for each bar of the place, before the try's `semitones`, `{}` for silence and `unnamed` for a chord the app was not sure of; its bar n stands under the base's bar n whatever its meter. `"assistant": true` marks a try put on the assistant's offer. Nothing is added to the format for a try.
- **`recording`** of a draft (build 1.37, #1152), left out for none: `{ "original": "org_2", "ms": [0, 19000], "notes": true }`, the recording of this piece lying beside what is written: `ms` the stretch where the musician set it, `notes` when its recognised notes are shown and not its sound. An older build keeps it as an unknown field and does not show it.
- **`anchors`**: only the ones the player confirmed, both strictly increasing; `place` is a tick of the place's base, `variant` a tick of the variant. The rest of the alignment with the base is worked out on every open (0022, section 2), each stretch between them on its own, so a confirmed anchor is never moved, the one after the last aligned from its start, so the music just after it follows it (version 1.2); the rebuild and the приёмы read that alignment. Only a variant of a place that is not its base has them: anchors on a place's base or on a variant on the shelf are damage. The player confirms one at a tick of the variant, or at a time of the recording it was heard in, which is written as the variant's tick played then (version 1.2). A new base removes the anchors of every variant of its place, as the place loses its steps: they lined the variants up with the base before.
- The draft's bar numbers, a place's meter, key and tempo (from its base and its steps), its seams and the приёмы of its variants are worked out, never stored. A приём is a variant's differences from the base of one kind and the same shape (where in the bar the notes taken out and put in are) in different bars, by the comparison of 0022 (section 3), or a run of the variant's bars found nowhere in the base, bars put in; its occurrences are the place's bars, from 1, as the base has them, which `technique.bars` names. It is sure when each occurrence's bar «совпадает» as 0024 decides it (at least 85 % of its notes found in place, or all but one of at least half), counting the bar's notes on the side with more, the base's or the variant's, the приём's own notes left aside. Its own notes are only what its kind explains: for an octave or a rhythm all the notes it pairs, for another bass the replaced basses and the basses played near them, for a fill or an ornament the notes added, for a simplification the notes left out, for «иначе» none; every other difference in the bar counts as missed. So a bar whose every note is the приём's own (a whole-bar octave) «совпадает» as an empty bar does and is sure, a bar replaced by something unrecognised is not, and bars put in never are. A take writes the приём's own notes, so «Взять» on another bass changes only the bass; «иначе», explaining none, takes all its bar's differences. «Взять всё уверенное» takes the sure ones as one group, skipping one in a bar the group already took from another variant. An occurrence a `leave` of its variant names by kind and bar is left; one a `take` names, or whose notes the result already has as the variant does, is taken.

A **step** names its place and changes only it. Steps are applied in number order on the place's base, as the assembly's journal is (0024, section 2): a step whose notes are no longer there is not applied, and the place says what it lost.

```jsonc
"steps": [
  { "number": 1, "at": "…", "kind": "take", "place": "pl_1", "variant": "v_2",
    "technique": { "kind": "fill", "bars": [10, 14] },   // optional: the приём it came from; a label, not read by the rebuild
    "part": "right",                              // optional: only the notes of a hand were taken
    "removed": ["v_1.n_0031", "v_1.n_0032"],      // base notes the step takes out
    "added": ["v_2.n_0042", "v_2.n_0043"] },      // variant notes the step puts in, at the place the alignment gives them
  { "number": 2, "at": "…", "kind": "take", "place": "pl_1", "variant": "v_2",
    "technique": { "kind": "insertBars", "bars": [16] },
    "insert": { "at": 7680, "span": { "onset": 8160, "duration": 1920 } } },   // bars of the variant put in at a place tick, the rest after them moved
  { "number": 3, "at": "…", "kind": "leave", "place": "pl_1", "variant": "v_2",
    "technique": { "kind": "octave", "bars": [12] } },   // the приём is kept as in the base, and its number goes
  { "number": 4, "at": "…", "kind": "transpose", "place": "pl_2", "semitones": -3 },
  { "number": 5, "at": "…", "kind": "tempo", "place": "pl_2", "quarterNotesPerMinute": 92 },
  { "number": 6, "at": "…", "kind": "leave", "place": "pl_2", "seam": true,   // the seam before the place is kept as it is
    "group": "g_…", "origin": "assistant" }       // optional on any step: accepted with others as one; who proposed it ("assistant"; "draft" on the transpose step a draft in another key is made with, version 1.10)
]
```

- **`kind`**: `take` (a приём, a hand or a selection of a variant), `leave` (a приём, or the seam before the place, kept as it is), `transpose`, `tempo`, `string` (a guitar draft's «другая струна», version 21, below). `technique.kind` is one of `fill`, `bass`, `simplify`, `ornament`, `octave`, `rhythm`, `insertBars`, `other`; `technique.bars` are the place's bar numbers, from 1.
- **`transpose`** moves the place's notes by `semitones` (one that would leave the MIDI range by whole octaves less, as a transposed piece's) and the keys its source states by as many fifths, a tritone the way the semitones go, written with seven sharps or flats at most (a place whose source states no key still states none); the notes a later `take` puts in, inserted bars too, move as far; **`tempo`** plays the place at `quarterNotesPerMinute` from its start, its own changes in proportion, as the player's tempo of a piece does. A **seam** is the boundary of a place and the one before it: what differs of key, meter and tempo is worked out from both results (a key only as a source states it, a tempo with its `source`; a place with no tempo at its start plays at the piece's default), and a `leave` with `seam` keeps it as it is.
- **`removed` and `added`** are what a take means: the rebuild reads only them, so a step means the same after the comparison's rules change. A take with `insert` puts the variant's bars in whole, in their own meter, and never fits them into the base's bars.
- **`group` and `origin`** are as in a correction ("Note corrections"): `origin` is `player` (left out) or `assistant`.
- **The structure is state, not steps**: adding, moving or removing a place or a variant, choosing the base, moving a variant to or from the shelf change `places` and `shelf`. Removing a variant, or moving it out of its place (to another place, as a new place or to the shelf), removes there the steps that name it and its anchors; changing a place's base removes the steps of that place and the anchors of all its variants. Moving a place to another position (version 1.4) removes the `leave` with `seam` of each place that has another place before it then: it kept a seam that is no longer there; and a place with `bridge` whose place before or after it is another then goes with its steps, made for a seam that is no longer there (version 1.4 c-3b). Putting in or removing a bridge place removes the `leave` with `seam` of the place after it in the same way. Making a place longer or shorter (version 1.4 c-3b) cuts its base again from its `from` Notes over other bars: the same variant `id` and `part`, its `span`, `bars`, `ms` and notes as that cut gives; the place's steps whose notes, bars or bars put in (`insert.at`) are outside the new span are removed, the bars (`technique.bars`) and `insert.at` of the others are counted from the new start, and so are the `anchors` of its other variants, those outside removed; the `leave` with `seam` of the place goes when its start moved, that of the place after it when its end moved, and a place with `bridge` before it or after it goes with its steps in the same way. A bridge place is not moved to another position; a bridge place, or a base music-core made (`op` `variation`), is not made longer or shorter. The app lists them first.
- Ids: `d_`, `pl_`, `v_` and `g_` followed by a random part, as every new entity's (0026, S3; the examples here are short); step numbers count up within the draft.

### A guitar draft (`guitar`, version 21)

«Сохранить для гитары» ([0038](architecture/adr/0038-guitar-versions.md), section 8) makes a draft of the whole piece, one place whose base is the Notes it was saved from (their original's fingerprint follows in the variant's `provenance`, as above), that keeps the guitar version it was saved with:

```jsonc
"guitar": {
  "tuning": [64, 59, 55, 50, 45, 40],   // the open strings' MIDI pitches from string 1 (the instrument)
  "frets": 20,                          // the frets in reach
  "capo": 2,                            // the capo's fret, 0 for none
  "capoChosen": false,                  // true when the engine chose it («авто»)
  "level": "melodyAndBass",             // melody, melodyAndBass or melodyAndChords
  "strategy": "comfortable",            // comfortable or low
  "positions": [ { "note": "v_1.n_0003", "string": 1, "fret": 0 }, … ] }   // each note's place as the engine chose it, from the capo
```

and the player's «другая струна» as steps of the journal:

```jsonc
{ "number": 7, "at": "…", "kind": "string", "place": "pl_1", "note": "v_1.n_0003", "string": 2, "fret": 5 }
```

- **The version is worked out again** from the draft's notes each time, with the capo kept, and each note laid at its place in the draft: the last `string` step that names it, else its `positions` entry. A later engine never moves a note the draft placed; a place that no longer sounds the note's pitch (the notes changed) falls back to the engine's. Every position, the melody, the bass and the chords stay inferred; a note at the player's place is the player's (`chosen` in `drafts.guitar`).
- **`string`** puts one note at another string and fret, one of the places the version lists for it with the notes sounding with it (playable); the rebuild of the place's notes never reads it, and it is undone as any step (`drafts.undo`). A `string` step in a draft with no `guitar` is damage; so are a position off the instrument, two `positions` of one note, and a tuning that is not MIDI pitches.
- An unknown `level` or `strategy`, or a step `kind`, keeps the whole draft unknown and written back ("Unknown values").

## Settings (`settings`)

Only the per-piece overrides live in the file (prep item 5); the catalogue (`MotiffLab.MusicCore.Settings.SettingsCatalogue`) says which settings have the piece scope.

```jsonc
"settings": { "layers.analysis": "off", "layers.ink": "off" }   // sorted by id; empty when none
```

Settings have three scopes. **Device** settings (layout, note names, pencil-only, pen ink, metronome, count-in, follow playback, theme, language, save online, analytics) stay on the device as one document, `{"version": 1, "values": {…}}`, written and read by `SettingsState`; they never leave it. **Account** settings (level, guidance, assistant answers) follow the player once there is an account; until then they are on the device too. **Piece** settings (the layers) can be overridden per piece, here. What a device knows of a project's online copy for the sync (its ETag and save time) is kept on the device beside the projects, never in the project file.

## Note corrections (`edits`)

The player's corrections of the working notes, oldest first (S1-I7): the notes as made never change, and the notes the apps show are those with every correction applied in order. Each correction names its note and the values it found, so a log that no longer fits the notes is refused rather than half applied. The note editor on the roll (testing item 15) writes them only when the player saves.

```jsonc
"edits": [
  { "noteId": "n_12", "before": { "pitch": 64, "onset": 960, "duration": 240, "velocity": 80 },
                      "after":  { "pitch": 65, "onset": 960, "duration": 240, "velocity": 80 } },   // changed
  { "noteId": "n_13", "before": { … } },                                                           // taken out: no "after"
  { "noteId": "a1", "added": { "track": 0, "hand": "Right" }, "after": { … } },                    // added: no "before"; "hand" only when the piece has hands
  { "noteId": "n_20", "before": { … }, "after": { … }, "group": "g_3f…", "origin": "repair" }      // accepted with others as one
]
```

An added note's id is the first of `a1`, `a2`, … that no note of the piece or the log has; it can be changed or taken out like any other. `group` (optional, version 16) names corrections accepted together, such as a batch of repairs, so they are undone as one; `origin` (optional, version 16) says who proposed it: `player` (left out), `repair` (a repair candidate of the engine, 0028) or `assistant`; another name from a later build is kept as it is. A correction without them is the player's own, alone.

## Version 28

Build 1.31 reads this shape and build 1.32 writes it ([0048](architecture/adr/0048-phrases-with-gaps-and-trials.md)). Everything not named here is as in version 27; `Golden/v28-phrases-apart.motiff.json` has all three.

```jsonc
"workspace": {
  "phrases": {
    "spans": [ { "onset": 0, "duration": 3840 }, { "onset": 5760, "duration": 3840 } ],   // in the place of "ends"
    "toEnd": true,                          // only when the last of "spans" runs to the piece's end
    "cuts": [1920], "names": [ … ], "partNames": [ … ], "remembered": 1920, "before25": { … }   // as in version 25
  },
  "resumePoints": [ { …, "tempoShare": 0.625, … } ],   // in the place of "tempoPercent"
  "tries": [                                // left out while there are none
    { "onset": 0, "duration": 7680,         // the bars of the piece it stands on
      "draft": "d_1", "place": "pl_1", "variant": "v_2",   // the draft's variant that sounds there
      "at": "…" } ]                         // when it was put in the piece
}
```

- **`phrases.spans`**: the phrases in time order, each with its own start and end, none over another; two may touch. Music before the first, between two and after the last is no phrase and has no number; the numbers go by the order in the piece. A cut lies strictly inside a phrase; a name is kept by the tick its phrase starts at, a part's by the tick the part starts at, as before. `toEnd` says that the last phrase runs to the end of the piece, wherever that is now.
- **`tempoShare`**: the tempo as a share of the piece's own, 1 being the piece's, more than 0 and at most 10 to be read; the app sets 0.1 to 1.25, and a file from before may hold up to 1.5. It is written to a millionth. Build 1.31 plays the nearest whole percent from 25 to 150. Builds 1.30 and 1.31 kept the exact share on the iPad beside the file's percent; it is used until the piece is next saved (`KeptTempo`).
- **`tries`**: a trial is the draft's variant heard and shown in the piece in the place of the written notes, not a copy of its notes: changed in the draft, it changes in the piece. No two lie over each other, so there is one on any bars. The span is the piece's bars, not the variant's length: a variant made longer or shorter in the draft moves nothing in the piece and is no damage. Since build 1.37 (#1148), which plays them, a variant stands only while its bars are those written there: changed to other bars in the draft, its entry is taken out, and an entry of such a variant that a file holds all the same is read as none. The written notes are never touched: with the entry gone they are back. An entry whose draft, place or variant is gone is read as none. An entry read as none is kept as it is. A build that cannot play trials shows the written notes and keeps the field whole.
- **Both shapes in one file** (no build writes them so): a file is read by its version, `spans` and `tempoShare` from 28 on, `ends` and `tempoPercent` before; the other shape's field beside is not read, and does not stand in for the missing one.
- **Damage:** phrases over each other, without both ends, of no length or past the largest tick; a `tempoShare` that is missing or not a number in the range; no `spans`.
- **What build 1.31 does with the file:** it opens read-only and is never saved or sent; `phrases`, a resume point's `tempoShare` and `tries` are written back as they came, what they hold beyond this description too. Changes made on that iPad before the file came wait for the update ("Sync").
- **From version 27 to 28:** `ends` become spans in a row, the first from the piece's start, each next from the end of the one before; `toEnd`, cuts, names and the rest stay. `tempoPercent` becomes `tempoShare`, the percent over 100. A file of version 27 has no `tries`.
- **Merge:** `LaidMerge` ("Sync"). `base` may be a file of version 27; it is converted first.

### Removed notes

Build 1.32 also lets the musician delete the notes of a piece and keep its PDF (#1435). The notes are not taken out of the file: their entry in `notes` stays whole, as other notes stand there, with two fields more. The piece then has no `working` notes and is a piece that is only its PDF.

```jsonc
{ "id": "n_1", "fileName": "…", "music": "…", "provenance": { … }, "marks": { … }, "edits": [ … ],   // as other notes
  "removed": "2026-12-30T12:00:00.0000000+00:00",   // when they were removed; only on removed notes
  "holdsWork": true }                               // they were the working notes, and the piece has had none since
```

- **What waits:** the phrases, bookmarks, labels, own chords, resume points and trials stay where they stood in the ticks of the notes with `holdsWork`; there is at most one, and only without `working`. Fingers, margin notes, highlights, strokes and corrections are in the entry itself. Motifs and observations made on the notes name them (`notes`) and are not shown; a draft made only of removed notes is not shown either. Nothing of it is deleted. The title and composer the notes said stay the piece's (`PieceDetails`), and `metadata` is not changed.
- **The way back** (`NotesRemoval.WithNotesBack`) gives the file as it was. **Notes read again** from the PDF, or others made the working ones, take the work by its bars (`FollowedWork`), and the fingers and margin notes too where the music is the same; the removed notes stay in the file.
- **Refused:** the working notes of a piece with no PDF, and those with bars taken from versions or an assembly.
- **Merge** (`RemovedNotesMerge`): the removed notes are laid back in every copy, the copies merge as ever, and then they are removed again. So work done in the notes on another iPad meanwhile is kept with them. A removal since `base` stands, one taken back since `base` is taken back; with no `base` the removal stands, for it loses nothing. Notes removed as other notes stay where the other iPad made them the working ones meanwhile, and the working ones stay where the PDF went.
- **Build 1.31** opens such a file read-only as it does any of version 28, shows the removed notes among the other notes, and writes nothing.
- A piece whose other notes were read from its PDF no longer sends their page maps with the copy that has no PDF; a copy sent with them was refused by the other iPad as damaged.

## Version 29

Everything not named here is as in version 28. `Golden/v29-received.motiff.json` has two layers.

```jsonc
"workspace": {
  "received": [                              // in the order they came; left out while there are none
    { "id": "rm_…",
      "signature": "Ирина Смирнова",         // as the sender wrote it, checked by nobody; left out when they did not sign
      "at": "…",                             // when the package was made
      "notes": "n_1",                        // the Notes of this piece the marks stand on; left out for a piece that had none
      "marks": { … }, "phrases": { … }, "bookmarks": { … },   // as the workspace's own, in those Notes' ticks and ids
      "pages": [ { "original": "src_pdf", "marks": { … } } ] } ],   // the marks on a PDF's pages, as an original's own
  "drafts": [
    { "id": "d_1", "name": "В до миноре",
      "given": { "kind": "moved", "semitones": 3, "key": { "fifths": -3, "mode": "minor" } }, … } ]
}
```

- **A layer** is never mixed with what the musician marked, never changed here and removed whole. Whether it is shown is the iPad's choice, not the file's. While other Notes are the working ones it waits with its own, as the musician's pencil does; those Notes deleted, its marks on the pages stay. A page put into the notes moves it as it moves the musician's own marks.
- **An unknown value** anywhere in a layer keeps the whole layer as an unknown entity. In a file of a later version `received` is kept whole as the file held it, as `phrases` is, and written back so. An `id` twice, an original twice in `pages` or a part missing is damage.
- **`given`** says what the app named the draft by, so that the name can be shown in any language: `numbered` with `number` («Черновик 2»); `moved` with `semitones` and the `key`, left out where the piece states none; `guitar` with `level`, and `semitones` and `key` when it was moved. The app writes it with every draft it names (`Projects/Drafts/GivenName`) and says the name in the language of the moment it is shown (`Draft.NameIn`). `name` is always written, in the language of the moment the draft was made. A draft the musician renames loses `given`. One that is missing, or that this build cannot read whole, a field it does not know included, is no damage: the name is shown as written, and what the file held is written back.
- **From version 28 to 29** nothing is converted, and no name of an earlier draft is guessed at.

## Opening an older file

Every version since 1 opens (`ProjectFile.Read`) and is converted to the current version in memory, deterministically: the same file always gives the same project, and writing it gives the same bytes.

### From version 27 to 28

"Version 28" says what is converted: the phrases get a start and an end each, the resume points an exact tempo. Nothing else of the file changes: the same phrases, numbers, names and bookmarks, the former categories of bookmarks too (`Projects/PhrasesApartFormatTests.cs` opens and writes every earlier file kept in `Golden/`). Written again, the file has version 28 and `minReader` 28 (`Golden/v28-*`).

### From version 26 to 27

Nothing is converted: a file of version 26 or earlier has no `layout`. Notes read from a PDF or a scan by an earlier build open on «Как сейчас», a MusicXML file with lines of its own on those, any other on «Обычно» (`PieceLayout.Of`); the app writes the lines down on the first opening. Written again, it is the same file with version 27 and `minReader` 25 (`Golden/v27-*`; `v27-layout` has a layout).

### From version 25 to 26

Nothing is converted: a file of version 25 or earlier has nothing the musician said of its chords, key or sections. Written again, it is the same file with version 26 and `minReader` 25 (`Golden/v26-*`; `v26-own-reading` has all three).

### From version 24 (and earlier) to 25

The phrases are converted (`Projects/File/Legacy/PhrasesBefore25`, 0043); an earlier file is converted to 24 first, as below.

- A boundary the musician set or moved at the phrase level (`phrases.added`; a boundary moved was one in `removed` and one in `added`) and a phrase boundary they ended a sentence at (`phrases.sentences.added`) become `ends`.
- A cut they set at the short level (`phrases.short.added`) before the last of those boundaries, and not one of them, becomes a part's boundary in `cuts`.
- The boundaries the app found are gone, and with them `removed` at every level and `phrases.anchors`; an idea and a resume point lose `anchor` and keep their own passage.
- **The end of the piece:** in those versions the last found phrase ran to the piece's end by itself, and the musician could set no boundary there, so the last boundary they set does not close the piece: after it the piece is unmarked (no `toEnd`). Only a boundary of theirs that lies at the piece's end itself keeps the last phrase closed, read so when the piece opens.
- **The way back:** when the old `phrases` held an edit or an anchor, it is kept as it was in `phrases.before25`: `{ "phrases": { the old object }, "anchored": { "observations": { "o_0001": "ph_…" }, "resumePoints": { "r_0001": "ph_…" } } }`. Nothing reads it; it is written back on every save, so a tool can restore the file of 1.x from it. A file with no edit and no anchor gets none.

A file of an earlier version has no labels; `labels` came to version 25 in place (0044), so a version 25 file written before it has none either and is read and written as it was (`Golden/v25-labels.motiff.json` has some).

Written again, the file has version 25 and `minReader` 25 (`Golden/v25-*`; `v25-anchors` has `before25`). The future file made while version 24 was today's (`Golden/v25-future.motiff.json`, version 25 with the phrases of version 24) is a shape no build wrote and is refused as damaged.

### From version 23 (and 16 to 22) to 24

Nothing is converted: a file of version 23 or earlier has no segments and no sound of a recording, so its recordings open as recorded with nothing saved; an earlier file is converted to 23 first, as below. Written again, it is the same file with version 24 and `minReader` 18 (`Golden/v24-*`). The future file made while version 23 was today's (`Golden/v24-future.motiff.json`, version 24 with `minReader` 18) now opens to be worked on and saved, its unknown fields, setting and operation kept.

### From version 22 (and 16 to 21) to 23

Nothing is converted: a file of version 22 or earlier has no door «Сам», so its places open as before; an earlier file is converted to 22 first, as below. Written again, it is the same file with version 23 and `minReader` 18 (`Golden/v23-*`). The future file made while version 22 was today's (`Golden/v23-future.motiff.json`, version 23 with `minReader` 18) now opens to be worked on and saved, its unknown fields, setting and operation kept.

### From version 21 (and 16 to 20) to 22

Nothing is converted: a file of version 21 or earlier has no path, so the piece opens with no place remembered; an earlier file is converted to 21 first, as below. Written again, it is the same file with version 22 and `minReader` 18 (`Golden/v22-*`). The future file made while version 21 was today's (`Golden/v22-future.motiff.json`, version 22 with `minReader` 18) now opens to be worked on and saved, its unknown fields, setting and operation kept.

### From version 20 (and 16 to 19) to 21

Nothing is converted: a file of version 20 or earlier has no guitar draft, so every draft opens as before; an earlier file is converted to 20 first, as below. Written again, it is the same file with version 21 and `minReader` 18 (`Golden/v21-*`). The future file made while version 20 was today's (`Golden/v21-future.motiff.json`, version 21 with `minReader` 18) now opens to be worked on and saved, its unknown fields, setting and operation kept.

### From version 19 (and 16 to 18) to 20

Nothing is converted: a file of version 19 or earlier has no `frameReference` or `frameEntered`, so a recording's notes open on the bars kept, as before; an earlier file is converted to 19 first, as below. Written again, it is the same file with version 20 and `minReader` 18 (`Golden/v20-*`). The future file made while version 19 was today's (`Golden/v20-future.motiff.json`, version 20 with `minReader` 18) now opens to be worked on and saved, its unknown fields, setting and operation kept.

### From version 18 (and 16, 17) to 19

Nothing is converted: a file of version 18 or earlier has no «Ноты крупнее» step, so the piece opens at the A4 layout; a version 17 or 16 file is converted to 18 first, as below. Written again, it is the same file with version 19 and `minReader` 18 (`Golden/v19-*`). The future file made while version 18 was today's (`Golden/v19-future.motiff.json`, version 19 with `minReader` 18) now opens to be worked on and saved, its unknown fields, setting and operation kept.

### From version 17 (and 16) to 18

One thing is converted: a `phrases.granularity` override is dropped (the piece's phrase level is gone; the score shows every level), and an unknown setting or variation operation is kept as in a file of version 18, since versions 16 and 17 share its layout ("Unknown values"); in a file of version 15 or earlier it stays damage. Written again, it is the same file with version 18 and `minReader` 18 (`Golden/v18-*`).

### From version 16 to 17

Nothing is converted: a version 16 file has no drafts and no piece that is only a recording, and everything else reads as it is. Written again, it is the same file with version 17. An unknown value in a version 16 file is kept as in a version 17 file, as the builds that read version 16 kept it ("Unknown values").

### From version 15 (and earlier) to 16

| Version 15 | Version 16 |
| --- | --- |
| `source`, `fileName` | the working notes `n_1`: `music` (left out when `source` is empty: a PDF piece, no Notes) |
| `scan` (`engine`, `confirmedBars`, `pages`, `from`, `at`) | `n_1`: `provenance` `{ "op": "pdfRecognition", "from": [from], "engine", "at" }` and `scan` `{ confirmedBars, pages }` |
| `transcription` (`engine`, `bars`, `seams`, `sentFromMs`, `from`, `at`) | `n_1`: `provenance` `{ "op": "audioRecognition", … }` and `transcription` `{ bars, seams, sentFromMs }` |
| neither | `n_1`: `provenance` `{ "op": "import", "from": ["src_file"] }` when the file is a MIDI or MusicXML file by its name, else `"from": []` |
| `edits`, `check` | `n_1`: `edits`, `check` |
| `documentPages` | `n_1`: `pageMap` `{ "original": "src_pdf", "starts" }` |
| `readFrom` `{ project, pages }` | `n_1`: `provenance.from` `[{ "original": "src_pdf", "project" }]` and `pageMap` `{ "original": "src_pdf", "project", "starts" }` |
| `document`, `documentMarks` | the original `src_pdf`: `data`, `marks` |
| `originals` | `originals`, with every original the piece's data shows written out: `src_pdf` for `document`; `src_file` for a piece imported from a MIDI or MusicXML file; each recording or MIDI version under its own id (audio kept `device`, MIDI kept `file`); `addedAt` the project's `createdAt` (a version's `at` when it has one) |
| `performances[]` | Notes after `n_1`, with their id and `name`: `midi` as `music`; `engine`, `from`, `at` in `provenance`; the rest in `performance` |
| `partOf`, `editsOff`, `tempo`, `metadata`, `motifs`, `variations`, `observations`, `phrases`, `marks`, `bookmarks`, `resumePoints`, `assembly`, `settings` | the same, in `workspace`; `workspace.working` is `n_1` when there are notes |
| an idea with a variation | the same, with `"notes": "n_1"` |
| a correction | the same, the player's, alone (no `group`, no `origin`) |

`from[].sha256` is the original's fingerprint as the file knew it, left out when it did not; nothing is worked out on reading. A piece whose PDF was replaced before version 16 («Заменить PDF» with notes) keeps `from` pointing to `src_pdf` without a fingerprint, so its state cannot be told; a PDF fingerprinted since then shows "here".

### Versions before 15

The rules for the versions before 15, in addition to the earlier ones kept in `ProjectFile.Version`'s comment:

| Versions | What the reader does |
| --- | --- |
| 15 without `metadata` | Written before the library kept a title, composer and tags: none; the card shows the file's title and composer, or its name. |
| 15 without `originals` | Written before version 0.3, or written again by a version 0.2 build: the originals the piece's own data shows (see the table above), without fingerprints or marks. |
| 15 without `folder` | Written before version 0.5, or written again by an earlier build: the originals say nowhere where they were in a folder; a fresh look at the folder links them by fingerprint (`LibraryRelink`). |
| < 15 | No assembly. |
| < 14 | No corrections that add a note. |
| < 13 | No performances; no `Performance` flags. |
| 12 without `transcription.seams` | The recording went in one part, or was transcribed before seams were kept: no `PartSeam` flags. |
| < 12 | No marks, bookmarks (the four built-in categories only) or overrides. `check` is null until the project is opened, then worked out from the piece and the scan's confirmed bars. |
| 12 without `phrases.short` / `phrases.sentences` | Written before the three phrase levels ([0018](architecture/adr/0018-redesign.md), section 3): the Short and Sentence levels have no edits, so the engine suggests them. The score shows every level; a `phrases.granularity` override is dropped on reading (version 18). |
| 8–11 | Each session becomes a resume point with the same number (`s_0001` → `r_0001`), named by the session's task, at its passage, with the session's `lastActive`; its intent is dropped. |
| 6–11 | Observations lose `sessionId`; `factId` is absent. |

Pencil marks saved on the device before version 12 (the `motiff-lab-pencil` IndexedDB database, [0015](architecture/adr/0015-ipad-app.md)) are taken into the project the first time its score is shown and then forgotten on the device.

### The copies of earlier files

Before the iPad first writes a piece in a version an earlier build cannot save, it keeps the file as that build left it (Andrei's answers of 2026-12-22, 2026-12-25 and 2026-12-29; version 29 converts nothing and has no such step; `EarlierCopies` in `src/ipad/App/MotiffLab/Platform`). There is a folder for each such step, beside the project files (`Documents/…`, or `Documents/Test/…` for the Test environment):

| Folder | What is copied there |
| --- | --- |
| `Before 2.0` | a file whose `version` is below 25, which no build of 1.x opens once it is written again |
| `Before 1.28` | a file of version 25 or 26, which the builds up to 1.27 open only for reading once it is written again |
| `Before 1.32` | a file of version 27, which build 1.31 opens only for reading and the builds before it not at all once it is written again |

A file goes to the folder of the first step it is before, byte for byte and under its own name; its `version` is read from the file's head. It is done each time the library lists the folder, which at launch comes before a piece opens or a sync pass runs, and again at the start of every sync pass.

- **Once:** a file that has a copy of its name in that folder is never copied there again, and the copy is never written, moved or deleted by the app, whatever happens to the file later.
- **Beside the files, in the Files app:** the musician, or a rollback, can take a copy back by hand (move it to the projects folder with the earlier build installed). The library lists only the project files of the folder itself, so the copies are no pieces; the sync never reads or sends them; they are in the iPad's backups as the project files are.
- **Not covered:** a copy another device saved online with an earlier build and this iPad fetches is written here in today's version at once (the original stays on the device that made it, which keeps its own copy when it is updated); a file whose copy cannot be made (no room) is still saved.
- `phrases.before25` inside the file ("From version 24 (and earlier) to 25") keeps only the old phrasing; the copy is the whole file.

### Older builds

Builds 1.32 to 1.39 open a version 29 file read-only, as `minReader` 28 lets them: they show and play the piece and its drafts by their written names, do not show what other musicians marked, and never save or send the file, so nothing of it is lost (checked on 2027-01-01 with 1.38's music-core, the tag `v1.38`, on `Golden/v29-received.motiff.json` and a file with `given`: each written back holds the same as the file read). Every piece with neither stays a file of version 28, which they go on changing. What was changed there before such a file came waits for the update ("Sync").

Builds up to 1.30 refuse a version 28 file as one of a later version (`minReader` 28, 0048), as builds of 1.x do a version 25 one, below: the file here and the copy online stay as they are. Build 1.31 opens it read-only.

The build of version 26 (1.25 to 1.27) opens a version 27 file read-only, as `minReader` 25 lets it: it shows and plays the piece on lines of its own, keeps `layout` as an unknown field of the Notes, writes it back where it stood and never saves the file (checked on 2026-12-25 with 1.27's music-core, the tag `v1.27`, on every `Golden/v27-*.motiff.json`: each file written back holds the same as the file read). So it never loses the lines; `minReader` is not raised. One exception: a recording written on Notes whose first bar is in a signature the player cannot pick (12/8, or a bar printed longer than its signature) is a file those builds call damaged, as they did with their own; this one reads both.

The build of version 25 (1.24) opens a version 26 file read-only, as `minReader` 25 lets it: it shows and plays the piece, keeps `ownReading` as an unknown field of the workspace, writes it back where it stood and never saves the file (checked on 2026-12-23 with 1.24's music-core on `Golden/v26-own-reading.motiff.json`: the file written back is the same, byte for byte). So it never loses what the musician set; `minReader` is not raised.

A build of 1.6 to 1.23 refuses a version 25 file as one of a later version (`minReader` 25, 0043): it would otherwise show phrases it found over a file whose `phrases` are the musician's own. It never changes or replaces such a file, on the device or online (checked on 2026-12-22 against the tag `v1.23`, the last build of 1.x, and its music-core run on a version 25 file with `toEnd`):

- **Reading:** `ProjectFile.Read` throws on `minReader` above its own version before it reads any other field, and every call that takes a project file reads it first (`project.summary`, `project.drafts`, `project.metadata`, `project.online`, `project.pulled`, `project.resolve` with the file as "here", "online" or "base", `project.join`, `open`): each answered an error and no file. The iPad of 1.x writes a project file only from such an answer or from an open piece (`project.save`), so it has nothing to write.
- **The library:** a file whose summary cannot be read is not opened, and nothing deletes it but the musician's own Delete, which then cannot delete the online copy either (the piece's id is not known).
- **The sync** (`CloudSync` of 1.x): a version 25 file here is skipped by the pass; a version 25 copy online is fetched and then refused, so the file of 1.x here stays as it is, on every pass, and a piece changed on both sides is not merged. A file of 1.x goes online only with the ETag that iPad last saw (`If-Match`), or as a new piece, and the API answers 412 where the copy online changed or exists, so it never writes over a version 25 copy. The API reads only the envelope and stores the bytes as sent.
- **What the musician sees on 1.x:** such a piece does not open («Обновите приложение»), and changes made there to its 1.x file stay on that iPad until it is updated; then 2.0 merges them. After going back to 1.x on an iPad whose pieces 2.0 already saved, a piece whose online copy is still 1.x's is fetched again as a second file beside the version 25 one.

A build of 1.6 to 1.19 opens a version 24 file read-only, as `minReader` 18 lets it: it shows and plays the piece, keeps a recording's `segments` and `sound` as unknown fields of the recording's entry (and of its tombstone), writes them back where they stood and never saves the file (checked with 1.19's music-core on `Golden/v24-recording-work.motiff.json`: the file written back is the same, byte for byte). Neither is read as the marks on a PDF's pages, which is why they are not named `marks`. So an older build never loses them; `minReader` is not raised.

A build of 1.6 to 1.17 opens a version 23 file read-only, as `minReader` 18 lets it: a place whose doors include `tryFirst` is kept whole as an unknown place of the path (`PathDoor`, "Unknown values"), the other places show as before, and the file is written back as it came and never saved (checked with 1.17's music-core on `Golden/v23-path.motiff.json`). So an older build never loses the door «Сам»; `minReader` is not raised.

A build of 1.6 to 1.15 opens a version 22 file read-only, as `minReader` 18 lets it: it shows and plays the piece, keeps `path` as an unknown field of the workspace, writes it back as it came and never saves the file (checked with 1.15's music-core on `Golden/v22-path.motiff.json`). The path a 1.16 build kept is so never lost by an older one, which can change nothing of such a project until it is updated.

A build of 1.6 to 1.8 opens a version 21 file read-only, as `minReader` 18 lets it: a guitar draft with no «другая струна» shows as a draft of its notes, its `guitar` kept as an unknown field of the draft; a draft with a `string` step is kept whole as an unknown one; both are written back as they were, and the file is never saved. Andrei's answer 2 of the 1.9 plan («1.8 не откроет проект с гитарным черновиком») is met so: 1.8 shows such a project but can change nothing of it.

A build of 1.6 opens a version 19 file read-only, as `minReader` 18 lets it ("Files of a later version"): it shows and plays the piece at the A4 layout, keeps `largerNotes` as an unknown field of the workspace and never saves the file. A build before 1.6 refuses it, as it refuses version 18.

A build before 1.6 refuses a version 18 file with "This project was saved by a newer version of Motiff Lab"; from version 18 on, a later version that keeps `minReader` 18 opens read-only in 1.6 rather than being refused.

A build before 1.1 refuses a version 17 file the same way ([0034](architecture/adr/0034-drafts.md), section 7), whether it holds drafts, a piece that is only a recording or neither; the API needs no release for it.

A build before 0.6 refuses a version 16 file with "This project was saved by a newer version of Motiff Lab", so the web, the iPad and the API are released together ([0026](architecture/adr/0026-project-continuity.md), section 3; 0030, section 7). The API checks only the envelope (`format`, `version`, `id`, size, quota; 0026 S2) and stores the bytes it was sent, so a later version needs no API release.

## Unknown values

A later build can add a value to an enum while the file keeps its version ([0026](architecture/adr/0026-project-continuity.md), S6). A reader that does not know the value keeps the entity holding it as an unknown entity (`UnknownEntity`, with the enum's type name), out of the project's lists: it takes no part in playback, analysis or variations, and an app never meets it. The writer puts it back unchanged at the place it had in its array, so a file read and written with no change keeps every entity in the same order.

- **Only a value that is a name** (ASCII letters and digits, starting with a letter) and only in a file of the reader's layout (version 16 to 24, which share it). In an older file, or for any other text, the field is damaged: the builds that wrote an older file knew no value this one does not.
- **The entities kept so**: an original (`originals`), a Notes this build cannot open (`notes`, see "Notes"), a motif (`motifs`), a variation (`variations`), an idea (`observations`), a stroke (`marks.ink`, an original's `marks.ink`), a highlight (`marks.highlights`), a bookmark category (`bookmarks.categories`), a resume point (`resumePoints`), a Check flag (`check`), a draft (`drafts`, version 17) and a place of the path (`path`, version 22), whatever the depth of the value inside it.
- **What goes with it.** A motif and its variations are kept or left unknown together. A bookmark in an unknown category of the player's own is left unknown with it.
- **Built-in categories** are always there (#364). One with an unknown ink is kept unknown and written back as it was, and stands in under the name the file gives it, in the built-in's own ink (an app never shows an ink it does not have): its bookmarks are read as known, bookmarks can be added to it and moved into it (removing a category moves its bookmarks to Practise). Once the player renames it, the renamed one takes its place.
- **New ids** for bookmarks, categories, resume points, ideas, highlights and Notes pass the unknown ones by, and a bookmark is never added under the id of an unknown one (#364). A new working motif of the facade passes the unknown motifs by too (#821). An entity an app makes with the id of an unknown one takes its place: the unknown one is not written, and neither is what went with it.
- **Owned entities** (a variation of its motif, a bookmark of its category) are taken only by a known one with the same id and the same owner (#364): one of another owner never drops it. The facade never makes a variation with the id of an unknown one (its working variation passes them by, #821); one made so by a project built another way is written under the next id free of both, so no two variations of the file share one.
- **Still damaged**: an unknown value in a note correction's values or hand, in the compared notes' `performance` or in the assembly, since keeping those aside would change the notes that sound (Andrei, #313); an unknown `Overlay` or Keep choice; in a file of version 15 or earlier, an unknown per-piece setting or variation operation.
- **Settings and operations (version 18, #314)**: in a file of version 16 or later, a setting id this build does not know, or a piece setting with a text value it does not allow, is kept and written back with the overrides, and dropped once the player sets that setting; a value that is not text is damage. A variation with a step of an operation this build does not know is kept whole as an unknown entity (type `VariationOperation`) and written back; the facade answers its id in `newerVariations` (an idea's, in `newerIdeas`), and no app shows it.
- **Unknown fields** are kept at the top level, in `workspace`, in each Notes, each original, each provenance and (version 18) each motif, variation, idea, bookmark, category, resume point, draft and the settings, and written back after the known fields in the order they came; elsewhere they are dropped on writing, except inside an entity kept whole as unknown. An unknown `op` keeps its provenance whole.

A file written by a newer version is refused with "This project was saved by a newer version of Motiff Lab", in Russian «Этот проект сохранён более новой версией Motiff Lab» (#363): the facade answers it in the language of the request.
