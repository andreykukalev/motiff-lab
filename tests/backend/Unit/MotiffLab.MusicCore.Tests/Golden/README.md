# Golden project files

What today's reader and writer (`src/backend/MotiffLab.MusicCore/Projects/ProjectFile.cs` and `Projects/File/`, project file version 27) do with
files of earlier, current and later versions (task #293; basis rules S6 and S7 and pre-build checks 1 and 2 of the
project-continuity council, 2026-11-08), with the tolerant reader for enum values (#313). The tests are
`ProjectFileGoldenTests.cs` and `AnalysisParityTests.cs` in this folder.

## The files

| File | Version | Where it came from |
| --- | --- | --- |
| `v12-paterlini-all-my-joy.motiff.json` | 12 | A project Andrei made in the app from a transcription (transkun 2.0.1): one motif over bar 1, two resume points, no bars worked out. |
| `v12-einaudi-santiago.motiff.json` | 12 | A project Andrei made from a transcription, with the bars and the beat-by-beat tempo worked out for it (0016), one resume point, no motifs. |
| `v12-*.written.motiff.json` | 27 | What today's writer makes of each version 12 file. |
| `v15-worked.motiff.json` | 15 | Written by today's writer from a project built in code on the minuet fixture (`Import/MusicXml/Fixtures/importer-grand-staff.musicxml`), so that it holds every kind of entity a note piece can keep, see below. |
| `v15-originals.motiff.json`, `v15-originals-online.motiff.json` | 15 | Written by version 0.3 (`Projects/PieceOriginalTests.cs`): a PDF read by the scan server with a recording version, with the originals' descriptions, fingerprints, the web's holding marks and the `from`/`at` links, as kept on the device and as sent online (no PDF). Version 0.2's reader, built from the tag `v0.2`, opened both, opened their notes and wrote them back (2026-11-12, see "Version 0.2 reads version 0.3's files"). |
| `v15-photos-parts.motiff.json` | 15 | Written by version 0.4 (`Projects/PhotosAndPartsFormatTests.cs`): a waltz made from pages 6–7 of a photographed songbook, its two photos as a PDF (`kind: images`), read page by page with the scan server's report on each (`scan.pages`), the dim second page's bars flagged `PageQuality`, `partOf` naming the songbook's original, and a stroke in the left margin (`margin`). Versions 0.2 and 0.3, built from their tags, opened it, opened its notes and wrote it back (2026-11-12, see "Versions 0.2 and 0.3 read version 0.4's files"). |
| `v15-edits-meters.motiff.json` | 15 | Written by version 0.5 (`Projects/EditsAndMetersFormatTests.cs`): a synthetic recording heard (four bars of 4/4, then four of 7/8, generated in code) with its bars changing signature (`transcription.bars.meters`), where the stretch heard started in the recording file (`transcription.sentFromMs`), one correction and the corrections turned off (`editsOff`). |
| `v15-linked-pdf.motiff.json`, `v15-folder-notes.motiff.json` | 15 | Written by version 0.5 (`Projects/LinkedOriginalsFormatTests.cs`, «Импорт папки»): a PDF piece whose PDF stays in the player's folder (`kept: link`, `folder`, held by the iPad, no notes and no PDF in the file, with a title, composer, tags and a playlist), and a MusicXML score imported from a folder (`folder` on `src_file`) with its PDF linked beside it. See "Versions 0.2 to 0.4 read version 0.5's linked originals". |
| `v15-pdf-online.motiff.json` | 15 | Written by version 0.5 (`Projects/PdfPiecesOnlineTests.cs`): the online copy of a piece that is only a PDF (0026 C3 amended 2026-11-12): no notes and no PDF, its title, composer, tags and playlist, the PDF's description with its fingerprint held by the iPad, and a bookmark on its page 2. Versions 0.2 to 0.4 refuse it as damaged (see below). |
| `v16-future.motiff.json` | 16 | Made while version 15 was today's: the version 15 file with the version raised to 16, one unknown top-level field (`future`), one unknown field in an entity (`motifs[0].future`) and the value `FutureValue` in one place for each of the 24 enum types the reader names (council fact V28). A test checks that it is exactly that. Now that version 16 is today's, it is a file of this version in the layout of version 15, and damaged. |
| `v16-worked.motiff.json` | 16 | What versions 0.6 to 1.0 made of `v15-worked.motiff.json`, an input since version 17: the same project in the three layers of 0030. Laid out at the top level again (`Projects/LegacyFile.cs`), it is the version 15 file, field for field and in its order, but for the originals' descriptions version 16 writes for every original. |
| `v16-edits-meters`, `v16-photos-parts`, `v16-linked-pdf`, `v16-folder-notes`, `v16-originals`, `v16-originals-online`, `v16-pdf-online` (`.motiff.json`) | 16 | What versions 0.6 to 1.0 made of the project of the `v15-` file of the same name; inputs since version 17. |
| `v16-sources.motiff.json` | 16 | Written by version 0.6 (`Projects/OriginalOperationsTests.cs`, until v1.1 `SourceOperationsTests.cs`): a PDF read by the scan server, a second PDF added beside it with its bytes (`src_pdf_2`), read again into other Notes that were made the working ones (`n_2`), the notes until then kept as other Notes with their correction and `fileName` (`n_1`), hidden from the switch, and the first PDF removed: its tombstone with its page bookmark. |
| `v16-variants.motiff.json` | 16 | Written by version 0.6 (`Assistant/VariantRecordTests.cs`): the first twelve bars of Für Elise as a MIDI piece, two variants of bars 5–8 kept as ideas with their records (`provenance`, "op": "variation": the chip, the seed, the parent, one bar added, the notes under each as they were), the second taken into work as a carry from `variant:o_0002` and made notes, with the notes before the assembly. |
| `v17-future.motiff.json` | 17 | Made while version 16 was today's: the version 16 file with the version raised to 17, unknown fields at the top level (`future`), in the workspace (`workspace.future`) and in an entity (`workspace.motifs[0].future`), and the value `FutureValue` in the same 24 places in the layout of version 16. A test checks that it is exactly that. Now that version 17 is today's, it is a file of this version, damaged by its values on the notes that sound. |
| `v17-worked.motiff.json`, `v17-edits-meters`, `v17-photos-parts`, `v17-linked-pdf`, `v17-folder-notes`, `v17-originals`, `v17-originals-online`, `v17-pdf-online`, `v17-sources`, `v17-variants` (`.motiff.json`) | 17 | What today's writer makes of the project of the `v16-` file of the same name (and of its `v15-` file, where there is one): the `v16-` file with the version raised to 17 and nothing else. |
| `v17-recording.motiff.json` | 17 | Written by version 1.1 (`Projects/RecordingPieceFormatTests.cs`, finding 29): a piece that is only a recording added as it is, kept on the iPad, with no notes. Raised to version 16 it is damaged. |
| `v17-drafts.motiff.json` | 17 | Written by version 1.1 (`Projects/DraftsFormatTests.cs`, ADR 0034): a MIDI piece built in code with two drafts: places of the notes with a variant heard in a recording (its stretch, an anchor), of another piece's melody and a bridge with a pencil note, a left hand on the shelf, and a step of each kind. A draft with an unknown value is kept whole as unknown. |
| `v18-future.motiff.json` | 18 | Made while version 17 was today's: the version 17 file with the version raised to 18 and the same unknown fields and values as `v17-future.motiff.json`. A test checks that it is exactly that. It has no `minReader`, which every file of version 18 has, so today it is damaged. |
| `v18-worked.motiff.json`, `v18-edits-meters`, `v18-photos-parts`, `v18-linked-pdf`, `v18-folder-notes`, `v18-originals`, `v18-originals-online`, `v18-pdf-online`, `v18-sources`, `v18-variants`, `v18-recording`, `v18-drafts` (`.motiff.json`) | 18 | What version 1.6 made of the `v17-` file of the same name: the version raised to 18, `minReader` 18 and the `phrases.granularity` override dropped (#314, #315); inputs since version 19. |
| `v18-rekeyed.motiff.json`, `v18-anchors.motiff.json` | 18 | What version 1.6 made of `v18-edits-meters.motiff.json` with the numbered id `p_0003`, re-keyed (#317, 0026 C4), and of `v18-worked.motiff.json` with its idea and resume point attached to one phrase anchor (#318); inputs since version 19. |
| `v19-future.motiff.json` | 19 | Made while version 18 was today's: `v18-worked.motiff.json` with version 19 and `minReader` 18, unknown fields at the top level, in the workspace, in the first motif, variation, idea and resume point and in a bookmark category, an unknown setting `future.setting` and the operation `V99` in a step of the second variation. A test checks that it is exactly that. Now that version 19 is today's, it opens to be saved, every unknown kept and written back whole. |
| `v19-worked.motiff.json`, `v19-edits-meters`, `v19-photos-parts`, `v19-linked-pdf`, `v19-folder-notes`, `v19-originals`, `v19-originals-online`, `v19-pdf-online`, `v19-sources`, `v19-variants`, `v19-recording`, `v19-drafts`, `v19-rekeyed`, `v19-anchors` (`.motiff.json`) | 19 | What version 1.7 made of the `v18-` file of the same name (and of the earlier ones, where there are): the version raised to 19 and nothing else; none of them has a «Ноты крупнее» step (`largerNotes`, `Projects/LargerNotesFormatTests.cs`); inputs since version 20. |
| `v20-future.motiff.json` | 20 | Made while version 19 was today's: `v19-worked.motiff.json` with version 20, `minReader` 18 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. Now that version 20 is today's, it opens to be saved, every unknown kept and written back whole. |
| `v20-worked.motiff.json`, `v20-edits-meters`, `v20-photos-parts`, `v20-linked-pdf`, `v20-folder-notes`, `v20-originals`, `v20-originals-online`, `v20-pdf-online`, `v20-sources`, `v20-variants`, `v20-recording`, `v20-drafts`, `v20-rekeyed`, `v20-anchors` (`.motiff.json`) | 20 | What version 1.8 made of the `v19-` file of the same name (and of the earlier ones, where there are): the version raised to 20 and nothing else; none of them has a frame from the Notes (`frameReference`, `frameEntered`; see `v20-frame`). Inputs since version 21. |
| `v20-frame.motiff.json` | 20 | Written by version 1.8 (`Projects/RecordingFrameFormatTests.cs`, decision record 0037): four bars of a march heard in a recording (synthetic, generated in code) whose bars were taken from Notes since removed (`n_2`), with every field of the frame: `frameReference` (the Notes' fingerprint and name, two anchors, a bar outside the Notes, an inserted bar «2а», the share matched, a transposition, the bars laid by the player's metre, a key, each bar's rhythm or none, two grey notes) and `frameEntered` (signature, tempo, pickup), on the Notes entry after `transcription`, where builds 1.6 and 1.7 keep a Notes' unknown fields whole. It fixes the encoding byte for byte. |
| `v21-future.motiff.json` | 21 | Made while version 20 was today's: `v20-worked.motiff.json` with version 21, `minReader` 18 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. Now that version 21 is today's, it opens to be saved, every unknown kept and written back whole. |
| `v21-worked.motiff.json`, `v21-edits-meters`, `v21-photos-parts`, `v21-linked-pdf`, `v21-folder-notes`, `v21-originals`, `v21-originals-online`, `v21-pdf-online`, `v21-sources`, `v21-variants`, `v21-recording`, `v21-drafts`, `v21-rekeyed`, `v21-anchors`, `v21-frame` (`.motiff.json`) | 21 | What versions 1.9 to 1.15 made of the `v20-` file of the same name (and of the earlier ones, where there are): the version raised to 21 and nothing else; none of them has a guitar draft (see `v21-guitar`). Inputs since version 22. |
| `v21-guitar.motiff.json` | 21 | Written by version 1.9 (`Projects/GuitarDraftFormatTests.cs`, decision record 0038, section 8): a synthetic two-bar line in a guitar draft at «Мелодия и бас» with the capo on fret 2 as asked, each note's string and fret as the engine chose them and two «другая струна» steps, one in a group, proposed by the assistant. It fixes the encoding byte for byte. An input since version 22. |
| `v22-future.motiff.json` | 22 | Made while version 21 was today's: `v21-worked.motiff.json` with version 22, `minReader` 18 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. Now that version 22 is today's, it opens to be saved, every unknown kept and written back whole. |
| `v22-worked.motiff.json`, `v22-edits-meters`, `v22-photos-parts`, `v22-linked-pdf`, `v22-folder-notes`, `v22-originals`, `v22-originals-online`, `v22-pdf-online`, `v22-sources`, `v22-variants`, `v22-recording`, `v22-drafts`, `v22-rekeyed`, `v22-anchors`, `v22-frame`, `v22-guitar` (`.motiff.json`) | 22 | What versions 1.16 and 1.17 made of the `v21-` file of the same name (and of the earlier ones, where there are): the version raised to 22 and nothing else; none of them has a path (see `v22-path`). Inputs since version 23. |
| `v22-path.motiff.json` | 22 | Written by version 1.16 (`Projects/PathFormatTests.cs`, decision record 0040): `v22-edits-meters.motiff.json` with two places of the path memory (`workspace.path`): its opening heard whole and taken «Как сыграть», then its first 7/8 bars opened «Понять». It fixes the encoding byte for byte; an input since version 23. See "Version 1.15 reads version 1.16's files". |
| `v23-future.motiff.json` | 23 | Made while version 22 was today's: `v22-worked.motiff.json` with version 23, `minReader` 18 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. Now that version 23 is today's, it opens to be saved, every unknown kept and written back whole. |
| `v23-worked.motiff.json`, `v23-edits-meters`, `v23-photos-parts`, `v23-linked-pdf`, `v23-folder-notes`, `v23-originals`, `v23-originals-online`, `v23-pdf-online`, `v23-sources`, `v23-variants`, `v23-recording`, `v23-drafts`, `v23-rekeyed`, `v23-anchors`, `v23-frame`, `v23-guitar` (`.motiff.json`) | 23 | What versions 1.18 and 1.19 made of the `v22-` file of the same name (and of the earlier ones, where there are): the version raised to 23 and nothing else; none of them has a recording's segments or sound (see `v24-recording-work`). Inputs since version 24. |
| `v23-path.motiff.json` | 23 | Written by version 1.18 (`Projects/PathFormatTests.cs`, decision record 0040 as amended for «Сам»): `v22-path.motiff.json` with version 23 and the door «Сам» (`tryFirst`) passed last on its first 7/8 bars. It fixes the encoding byte for byte; an input since version 24. See "Version 1.17 reads version 1.18's files". |
| `v24-future.motiff.json` | 24 | Made while version 23 was today's: `v23-worked.motiff.json` with version 24, `minReader` 18 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. Now that version 24 is today's, it opens to be saved, every unknown kept and written back whole. |
| `v24-worked.motiff.json` (was: what the writer of version 24 made), `v24-edits-meters`, `v24-photos-parts`, `v24-linked-pdf`, `v24-folder-notes`, `v24-originals`, `v24-originals-online`, `v24-pdf-online`, `v24-sources`, `v24-variants`, `v24-recording`, `v24-drafts`, `v24-rekeyed`, `v24-anchors`, `v24-frame`, `v24-guitar`, `v24-path` (`.motiff.json`) | 24 | What the writer of version 24 made of the `v23-` file of the same name: the version raised to 24 and nothing else. Inputs since version 25. |
| `v24-recording-work.motiff.json` | 24 | Written by version 2.0 (`Projects/RecordingWorkFormatTests.cs`, decision record 0042): a piece that is only its recordings, the first with two saved segments, a mark at a point and a changed sound (`segments`, `sound`, the last fields of its entry in `originals`), a second whose length is not known, with a mark far into it and a fine tuning, and a third removed, its segment and sound on its tombstone after `removed`. It fixes the encoding byte for byte. See "Version 1.19 reads version 2.0's files". |
| `v25-future.motiff.json` | 25 | Made while version 24 was today's: `v24-worked.motiff.json` with version 25, `minReader` 18 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. It pictured a version 25 that kept the phrases of version 24; version 25 replaced them with the musician's own (decision record 0043), so it has today's version in a shape no build wrote and is refused as damaged. |
| `v25-worked.motiff.json`, `v25-edits-meters`, `v25-photos-parts`, `v25-linked-pdf`, `v25-folder-notes`, `v25-originals`, `v25-originals-online`, `v25-pdf-online`, `v25-sources`, `v25-variants`, `v25-recording`, `v25-recording-work`, `v25-drafts`, `v25-rekeyed`, `v25-anchors`, `v25-frame`, `v25-guitar`, `v25-path` (`.motiff.json`) | 25 | What the writer of version 25 made of the `v24-` file of the same name; inputs since version 26: version 25, `minReader` 25, and the phrases read as the musician's own (0043): the boundaries they set become `phrases.ends`, the found ones and the anchors are gone, and what the file held is kept in `phrases.before25` where it held an edit or an anchor (`v25-anchors`). |
| `v25-phrases.motiff.json` | 25 | Written by version 2.0 (`Projects/OwnPhrasesFormatTests.cs`, decision record 0043): a piece with the musician's phrases, a divided phrase, names of a phrase and a part and the place stopped at. It fixes the encoding byte for byte. |
| `v25-labels.motiff.json` | 25 | Written by version 2.0 (`Projects/LabelsFormatTests.cs`, decision record 0044): a piece with the musician's labels, two on one place. It fixes the encoding of `workspace.labels` byte for byte. |
| `v26-future.motiff.json` | 26 | Made while version 25 was today's: `v25-worked.motiff.json` with version 26, `minReader` 25 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. Now that version 26 is not a later one, it opens to be saved, every unknown kept and written back whole. |
| `v26-worked.motiff.json`, `v26-edits-meters`, `v26-photos-parts`, `v26-linked-pdf`, `v26-folder-notes`, `v26-originals`, `v26-originals-online`, `v26-pdf-online`, `v26-sources`, `v26-variants`, `v26-recording`, `v26-recording-work`, `v26-drafts`, `v26-rekeyed`, `v26-anchors`, `v26-frame`, `v26-guitar`, `v26-path`, `v26-phrases`, `v26-labels` (`.motiff.json`) | 26 | What the writer of version 26 made of the `v25-` file of the same name; inputs since version 27: the version raised to 26 and nothing else; none of them has a reading of the musician's (see `v26-own-reading`). |
| `v26-own-reading.motiff.json` | 26 | Written by version 2.0 (`Projects/OwnReadingFormatTests.cs`, decision record 0046): a piece with chords, keys and sections the musician set, one section without a name. It fixes the encoding of `workspace.ownReading` byte for byte. See "Version 1.24 reads version 26's files". |
| `v26-long-bars.motiff.json` | 26 | Written by the music-core of the tag `v1.27` from a made-up piece of six printed bars, two of them longer than 4/4 (`Projects/LongBarsFormatTests.cs`, decision record 0047 section 8): with phrases, marks, strokes, bookmarks, Check flags, a recording's bars and a draft on the parts that build counted them as. An input: it is never written again. |
| `v27-future.motiff.json` | 27 | Made while version 26 was today's: `v26-worked.motiff.json` with version 27, `minReader` 25 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. It opens to be saved, every unknown kept and written back whole as today's version. |
| `v27-worked.motiff.json`, `v27-edits-meters`, `v27-photos-parts`, `v27-linked-pdf`, `v27-folder-notes`, `v27-originals`, `v27-originals-online`, `v27-pdf-online`, `v27-sources`, `v27-variants`, `v27-recording`, `v27-recording-work`, `v27-drafts`, `v27-rekeyed`, `v27-anchors`, `v27-frame`, `v27-guitar`, `v27-path`, `v27-phrases`, `v27-labels`, `v27-own-reading` (`.motiff.json`) | 27 | What the writer of builds 1.28 to 1.31 made of the `v26-` file of the same name: the version raised to 27 and nothing else; none of them has a layout (see `v27-layout`). |
| `v27-layout.motiff.json` | 27 | Written by build 1.28 (`Projects/LayoutFormatTests.cs`, decision record 0047): a piece on three bars a line, with the lines the app chose, those of its PDF with the size of its notes, and its own. It fixes the encoding of a Notes' `layout` byte for byte. See "Version 1.27 reads version 27's files". |
| `v28-future.motiff.json` | 28 | Made while version 27 was today's: `v27-worked.motiff.json` with version 28, `minReader` 25 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. It guessed a version 28 that kept the phrases of version 27, a shape no build wrote, so it is damaged now, as `v25-future` is. |
| The `v28-` file of every `v27-` name above, `v28-layout` too (`.motiff.json`) | 28 | What today's writer makes of it (decision record 0048): the version and `minReader` raised to 28, the phrases with a start and an end each, the resume points with `tempoShare`, and nothing else. |
| `v28-phrases-apart.motiff.json` | 28 | Made by hand from `v27-drafts.motiff.json` while version 27 was today's, for build 1.31 to read: three phrases with music between the first two (`spans`), a resume point with `tempoShare` and a trial of the first draft in its place (`tries`). An input, never written again: today's writer writes it back byte for byte (`Projects/PhrasesApartFormatTests.cs`). |
| `v29-future.motiff.json` | 29 | Made while version 28 was the newest: `v28-worked.motiff.json` with version 29, `minReader` 28 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that. Now that version 29 is read, it opens to be saved, every unknown kept, as the version 28 file it is: it holds nothing of version 29. |
| `v29-received.motiff.json` | 29 | Written by `Projects/ReceivedMarksTests.cs`: `v28-worked.motiff.json` with two layers of other musicians' marks (`received`, decision record 0051), one with a mark of each kind, one empty and unsigned. |
| `v30-future.motiff.json` | 30 | Today's future file: `v28-worked.motiff.json` with version 30, `minReader` 28 and the same changes as `v19-future.motiff.json`. A test checks that it is exactly that; it opens read-only and is written back whole. |
| `v1-worked.playlists.json` | playlists 1 | Not a project file: the playlists file of version 1.7 ([docs/playlists-file.md](../../../../../docs/playlists-file.md)), as today's writer makes three playlists, two with pieces and one empty (`Projects/Playlists/PlaylistsFileTests.cs`). |
| `v2-future.playlists.json` | playlists 2 | The same with version 2 (`minReader` 1) and unknown fields at the top and in a playlist. A test checks that it is exactly that; it opens read-only and is written back whole. |
| `v1-worked.observations.json` | observations 1 | Not a project file: the musician's own observations ([docs/observations-file.md](../../../../../docs/observations-file.md)), as today's writer makes two of them (`Assistant/Observations/ObservationsFileTests.cs`). |
| `v2-future.observations.json` | observations 2 | The same with version 2 (`minReader` 1) and unknown fields at the top and in an observation. A test checks that it is exactly that; it opens read-only and is written back whole. |
| `v1-worked.labels.json` | labels 1 | Not a project file: the words of the musician's labels ([docs/labels-file.md](../../../../../docs/labels-file.md)), as today's writer makes two of them (`Projects/LabelWordsTests.cs`). |
| `v2-future.labels.json` | labels 2 | The same with version 2 (`minReader` 1) and unknown fields at the top and in a word. A test checks that it is exactly that; it opens read-only and is written back whole. |

**Missing: versions 13 and 14.** No project files of those versions were supplied (Andrei has only version 12 files),
so there is no golden for them. A file of either version can be added here with the same test as the version 12 ones.

### The MIDI in the version 12 files is synthetic

Both projects were transcribed from recordings of copyrighted pieces, and this repository is public. Andrei decided
(2026-11-08) to keep every other field and replace the base64 MIDI in `source` with a synthetic one: a I–V–vi–IV
pattern in C major at 120 BPM in 4/4, three notes every four beats, in the original's ticks per quarter, from the
original's first note to its end, so that the motif over bar 1 and the transcription's bars still fit. Nothing of the
original's notes is kept. `synthetic_midi.py` made it and documents it; run on a golden file it changes nothing.

The file names (`fileName`) still name the pieces the projects were made from, as the app wrote them.

### What the version 15 file holds

Three motifs (a range in one hand, a range in both hands, picked notes; the three motif modes); eleven variations, one
for each of rhythm reshape (with Keep choices and a pending step), articulation, ornament (with a key in a minor
mode), accent shift, passing notes (with intervals), accompaniment pattern, density and rests, bass pattern, voicing
(with a scope), reharmonise and a hand edit (pending); an idea with the fact it came from; a note the player added;
ink in both tools, a margin note, a highlight, a fingering; a bookmark and a category of the player's own; a resume
point with a passage, overlays, hands and a loop; two Check flags; a settings override; a performance with dismissed
and taken bars and a merge record; an assembly journal with a carry, a note step and a transpose step, applied, with
the notes before it.

Not in it: a PDF (`document`, `documentMarks`, `documentPages`, `readFrom`), a scan and a transcription, which are other
kinds of piece; the Einaudi file holds a transcription.

## What the tests record

- **Version 12**: both files read, open (the motif still matches its notes) and are written as version 28; laid out at
  the top level again, only the version, an empty `performances` and the originals' descriptions differ.
- **Version 15**: the file reads and is written as `v28-worked.motiff.json`, which laid out at the top level again is
  the version 15 file. **Versions 16 to 27**: `v16-worked.motiff.json` to `v27-worked.motiff.json` read and are written as the version 28
  file, with only the version, `minReader`, the phrase level, the phrases (the musician's own, 0043, 0048) and the tempos changed, and no path. **Version 28**: that file reads, opens (3 motifs, 11
  variations) and is written back unchanged.
- **The future file opens read-only** (#315, flipping council fact V3): `v30-future.motiff.json` keeps every unknown field,
  setting and operation, is written back whole and is never saved. A file of version 28 or later whose `minReader` is above
  28, or one of version 29 without one, is refused before any field is read: "This project was saved by a newer version of Motiff Lab."
- **One unknown enum value** in a version 16 to 24 file (#313, flipping council fact V3): for 21 of the 24 enum types the file
  opens, the entity holding the value is kept as unknown and the file is written back unchanged. For PerformanceSource,
  MergeChoice and Provenance, and for Hand and KeyMode on a note correction, a compared Notes or the assembly, the file
  is still "damaged": those change the notes that sound (Andrei's decision on #313, option A). A version 16 file is
  written back as the same file with version 17. In a version 15 file any unknown value is damage: the builds that
  wrote one knew no value this one does not.
- **The future file with this version**: with version 17 and the three values on the notes that sound put back, it
  opens and is written back whole, its unknown fields included.
- **An unknown field** in a version 17 file is kept at the top level, in the workspace, in a Notes, an original and a
  provenance, and written back; one inside a known entity (a motif) is still lost (0026 S6). One in a version 15 file
  is lost, as before.
- **The musician's phrases, form and Piece DNA** (two boundaries set first, as nothing finds phrases, 0043): the facade's answers for the old design kit's piece (`tests/contracts/elise.musicxml`)
  and the example piece of both apps (`src/shared/Playback/FurElise.musicxml`), in English and Russian, equal
  the golden in `tests/ipad/MotiffLabTests/Golden`. The iPad tests (`AnalysisParityTests.swift`) assert the same golden
  from music-core built with NativeAOT.

## Version 0.2 reads version 0.3's files

The originals of version 0.3 are kept within version 15 because a build refuses any file of a later version, so a
version 16 file would lock version 0.2 of both apps out while they sync with a version 0.3 build. To check it again,
take the music-core of the tag and read the files with it:

```bash
mkdir -p /tmp/v02 && git archive v0.2 src/backend/MotiffLab.MusicCore Directory.Build.props global.json | tar -x -C /tmp/v02
# a console project in /tmp/v02/reader referencing ../src/MotiffLab.MusicCore that, for each file, calls
# ProjectFile.Read, OpenedProject.Open, ProjectFile.Write, ProjectFile.Read again and ForOnline
dotnet run --project /tmp/v02/reader -- tests/backend/Unit/MotiffLab.MusicCore.Tests/Golden/v15-originals*.motiff.json
```

## Versions 0.2 and 0.3 read version 0.4's files

The additions of version 0.4 (`partOf`, `scan.pages`, the Check reason `PageQuality`, `margin` on a stroke) are kept
within version 15 for the same reason. Checked the same way on 2026-11-12, with music-core of `v0.2` and of `v0.3`
reading `v15-photos-parts.motiff.json`: both read it, open its 248 notes, write it and read it again with the same
notes, and make its online copy. The 16 `PageQuality` flags are kept whole as unknown flags and written back (the
`check` list keeps its 30 flags). What each drops on writing:

| Build | Dropped |
| --- | --- |
| `v0.2` | `partOf`, `marks.ink[0].margin`, `scan.pages`, and, as for every 0.3 file, `originals`, `scan.from`, `scan.at` |
| `v0.3` | `partOf`, `marks.ink[0].margin`, `scan.pages` |

## Versions 0.2 and 0.4 read version 0.5's files

The additions of version 0.5 (`editsOff`, `transcription.bars.meters`, `transcription.sentFromMs`) are kept within version 15 for the same reason.
Checked the same way on 2026-11-12, with music-core of `v0.2` and of `v0.4` reading `v15-edits-meters.motiff.json`:
both read it, open its notes with the correction on (75 of the 76 heard), lay 8 bars of 4/4 from the same starts, write
it and read it again with the same notes. Both drop `editsOff`, `transcription.bars.meters` and `transcription.sentFromMs` on writing.

## Versions 0.2 to 0.4 read version 0.5's linked originals

Checked the same way on 2026-11-12, with music-core of `v0.2`, `v0.3` and `v0.4` reading `v15-linked-pdf.motiff.json` and
`v15-folder-notes.motiff.json` (a reader that calls `ProjectFile.Read`, `OpenedProject.Open`, `ProjectFile.Write`,
`ProjectFile.Read` again and `ForOnline`):

| Build | `v15-folder-notes` | `v15-linked-pdf` |
| --- | --- | --- |
| `v0.2` | reads it, opens its 53 notes, writes it and reads it again with the same notes; drops `originals` | refused as damaged ("its source cannot be read"): no notes and no PDF |
| `v0.3`, `v0.4` | the same, keeping the linked PDF's description whole as unknown (its `kept` is unknown to them) and dropping `folder` from `src_file` | refused as damaged, the same |

The same builds refuse `v15-pdf-online.motiff.json` as damaged ("its source cannot be read"), for the same reason: no
notes and no PDF.

## Version 1.15 reads version 1.16's files

The path memory of version 1.16 (`workspace.path`, decision record 0040) raised the file to version 22 with `minReader`
18, so versions 1.6 to 1.15 open a file of 1.16 read-only and keep `path` as an unknown field of the workspace. Checked on
2026-12-08 with the music-core of 1.15 (`origin/develop` at `1236968f`, project file 21), the same way as above (a reader
that calls `ProjectFile.Read`, `OpenedProject.Open`, `ProjectFile.Write`, `ProjectFile.Read` again and `ProjectFile.Save`),
reading `v22-path.motiff.json` and `v22-worked.motiff.json`: both open read-only with their notes (75 and 14), are written
back equal to the file read, `path` included, and read again the same; saving them is refused ("This project was saved by
a newer version of Motiff Lab: it opens read-only here and is not saved.").

## Version 1.17 reads version 1.18's files

The door «Сам» of version 1.18 (`tryFirst` in a place's `doors` and `last`, decision record 0040 as amended) raised the
file to version 23 with `minReader` still 18, so versions 1.6 to 1.17 open a file of 1.18 read-only. Checked on 2026-12-08
with the music-core of 1.17 (`origin/develop` at `61530103`, project file 22), the same way as above, reading
`v23-path.motiff.json` and `v23-worked.motiff.json`: both open read-only with their notes (75 and 14); in `v23-path` the
place whose doors include `tryFirst` is kept whole as an unknown entity (only the opening shows in the path memory), and
both are written back equal to the file read, that place included, read again the same, and saving them is refused. A
build of 1.17 never saves the file, so it cannot lose the door: the minimum reader is not raised.

## Version 1.19 reads version 2.0's files

A recording's segments and sound of version 2.0 (`segments` and `sound` in a recording's entry of `originals`, decision
record 0042) raised the file to version 24 with `minReader` still 18, so versions 1.6 to 1.19 open a file of 2.0
read-only. Checked on 2026-12-16 with the music-core of 1.19 (the tag `v1.19`, `e5923d95`, project file 23), the same way
as above (a reader that calls `ProjectFile.Read`, `OpenedProject.Open` for a piece with notes, `ProjectFile.Write`,
`ProjectFile.Read` again and `ProjectFile.Save`), reading `v24-recording-work.motiff.json`, `v24-recording.motiff.json`,
`v24-worked.motiff.json` and `v24-sources.motiff.json`: all four open read-only (the two with notes open them, 14 and
248); in `v24-recording-work` the two fields are kept as unknown fields of each recording's entry and of the tombstone
(`originals/src_rec`, `originals/src_rec_2`, `originals/src_rec_3`), and none is read as the marks on a PDF's pages (no
page marks on any recording: the reason the fields are never named `marks`); each file is written back byte for byte
the file read, `segments` and `sound` where they stood (the last fields of their entries, where these builds write an
entry's unknown fields), read again the same, and saving it is refused. A build of 1.19 never saves the file, so it
cannot lose them: the minimum reader is not raised.

## Version 1.24 reads version 26's files

What the musician says of the chords, the key and the sections (`workspace.ownReading`, decision record 0046) raised the
file to version 26 with `minReader` still 25, so version 1.24 opens such a file read-only. Checked on 2026-12-23 with the
music-core of 1.24 (the tag `v1.24`, project file 25), the same way as above, reading `v26-own-reading.motiff.json` and
`v26-worked.motiff.json`: both open read-only with their notes, `ownReading` is kept as an unknown field of the
workspace, each is written back byte for byte the file read and read again the same, and saving it is refused. The
minimum reader is not raised.

## Version 1.27 reads version 27's files

The lines and pages of the notes (`layout` of a Notes, decision record 0047) raised the file to version 27 with `minReader`
still 25, so versions 1.25 to 1.27 open such a file read-only. Checked on 2026-12-25 with the music-core of 1.27 (the tag
`v1.27`, project file 26), the same way as above, reading every `v27-*.motiff.json`: each opens read-only (a linked PDF asks
for its file, as in 1.28), `layout` is kept as an unknown field of the Notes, each is written back holding what the file read
held, and saving it is refused. The minimum reader is not raised.

## Version 1.38 reads version 29's files

Other musicians' marks (`workspace.received`) and what the app named a draft by (`given`) make a piece a file of version 29
with `minReader` still 28 (decision record 0051). Checked on 2027-01-01 with the music-core of 1.38 (the tag `v1.38`, project
file 28) on `v29-received.motiff.json`, a file with `given` in two drafts and `v28-worked.motiff.json`: the first two open
read-only with their notes, are written back holding what the file read held, and saving them is refused; the third opens to
be changed, as today. The minimum reader is not raised.

## Changing a golden

The input files (`v12-*.motiff.json` without `.written`, every `v15-*.motiff.json` and `v16-*.motiff.json`,
every `v17-*.motiff.json`, `v18-*.motiff.json` and `v19-*.motiff.json`, every `v20-*.motiff.json` and `v21-*.motiff.json`, every `v22-*.motiff.json`, `v23-*.motiff.json`, `v24-*.motiff.json`, `v25-*.motiff.json` and `v26-*.motiff.json`, every `v27-*.motiff.json`, `v28-future.motiff.json`, `v28-phrases-apart.motiff.json`, `v29-future.motiff.json`, `v30-future.motiff.json`) are never rewritten: they are what the builds of their time wrote, or the future as it was
pictured then. When the format changes on purpose, run the tests with `MOTIFF_UPDATE_SNAPSHOTS=1` to write the
`*.written.motiff.json` files, the other `v28-*` goldens and the analysis goldens again, and review the difference; when the
writer moves past version 28, the `v28-` files become inputs and the writer's answers get files of their own, as the
`v27-` files did when it moved to version 28.
