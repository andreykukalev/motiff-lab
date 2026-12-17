# 0042 · A recording's segments and sound, kept in the project file (version 24)

Status: proposed (version 2.0 «Полка», stage 2, lane B «format»), 2026-12-16. The brief for the implementation, sections
4.13.2 and 4.13.10; Andrei's answers of 2026-12-16 on the pitch (semitones −12 to +12, cents −50 to +50 in steps of 1,
«Сбросить» puts both back to 0). The lead's design of the stage sets the fields; this record says where they live, how
they are read, merged and reached, and what was refined in that design and why.

## Context

Version 2.0 gives a recording a screen of its own: the musician picks music up by ear, saves stretches to come back to
(«Отрезки записи», «Сохранить выделенное как отрезок»), puts marks at a point («Метка») and changes how the recording
sounds («Звук записи»: speed, a pause between laps, pitch). That is the musician's work on the piece, as bookmarks and
the path are ([0040](0040-path-memory.md)): it must stay with the piece, on every device, and survive the recording being
removed and brought back. Until now the file kept only a recording's description (`originals`, 0030).

## Decision

1. **In the recording's entry of `originals`.** Project file version 24 adds two optional fields to an original of kind
   `audio`: `segments`, a list of `{id, name?, startMs, endMs?, createdAt}`, and `sound`,
   `{speedPercent, pauseMs, semitones, cents}`. A segment without `endMs` is a mark at a point; segments and marks are one
   list, in time order (by start, then end, a mark first, then id). Times are whole milliseconds of the recording, as
   `durationMs` is. `minReader` stays 18 and nothing is converted: a file of 23 or earlier has neither field.

   ```jsonc
   { "id": "src_rec", "kind": "audio", "fileName": "Etude in E.m4a", "sha256": "…", "bytes": 2940000,
     "durationMs": 183500, "addedAt": "…", "kept": "device", "held": [ { "device": "ipad", "at": "…" } ],
     "segments": [
       { "id": "sg_3f9c…", "startMs": 12000, "createdAt": "2026-12-16T10:02:00.0000000+00:00" },   // a mark at a point
       { "id": "sg_81d0…", "name": "Theme", "startMs": 12000, "endMs": 20000, "createdAt": "…" },
       { "id": "sg_a7e2…", "name": "Bridge", "startMs": 42000, "endMs": 58500, "createdAt": "…" }
     ],
     "sound": { "speedPercent": 70, "pauseMs": 2000, "semitones": -2 } }                           // cents as recorded
   ```
2. **Never `marks`.** Builds 1.6 to 1.19 read `marks` of any live original that is not the first PDF as the marks on a
   PDF's pages (`OriginalsCodec`), so a recording's entry never has a field of that name; a test holds it.
3. **Kept beside the description, not in it.** In memory the work is `RecordingWork` (`Segments`, `Sound`) in
   `SourcesLayer.Recordings`, by the original's id, as the marks on a PDF's pages are (`SourcesLayer.Marks`), and on the
   tombstone of a removed recording (`RemovedOriginal.Recording`). `PieceOriginal` stays the description alone: a pull and
   a merge lay one copy's descriptions over the other's (`PieceOriginals.Merge`), which would carry the work away with
   them.
4. **Limits in one place** (`RecordingSound`, `RecordingSegment`): speed 25 to 150 percent, the notes' own tempo limits
   (`ResumePoint.MinTempoPercent`, `MaxTempoPercent`); pause 0 to 3000 ms; semitones −12 to 12; cents −50 to 50; a
   segment starts at 0 or later and ends after its start; a name is cleaned as a page bookmark's is
   (`PageBookmark.Clean`, 80 characters). The facade answers the limits with the state, so the app names none.
5. **A segment is held to the recording's length when it is made or changed, not when it is read.** While the length is
   known, `0 ≤ startMs < endMs ≤ durationMs` is checked by the operations (`RecordingWork.Add`, `Change`, `Restore`); a
   recording whose length is not known holds no segment to it. The reader does not check it: two devices' copies merged
   may hold a segment made where the length was not known, past the length the other device knew, and a file no build
   opens would be the worse outcome. The answer carries `durationMs`, and the app plays such a segment up to the sound it
   has.
6. **`sound` is written setting by setting, only where it is not as recorded** (100 %, no pause, 0, 0), and left out
   whole when every setting is. An absent setting reads as recorded. So two devices that changed different settings
   merge without a conflict, and a file is the same bytes whether the musician never touched the sound or put it back.
   A value outside its limits (a later build's wider one) reads as the nearest limit; a value that is no whole number is
   damage.
7. **Written after `removed`, last of the fields this build knows.** Builds 1.6 to 1.19 open a version 24 file read-only
   and keep both as unknown fields of the entry, written back after the fields they know, which is where this build
   writes them: their copy is the same file byte for byte (checked with 1.19's music-core,
   `tests/backend/Unit/MotiffLab.MusicCore.Tests/Golden/README.md`). On an original that is no recording this build
   reads neither and keeps both as a later build's fields.
8. **A later build's file keeps both as they came.** A file of a later version opens read-only (0026 S6); there both
   fields are also kept raw (`Project.UnknownFields`, `originals.recording/<id>`) and written back unchanged, as
   `largerNotes` is, and what this build cannot read of them (an entry of another shape, a sound that is no object) is
   left out of what it shows instead of being damage. Within version 24 an unknown field inside a segment or the sound
   is dropped on writing, as everywhere below an entity (`project-file.md`, "Unknown values").
9. **Removed with its recording, back with it.** Removing a recording moves its work to the tombstone; the same file
   added again (the same `sha256`) revives the recording under its id with its segments and sound, as a PDF comes back
   with its page marks.
   When the two devices meet after that, the copy that still has the tombstone takes the work it kept onto the revived
   recording before the merge compares the two (`SourcesMerge.WithTombstones`): left on the tombstone the merge drops,
   it would read as work that copy removed, and the revived recording would lose its segments on its first sync.
10. **Sync** (0026 S8). Both fields are the player's (`ProjectSync.Fields`). `segments` merge entry by entry, by `id`,
    three-way against the copy both agreed on, as ideas and bookmarks do (`MergeRules`): one made on either side comes
    in, one removed on one side and unchanged on the other goes, removed on one and changed on the other the change
    stays; the same entry changed on both is a conflict (`{"in": "originals.segments", "id": "sg_…"}`), the copy saved
    last keeps its own and the other copy is kept beside. `sound` merges setting by setting; the same setting changed
    on both is a conflict of that setting (`{"in": "originals.sound.speedPercent", "id": <the recording's id>}`). For
    the merge an absent `sound` is the empty object it stands for (`ProjectMerge`), so a reset on one device and a change
    of another setting on the other both hold. Without a base the merge is a union with no deletions (S4). The same
    recording added on two devices has an id of its own on each: the work follows it to the id the united originals know
    the file by, by fingerprint (`RecordingWorks.RecordingsOnto`, in `ProjectSync.Resolve` and `SamePiece`). A pull of a
    copy changed only online keeps the online copy's work; there is no rule that an online copy with none leaves this
    device's, as page marks have for builds before 0.4, since every build that writes version 24 writes both fields.
11. **Six calls, added within facade contract 17** (`RecordingRequest`), on a piece with notes, a PDF piece and a piece
    that is only its recording (the receivers of `sources.original.add`), each naming the recording by `original`:
    `recording.segments`, `recording.segment.add`, `recording.segment.change`, `recording.segment.remove`,
    `recording.sound.set`, `recording.sound.reset`. Every one answers the recording's whole state (its length, the list,
    the sound, the limits); what the rules refuse is `badRequest` and changes nothing. A removal also answers the entry
    removed, and `recording.segment.add` with `restore` puts it back under its id and time of making, so an undo is the
    same entry to the merge and not a new one. Ids are `sg_…` from the facade's id source, unique within a recording.

## What was refined in the stage's design, and why

- **The reader does not hold a segment to `durationMs`** (5): the design asked for `endMs ≤ durationMs` when the length
  is known; checked on reading, a merge of two devices could write a file that is damage everywhere.
- **`sound` setting by setting** (6) instead of a whole object: the merge then needs no rule of its own and loses no
  setting.
- **The fields after `removed`** (7), and **raw in a later build's file** (8): so an older build's copy is the same file,
  and a later build's additions are not lost by this one.
- **`restore`** on `recording.segment.add` and **`removed`** in the removal's answer (11): the undo of a removal the
  brief asks for, without a second call.
- **`what`** on `recording.sound.reset` (`pitch` or `all`): «Сбросить» of the pitch and «Вернуть как в записи» are two
  resets (Andrei, 2026-12-16).
- **The limits in the answer** (4), so the app's controls take them from music-core.
- **A recording brought back keeps its work through a merge** (9): found by the robustness pass, a rule the design did
  not name; without it the first sync after the same file is added again emptied the recording.

## Alternatives

- **In the workspace** (`workspace.recordings` by original id): the workspace is what the musician made on the working
  notes; a piece that is only its recording has none, and the work would not follow its recording to a tombstone and
  back, nor to another id after a merge, without rules of its own. The entry of `originals` already has both for page
  marks.
- **On the device only** (beside the recording's sound, `OriginalSounds`): lost on a second iPad and with the app's
  data, out of the piece's previous copies and of a merge; the brief keeps the segments with the piece.
- **Fields of `PieceOriginal`**: the description is what the file is (its name, length, fingerprint, who holds it),
  and a pull and a merge take the united descriptions of both copies in place of a copy's own (`PieceOriginals.Merge`,
  `ProjectSync.Resolve`), so the work of the copy that lost would go with its description, and equality of two
  descriptions (the same file or not) would turn on a segment's name. The marks on a PDF's pages are kept beside the
  description for the same reason (3).
- **Marks as a second list**: two lists to order, merge and show as one («Отрезки записи» is one list in time order).
- **A new `minReader`**: would lock builds 1.6 to 1.19 out of every piece a 2.0 build saved, for two fields they keep
  whole.

## Consequences

A build before 2.0 cannot change a piece saved by 2.0 until it is updated (it opens read-only), as with every version
since 18. A recording removed on one device while another worked on it is removed on both, and its tombstone keeps the
work as the device that removed it had it, as a removed PDF's keeps its page marks: what the other device made on the
recording meanwhile goes with the removal. A segment may lie past the length a device knows (5); the app
must not assume `endMs ≤ durationMs`. The iPad reaches the calls by `PieceCore`'s typed methods and
`RecordingWorkAnswer`; the views are stage 2's other lanes.
