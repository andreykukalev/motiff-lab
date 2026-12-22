# The facade contract

**Status (2026-12-22, version 2.0 «Свои фразы», decision record 0043):** contract 18 (`MusicCoreFacade.Contract`, the `version` call). The calls and their
flags below are written from the call registry (`CallRegistry`) by `FacadeCallsContractTests` and checked by it, as is
`tests/contracts/facade-calls.json`; the history is kept by hand. A call is only added (decision 3): a change of what a
call answers, or of the calls, adds its line to the history under the current number.

## How a call is answered

The iPad app calls music-core through the C functions of `src/ipad/Core` (`ml_open`, `ml_call`, `ml_close`); `ml_call`
is `MusicCoreFacade.Call(piece, name, request)`, which looks the name up in the registry for the receiver:

- **piece 0** (`piece0`): the calls that need no open piece (version, settings, library, sync, scans, Reference, …).
- **a piece with notes** (`piece`): the piece, its selection, marks, corrections, sources, assistant and drafts. A
  `drafts.*` call works on the drafts of the piece the request's `into` names, else of the piece a view was opened from,
  else of the piece itself; it is never refused as read-only, and its owner is found before the name is looked up. One
  exception before both: `drafts.add` with `file` (another piece's project file, the collage) adds to that file's
  drafts and needs no owner (`MusicCoreFacade.CallOnDrafts`).
- **a piece without notes**: a PDF piece (`pdf`) or a piece that is only its recording (`recording`).

Every answer is one JSON object. A refusal is `{"error": code, "message": text}` and leaves the piece as it was:

| Code | When |
| --- | --- |
| `unknownCall` | a name the registry does not hold for the receiver (on piece 0: «There is no call "x" without a piece.») |
| `noPiece` | the piece number is not open; on piece 0 with nothing open, a piece's call (`OpensFirst`: a name with a dot but `settings.*` and `reference.*`, or one flagged `OpenFirst`) |
| `readOnly` | a call not flagged `Showing` on Notes, a version or a draft open only to be shown; and a call that answers the project file (`project.save`, `project.metadata`, the library's, `document.read`, `scan.insert`, drafts', parts' and sync's) for a project of a later version open read-only (`ProjectFile.Save`, project file 18) |
| `noNotes` | on a piece without notes, a name it does not hold, or one flagged `NeedsPdf` on a recording |
| `unavailable` | the call cannot work now, for one: a name starting `corrections` not flagged `WhileCorrectionsOff` while the corrections are off |
| `badRequest` | the request is not a JSON object, lacks a field the call needs or has one of another type |
| `noSelection`, `noVariation`, `notFound` | the call needs a selection, a variation, or an object the request names that is not there |
| `notSupported` | `parts.split` cannot split that piece |
| `originalAway`, `otherFile` | `ml_open`: a piece whose PDF is away, and a PDF sent for it that is not its own |
| `import` | `ml_open` could not read the file: also `reason` and perhaps `tip` |
| `internal` | an exception the facade did not expect, with its type and message: a defect to fix |

## Flags

- `Showing`: answered on Notes, a version or a draft open only to be shown.
- `WhileCorrectionsOff`: answered while the corrections are off.
- `NeedsPdf`: on a piece without notes, answered only when it keeps a PDF.
- `OpenFirst`: a name without a dot that piece 0 answers `noPiece` for while nothing is open.

## Calls

<!-- The calls: written from CallRegistry by FacadeCallsContractTests (MOTIFF_UPDATE_SNAPSHOTS=1). -->

| Call | Answered on | Flags |
| --- | --- | --- |
| `assistant.address` | piece |  |
| `assistant.call` | piece |  |
| `assistant.context` | piece |  |
| `assistant.digest` | piece |  |
| `assistant.tools` | piece0 |  |
| `bookmark.add` | piece |  |
| `bookmark.change` | piece |  |
| `bookmark.form` | piece |  |
| `bookmark.move` | piece |  |
| `bookmark.remove` | piece |  |
| `bookmarks` | piece | OpenFirst |
| `catalogue` | piece0 |  |
| `category.add` | piece |  |
| `category.remove` | piece |  |
| `category.rename` | piece |  |
| `check` | piece | Showing, OpenFirst |
| `check.mark` | piece |  |
| `check.resolve` | piece |  |
| `check.unmark` | piece |  |
| `circle` | piece | OpenFirst |
| `corrections` | piece | WhileCorrectionsOff, OpenFirst |
| `corrections.acceptDraft` | piece |  |
| `corrections.add` | piece |  |
| `corrections.begin` | piece |  |
| `corrections.change` | piece |  |
| `corrections.discard` | piece |  |
| `corrections.drop` | piece | WhileCorrectionsOff |
| `corrections.layer` | piece | WhileCorrectionsOff |
| `corrections.remove` | piece |  |
| `corrections.reset` | piece |  |
| `corrections.revert` | piece |  |
| `corrections.save` | piece |  |
| `corrections.set` | piece |  |
| `corrections.undo` | piece |  |
| `corrections.undoDraft` | piece |  |
| `corrections.variant` | piece |  |
| `dna` | piece | Showing, OpenFirst |
| `document` | pdf | NeedsPdf |
| `document.bookmark.add` | pdf | NeedsPdf |
| `document.bookmark.remove` | pdf | NeedsPdf |
| `document.bookmark.rename` | pdf | NeedsPdf |
| `document.ink.add` | pdf | NeedsPdf |
| `document.ink.clear` | pdf | NeedsPdf |
| `document.ink.remove` | pdf | NeedsPdf |
| `document.marks` | pdf | NeedsPdf |
| `document.read` | pdf | NeedsPdf |
| `document.replace` | pdf | NeedsPdf |
| `drafts.accept` | piece |  |
| `drafts.add` | piece |  |
| `drafts.addFromRecording` | piece |  |
| `drafts.anchor` | piece |  |
| `drafts.base` | piece |  |
| `drafts.bridge` | piece |  |
| `drafts.call` | piece |  |
| `drafts.carry` | piece |  |
| `drafts.carryPlaces` | piece |  |
| `drafts.context` | piece |  |
| `drafts.findNewOnRecording` | piece |  |
| `drafts.findOnRecording` | piece |  |
| `drafts.guitar` | piece |  |
| `drafts.guitarString` | piece |  |
| `drafts.leave` | piece |  |
| `drafts.leaveBridge` | piece |  |
| `drafts.leaveSeam` | piece |  |
| `drafts.length` | piece |  |
| `drafts.movePlace` | piece |  |
| `drafts.newGuitar` | piece |  |
| `drafts.newInKey` | piece |  |
| `drafts.open` | piece |  |
| `drafts.place` | piece |  |
| `drafts.proposal` | piece |  |
| `drafts.remove` | piece |  |
| `drafts.rename` | piece |  |
| `drafts.resize` | piece |  |
| `drafts.seams` | piece |  |
| `drafts.sheet` | piece |  |
| `drafts.take` | piece |  |
| `drafts.takeFrom` | piece |  |
| `drafts.takeSure` | piece |  |
| `drafts.techniques` | piece |  |
| `drafts.tempo` | piece |  |
| `drafts.transpose` | piece |  |
| `drafts.unanchor` | piece |  |
| `drafts.undo` | piece |  |
| `fingering.remove` | piece |  |
| `fingering.set` | piece |  |
| `fingering.suggest` | piece | Showing |
| `frame` | piece, pdf, recording | Showing |
| `guitar.view` | piece | Showing, OpenFirst |
| `highlight.add` | piece |  |
| `highlight.remove` | piece |  |
| `idea.keep` | piece |  |
| `idea.note` | piece |  |
| `idea.open` | piece |  |
| `idea.remove` | piece |  |
| `idea.rename` | piece |  |
| `ideas` | piece | OpenFirst |
| `ink.add` | piece |  |
| `ink.clear` | piece |  |
| `ink.remove` | piece |  |
| `labels` | piece | OpenFirst |
| `labels.edit` | piece |  |
| `language` | piece | Showing |
| `largerNotes` | piece | OpenFirst |
| `largerNotes.set` | piece |  |
| `library.confirm` | piece0 |  |
| `library.labels` | piece0 |  |
| `library.labels.edit` | piece0 |  |
| `library.labels.next` | piece0 |  |
| `library.labels.places` | piece0 |  |
| `library.labels.search` | piece0 |  |
| `library.link` | piece0 |  |
| `library.linked` | piece0 |  |
| `library.plan` | piece0 |  |
| `library.relink` | piece0 |  |
| `marks` | piece | Showing, OpenFirst |
| `notation` | piece | Showing, OpenFirst |
| `note.add` | piece |  |
| `note.change` | piece |  |
| `note.remove` | piece |  |
| `parts.split` | piece0 |  |
| `path` | piece | OpenFirst |
| `path.step` | piece |  |
| `performance` | piece | OpenFirst |
| `performance.add` | piece |  |
| `performance.dismiss` | piece |  |
| `performance.rename` | piece |  |
| `performance.restore` | piece |  |
| `performance.take` | piece |  |
| `performance.takeAll` | piece |  |
| `performances` | piece | OpenFirst |
| `phrases` | piece | Showing, OpenFirst |
| `phrases.edit` | piece |  |
| `phrases.neighbour` | piece | Showing |
| `piece` | piece | Showing, OpenFirst |
| `pieces.find` | piece |  |
| `pieces.save` | piece |  |
| `playback` | piece | Showing, OpenFirst |
| `playlists` | piece0 |  |
| `playlists.add` | piece0 |  |
| `playlists.create` | piece0 |  |
| `playlists.delete` | piece0 |  |
| `playlists.forget` | piece0 |  |
| `playlists.migrate` | piece0 |  |
| `playlists.move` | piece0 |  |
| `playlists.rekey` | piece0 |  |
| `playlists.remove` | piece0 |  |
| `playlists.rename` | piece0 |  |
| `playlists.resolve` | piece0 |  |
| `project` | pdf, recording |  |
| `project.card` | piece0 |  |
| `project.drafts` | piece0 |  |
| `project.join` | piece0 |  |
| `project.labels` | piece0 |  |
| `project.metadata` | piece0, piece, pdf, recording |  |
| `project.online` | piece0 |  |
| `project.pulled` | piece0 |  |
| `project.resolve` | piece0 |  |
| `project.same` | piece0 |  |
| `project.save` | piece, pdf, recording |  |
| `project.summary` | piece0 |  |
| `project.sync` | piece0 |  |
| `recording.parts` | piece0 |  |
| `recording.segment.add` | piece, pdf, recording |  |
| `recording.segment.change` | piece, pdf, recording |  |
| `recording.segment.remove` | piece, pdf, recording |  |
| `recording.segments` | piece, pdf, recording |  |
| `recording.sound.reset` | piece, pdf, recording |  |
| `recording.sound.set` | piece, pdf, recording |  |
| `reference.chord` | piece0 |  |
| `reference.explorer` | piece0 |  |
| `reference.key` | piece0, piece |  |
| `reference.scale` | piece0 |  |
| `reference.sound` | piece0 |  |
| `reference.sounding` | piece0 |  |
| `resume` | piece | OpenFirst |
| `resume.remove` | piece |  |
| `resume.rename` | piece |  |
| `resume.save` | piece |  |
| `roll` | piece | Showing, OpenFirst |
| `scan.insert` | piece0 |  |
| `scan.join` | piece0 |  |
| `scan.vector` | piece0 |  |
| `select` | piece | Showing, OpenFirst |
| `settings` | piece0, piece |  |
| `settings.override` | piece |  |
| `settings.state` | piece0 |  |
| `sources` | piece, pdf, recording | OpenFirst |
| `sources.document` | piece |  |
| `sources.documentNotes` | piece |  |
| `sources.held` | piece |  |
| `sources.layers` | piece, pdf, recording |  |
| `sources.makeWorking` | piece |  |
| `sources.notes.frame` | piece |  |
| `sources.notes.hear` | piece, pdf, recording |  |
| `sources.notes.open` | piece |  |
| `sources.notes.recognise` | piece |  |
| `sources.notes.remove` | piece, pdf, recording |  |
| `sources.original.add` | piece, pdf, recording |  |
| `sources.original.remove` | piece, pdf, recording |  |
| `sources.pdf` | piece |  |
| `sources.relink` | piece |  |
| `sources.view.hide` | piece, pdf, recording |  |
| `tempo` | piece |  |
| `tempo.set` | piece | Showing |
| `try` | piece | OpenFirst |
| `tryFirst.rhythm` | piece |  |
| `understand` | piece | OpenFirst |
| `variation` | piece |  |
| `variation.clear` | piece |  |
| `version` | piece0 |  |
<!-- End of the calls. -->

## History

### 18

18 replaces the phrases the app found with the musician's own (version 2.0, «Лист на пюпитре» PR 4, decision record [0043](architecture/adr/0043-own-phrases.md), project file 25; `OpenPiece.Phrases`, `Answer.Phrases`, `Pieces/OwnPhrases`). Nothing finds phrases: a piece opens with none.

- phrases and phrases.edit answer {"phrases": [{"number", "name" (the musician's, or null), "onset", "end", "firstBar", "lastBar", "bar", "beat" (where it starts), "selectable": {"onset", "end"}, "parts": [{"index" (from 0), "letter" (а, б… or a, b… by the language), "name", "onset", "end", "firstBar", "lastBar", "bar", "beat", "selectable"}]}], "remembered": {"onset", "end", "phrase", "part" (its index, or null)} or null (the phrase or part stopped at), "unmarked": {"onset", "end", "firstBar", "lastBar"} or null (the rest of the piece after the last boundary, the whole piece while there are no phrases: no phrase, no number, not in the phrase map, no arrow into it; null once a boundary at the piece's end closes the last phrase; Andrei's answer 2 of 2026-12-22, within 18), "state": {"ends", "cuts", "names": [{"at", "name"}], "partNames", "remembered"} (what the project keeps; the file's "toEnd" is not in it: on an open piece the last phrase is closed exactly when the last of "ends" is the piece's end), "sections": the form over the phrases, each also with "phrase" (the number of its first phrase), "bar" and "beat"}. Gone from the answer: "units", "level", "why", "found", "close", "own", "motifs", "edits", "changed", "step", "anchors", "unmatched".
- phrases.edit takes one of: "start" (a tick: a boundary there, at the first note from it, or at the piece's end when no note starts from it, which closes the last phrase; the phrase before ends and the next starts), "split" (a tick inside a phrase: a part's boundary), "remove" (a tick: the boundary or the part's boundary there), "move" {"from", "to"} (a name and the place stopped at go with it), "name" {"at", "part" (true for a part), "name" (empty takes it away)}, "remember" (a tick: the phrase or part there is the one to go on from), or "restore" (a "state" or "previous" an answer gave) with "expected" (the "state" the step left; when the phrases have changed since, refused `unavailable`): Undo and Redo. It adds "previous", the state before the edit. A boundary outside the piece, and an edit the phrases cannot take (no boundary at "remove" or "from", a "split" outside every phrase), are refused `badRequest`.
- phrases.neighbour (`Showing`) is added: {"place": {"onset", "end"} (the chosen place, optional), "cursor", "after"} answers {"place": {"onset", "end"} or null}, where a shelf arrow goes (brief 4.3.12): the neighbouring phrase counted from the place's start or, with none, from the cursor; by parts only while the place is a part. It never answers the unmarked rest: from the last phrase, and from inside the rest, there is none forwards.
- phrases.reattach is removed with the phrase anchors; it answers unknownCall. idea.keep, ideas and resume.* no longer answer "anchor".
- understand answers "phrase" (the fact `phrase.close.N`, how it ends, when the selection is one of the musician's phrases; else empty) in place of "sentence". The facts `structure.phrases` and `melody.phrases` cite the musician's boundaries and are left out with none. dna's form, closes, ideas and motifs are read over the musician's phrases and are empty with none; The assistant is given nothing of the musician's phrases (0043, section 5; Andrei's answer 4 of 2026-12-22): assistant.digest and assistant.context answer the same with phrases set as without, with no "phrase" items and no form or close read over them.
- project answers "projectFile" 25.

Added within 18 (version 2.0, «Лист на пюпитре» PR 7 «Метки приёмов», decision record [0044](architecture/adr/0044-place-labels.md); `OpenPiece.Labels`, `LabelsRequest`, `Answer.Labels`, `Projects/PlaceLabels`, `Projects/LabelCatalogue`), as no build has shipped 18. A label is the musician's word on a place; two names are one label when they differ only by case or by ё and е.

- labels (on the open piece, opening its notes first) answers {"places": [{"onset", "end", "firstBar", "lastBar", "name" (the musician's name of the phrase or part that is exactly this place, or null), "labels": [{"name", "at"}], "draft" (false until drafts belong to places)}], "state": [{"onset", "end", "name", "at"}] (what the project keeps)}. The labels of one place are the entry with its span.
- labels.edit takes one of: "add" {"place": {"onset", "end"}, "name"} (a new name or an existing one, which keeps its first spelling; already there changes nothing), "remove" {"place", "name"}, "rename" {"from", "to"} (in this piece; onto a name that exists the two become one), "delete" (a name, from every place of this piece), or "restore" (a "state" or "previous") with "expected" (refused `unavailable` when the labels have changed since): Undo and Redo. It answers as labels with "previous", the state before. A blank name and a place outside the piece are `badRequest`.
- project.labels (no piece) takes {"file"} (a project file's text) and answers as labels: a piece's places with their bars, without opening it on the screen.
- project.summary answers "labels" (as "state") when the piece has any.
- The catalogue (no piece) is worked out from "pieces": [{"project" (the app's key of the piece), "labels" (its "state")}], in the library's order; nothing is stored. library.labels answers {"labels": [{"name", "places" (the number of places, the only count)}] (most places first, then by name), "recent" (the names, last used first)}. library.labels.search takes "typed" and answers {"found" (names containing it, those starting with it first; all, last used first, when it is blank), "create" (the cleaned name when no label has it, else null)}. library.labels.places takes "label" and "order" ("pieces", the library's order and each piece's bars, or "date", the latest first) and answers {"name", "places": [{"project", "onset", "end", "at"}]}. library.labels.next takes "label", "order" and "from" {"project", "onset", "end"} and answers {"next": {"project", "onset", "end", "at", "otherPiece"} or null}: the place after that one, none after the last; from a place that no longer has the label, by pieces, the first after where it stood.
- library.labels.edit (no piece) takes {"files": [{"key", "file" (the project file's text), "restore" and "expected" for Undo}], "rename" {"from", "to"} or "delete" (a name), "language"} and answers {"files": [{"key", "file", "state", "previous"}]}, only the files it changed. All or nothing: a file that cannot be read is `badRequest`, one of a later build `readOnly`, and an Undo whose file no longer has the labels the step left `unavailable`; then no file is answered.

### 17

Also within 17 (version 2.0, stage 2, lane format: brief 4.13.10; canvas B-147, B-148; decision record 0042, project file 24): what the musician made on a recording, on a piece with notes, a PDF piece and a piece that is only its recording alike (`RecordingRequest`, the receivers of sources.original.add). Each call names the recording by "original" (its id among the piece's originals; no live recording of that id is `badRequest`), changes only the project, saved by project.save, and answers the recording's whole state: {"original", "durationMs" (its length in whole milliseconds; null when not known, and then no segment is held to it), "segments": [{"id" ("sg_…"), "name" (null for none), "startMs", "endMs" (null: a mark at a point), "createdAt"}] (the saved segments and the marks, one list in time order: by start, a mark before a segment from the same point), "sound": {"speedPercent", "pauseMs", "semitones", "cents", "asRecorded"}, "limits": {"minSpeedPercent" (25), "maxSpeedPercent" (150), "maxPauseMs" (3000), "maxSemitones" (12), "maxCents" (50)}}. recording.segments only answers it. recording.segment.add takes "startMs", "endMs" (none or null for a mark), "name" (trimmed, at most 80 characters, empty for none) and "now"; or "restore", an entry as a removal answered it ({"id", "name", "startMs", "endMs", "createdAt"}), put back under its id and time of making (an id still there is `badRequest`). recording.segment.change takes "id" and any of "name" (null clears it), "startMs" and "endMs" (null makes it a mark); what is not sent stays. recording.segment.remove takes "id" and also answers "removed", the entry as it was. recording.sound.set takes any of "speedPercent", "pauseMs", "semitones" and "cents" (whole numbers within "limits"); what is not sent stays. recording.sound.reset takes "what": "pitch" (semitones and cents to 0, «Сбросить») or "all" (the default: as recorded, «Вернуть как в записи»). What the rules refuse is `badRequest` and changes nothing: a start before 0, an end not after its start, a segment or mark past "durationMs" while it is known, an id no entry has, a setting outside its limits, another "what". A segment another device made may lie past the length this device knows: it is answered as kept. Calls added.

Also within 17 (version 2.0, stage 1, the library of «Полка»: brief 4.1.2, 6.8.2 item 1; canvas B-12, B-58, B-99): project.card (piece 0) answers what a piece's line in the library says of its music, worked out from its notes and never saved, for a project file sent as "file" or a file the app carries sent as "fileName" and "source" (base64): {"card": {"key" ({"name", "inferred"}, the key the piece starts in as dna's key lane reads it, null without notes), "meter" ("3/8", the first bar's), "tempo" (the usual tempo in quarter notes a minute, whole, as `tempo`'s "usual"), "tempoInferred", "stopped" ({"firstBar", "lastBar", "start", "tempoPercent", "loop", "hands"}: the bars of the resume point worked from last and how it was played, "tempoPercent" null at the piece's own tempo; null for none)}}. Only the notes are imported (the corrections laid one by one); a source that no longer imports answers nulls; a file that is no project, or a "source" that is not base64, is `badRequest`. A call added; the project file unchanged.

Also within 17 (version 1.19, lane scheme, the lead's decision on the review: one chord card in the whole app, the map's included): each chord of dna's "harmonyMap" also answers "card" {"step", "alter", "type", "role"}, the node's chord as the app's one chord card (`ChordGlance`, through reference.chord) takes it: the root spelled by the chord's letters in the key of its first bar, as its "symbol" is (Für Elise's B♭, step 6, alter −1), the type and the role as the Assistant's chord items give them (`DigestChord.Of` in that key: "type" as reference.chord takes it, "role" its step and function in words, "i · тоника", "♭II" where it has no function, null without a step). A field added; the project file is unchanged.

Also within 17 (version 1.19, lane core, the 1.19 plan items 1–3, «Схема гармонии»): dna answers "harmonyMap" {"status" ("notYet" with no stretches where the map has no harmony or keys; "partial" where a stretch is unclear; else "ready"), "stretches": [{"id" ("h1"…), "section" (the form section's id; null without a form), "label" (the section's letter, "A · 2" for a part of one cut in two; empty without a form), "sameAs" (the id of the first earlier stretch with the same letter that is not unclear, whose scheme this one shows when this one is clear and every clear chord of it is a node there; its "chords", "steps" and "moves" are then empty, its "order", "lead", "key" and "passage" its own), "passage", "lead" (one sentence: unsure, a descent, a circle through the dominant, two chords holding two thirds of the bars with the visits to the relative major named, else how many chords and where home is), "kind" ("web"; "descent": 4 chords or more and at most one return to an earlier chord; "unclear": more than half its bars unsure, a bar of a melody alone not counted, with no steps or moves, its clear chords still nodes so that "order" names them), "key" (in words: the key lane's at its start; each chord's degree, function and zone are its own bar's key's), "chords": [{"id" ("c1"…), "symbol" (as a progression names it, C, C/E and Cmaj7 one node, but a triad and its own dominant seventh doing the same in the key, the tonic, subdominant or dominant, one node named by the triad: G and G7 «G», E and E7 where both are the dominant; C7 as I7 stays apart from C; the scheme's names alone, passed to the chains, so the progressions, the returns, «Сам»'s hints and the digest keep theirs), "variants" (the lane's symbols of it, the most bars first), "voicings" (one close-position voicing per variant, MIDI numbers from its bass), "name" («ля минор», «септаккорд от ми», "E seven"), "degree", "function", "zone" ("home" the tonic, "tension" the dominant, "aside" the rest), "pull" (a secondary dominant's chord it leads to; else null), "bars", "first" (its first bar as a passage), "voicing" (root position around middle C)}], "steps": [{"from", "to", "count", "move" (the move whose step it is, or null)}] (neighbours along the lane's chains), "moves": [{"id" ("m1"…), "name" («Уйти и вернуться», «Круг через соль»…), "kind", checked in this order ("majorAndBack", "circleThrough", "awayAndBack", "slide": a path that never comes back, each chord to the next by one note a semitone, "home", "plain"), "chords" (node ids), "terms" ("Am → E → Am · tonic → dominant → tonic"), "hand" (a voicing per chord: the left hand's block chords as written where it plays them, "handWritten" true; else the first from middle C up and the next nearest from the G below), "handWords" (which notes stay and which move, each leaving note to the arriving note its voice goes to), "where" («Так 6 раз в разделе A и ещё в C.»), "passages", "mei" (the hand engraved)}] (successions heard twice or more in the stretch, `ChordProgressions.Recurring`, the most heard, the longest and one setting out from the tonic first, each a move only when none of its steps is an earlier move's, so every step of a move is its own), "order": [{"bar", "chord" (node id or null), "unsure", "close" ("full", "half" or null)}], "descent": [{"chord", "symbol", "low", "at", "unsure"}] (a descent's beads; empty for another kind)}]}, one stretch a form section, a section over 16 bars and with more than 8 chords cut at its closes home (a full close, or a clear tonic in root position after a clear chord that closes on it authentically) into parts of 8 bars or more, the whole piece without a form; words in the piece's language. The plan's field names are kept; "voicings" is added. Chords are spelled by their letters in the key (B♭ in A minor, not A♯), the step counted by that letter; a diminished seventh is rooted on a leading tone of the key (Für Elise's G♯dim7/B, the dominant, not Bdim7); Für Elise's E–D♯ turn between the hands is no chord; an augmented or a suspended chord is read only when all its tones sound; Chopin's op. 28/4 reads as two halves and Bach's prelude in C as one section. A field added, texts changed; the project file stays version 23.
Also within 17 (the Assistant links, option А, Andrei 2026-12-09): assistant.context and assistant.digest items may answer "shows" (the words an answer shows as a link where it cites the item: a chord's symbol, a key's name, «часть A», «фраза 2», a close, bars; absent for a fact told in a sentence); a chord item answers "chord" {"step", "alter", "type" (as reference.chord takes them), and read in a key "key" {"fifths", "mode"}, "numeral", "function", "functionName"?}; a key item of the piece answers "key" {"fifths", "mode"}. assistant.context of a passage or the piece also answers "terms" (`AnswerTerms`: [{"id", "name", "line", "opens" ("none", "keys", "chord", "scale", "explorer", "map"), "target"?}], the app's own music terms an answer may link as [[term.id|words]]; no "ids", so never a citation); a draft's context does not. The relay's answer may carry "asks" (up to 2 questions to ask next, taken out of the text) and "actions" ([{"kind" ("listen", "circle", "map"), "label", "bars"?, "key"?}], `AnswerActions`). Fields added; the project file is unchanged.

Also within 17 (version 1.18, lane self, the lead's decision 14, the hint «Ритм» of «Сам»): tryFirst.rhythm answers the selection's rhythm without pitch as {"mei", "doubt"?}: an MEI 5.1 document of the selection's bars (their numbers, time signatures and bar lines, a pickup as written) with a one-line staff (`lines="1"`, `clef.shape="perc"`, every stroke written at E4, no key signature) for each hand, the right above, where the selection holds both; "hand" ("right", "left") asks one hand's line, and notes with no hand make one line. A hand's notes starting together are one stroke, held to the end of the longest but not past the hand's next onset; rests, dots, ties and triplets as `notation` writes them, notes heard in a recording as heard. "doubt" as a fact's, where the selection rests on recognised notes still to check. Needs a selection (`noSelection`). A call added.

Also within 17 (version 1.18, lane self, the 1.18 plan, «Сначала сам», decision record 0040 as amended, project file 23): understand takes "naming" ("letters", "syllables" or, by default, the language's, as the roll names notes) and answers "tryFirst": the hints of the lens «Сам», a list of facts ({"id", "lens", "certainty", "text", "basis", "places", "doubt"?}) in the ladder's order, each left out where music-core cannot say it: "tryFirst.contour" (where the top line goes: up or down, by steps or leaps, in waves, and its peak by name and bar; no places), "tryFirst.firstNotes" (the first note of each hand, the right hand's highest and the left hand's lowest where several start together, or the first note where no hand is known; a place per hand, its note), "tryFirst.key" (the key at the selection from the piece map's key lane, its home note and whether the passage ends on it; «Похоже, …» and uncertain where the key is guessed; no places) and "tryFirst.chords" (the selection's longest chain of clear chords by the chain rule of "returns", with their functions; no places), named in the key shown ("semitones", as "signs"); doubt marks carried as on every fact. path.step's "door" takes "tryFirst" («Сам», kept once the player opened the notes the door closed), between "listen" and "howToPlay" in a place's "doors"; path's "next" skips "tryFirst" unless some place of the piece passed it, and "listen" at a place that passed "tryFirst" (trying on one's own began by listening: «Дальше — как сыграть»), and path and path.step answer "tried" (true where some place of the piece passed it, the rule "next" follows: the app reads it rather than working it out again). Fields and a door value added; the project file is version 23, `minReader` 18.

Also within 17 (version 1.17, lane harmony, the 1.17 plan items 1 and 4г, «Где ещё звучит эта гармония»): understand answers "returns", written as a fact ({"id": "harmony.returns", "lens": "harmony", "certainty": "inferred", "text", "basis", "places"}): the selection's chords as a move by the chain rule of dna's progressions (`ChordProgressions.Chains`, the longest chain of its bars) and every other place of the piece where the same succession is heard by step and function in that place's key (`HarmonyReturns`), at most 8 places in time order, each its whole bars, its "label" its role in the form («Середина раздела B», with «, в до мажоре» where it is heard in another key; without a form its bars) and "bars"; "text" the move and how often it is heard again, or that it is heard nowhere else (no places); null where the selection's bars hold fewer than two clear chords in a row. Its chords are named in the key shown ("semitones", as "signs"); not one of the "character" or "harmony" facts and not ranked. A progression's "steps" (dna) say a secondary dominant and the chord it leads to as one step, «D к iv» ("D of iv"), in place of «I7 → iv», and its "line" with them. understand's "character.figures" names a waltz bass («вальсовый бас (бас, потом аккорд дважды)»: a single low note then a chord above it twice in each group of three beats of a bar in three or compound time). A field added, texts changed; the project file stays version 22.

Also within 17 (version 1.16, lane path, the 1.16 plan item 4, decision record 0040, project file 22): the path memory. path.step keeps a door passed at a place: "span" {onset, end} (else `badRequest`), "door" ("listen", heard whole; "howToPlay"; "understand"; "own"; "next"; else `badRequest`) and "now"; it changes the project, saved by project.save. path (`OpenFirst`) and path.step answer {"places": [{"onset", "end", "doors" (passed, each once, in that order), "last", "next" (the first not passed; null when every one was), "at", "firstBar", "lastBar", "bars" («такты 9–12»), "name" («Середина раздела A», by the place's role in the form; without a form, its bars, «Такты 9–12»), "nameInLine" (the name said after other words, «середина раздела A», for «Продолжить · середина раздела A»), "short" («середина A»; without a form, «такты 9–12»)}] in time order, "latest" (the index of the place passed last; null for none)}, named in "language" ("ru", "en"; the piece's when left out). Neither is flagged `Showing`: on Notes, a version or a draft open only to be shown both answer `readOnly`, so a view only shown keeps no path. Calls added; the project file is version 22, `minReader` 18.

Also within 17 (version 1.15, «Карта пьесы», the 1.15 plan item 4, lead decisions 2–4): dna answers "meter" {"spans": [{"signature" ("3/8", as frame's "signatures" write it), "firstBar", "lastBar"}]}, the time signatures in bar order over the map's bars (a pickup in the first; empty without notes; the tempo and its changes stay tempo's); "harmony" also answers "main" (the chords the piece is built on: the clear chords of the harmony lane grouped by symbol and step, the most bars held first, then the earliest, at most 6, each {"symbol", "degree", "function", "bars"}) and "sections" (one per form section: {"id", "clear" (at least half its bars hold a clear chord), "main" as above over its bars}); and "playNow" (null without a form, else {"section": the first section's id, "chips": the ids of the «Сыграть сразу» Try chips, of "v12.roots", "v12.octaves", "v12.fifth" and "v2.held" in that order, whose step has something to change over the part of that section a tap selects; none where its chords are not clear}). try takes the chips "v12.octaves" (the bass in octaves) and "v12.fifth" (the root and its fifth), which no fact offers. The assistant's digest names each section's chords by the same rule (`MainChords`), its text unchanged. Fields and chips added; the project file stays version 21.

Also within 17 (version 1.15, «Знакомство»: where the piece peaks, where the hand jumps): dna answers "peak" {"firstBar", "lastBar", "why" (of "highest", "busiest", "loudest"), "text"}, the stretch of 4 bars at the top tenth of at least two of the register's highest note, the density and, where the notes are played louder and softer, the dynamics, trimmed to its bars at a top themselves, or null (a piece of 4 bars or fewer, or measures that never meet). understand's "character" facts gain "character.leaps" where a hand jumps in the selection (the hands the staves show; from one onset to the next, a note or a chord taken from its lowest key to its highest, the hand's middle moves an octave or more, the two do not lie within one octave, and the next onset comes within the felt beat; jumps of one hand joined while at most one bar without a jump lies between; a place per stretch; detected, inferred where the hands are the app's guess); the map's jumps are "work"'s. Fields and a fact added.

Also within 17 (version 1.15, «Полоса работы», the first row of «Знакомство»): dna answers "work" {"verdict" ("less", "one", "several", "smaller", "even"), "head", "text" (the verdict, its bold lead and the rest), "repeatsCounted" (false for notes heard in a recording), "places": [{"number" (1–3 for a main place in time order, 0 for a smaller one), "passage", "hands" (of "left", "right"), "kinds" (of "leaps", "fast", "travel"), "count", "inferred" (some note's hand is the app's guess), "bars", "what", "short", "doubt" (only where the place holds recognised notes still to check)}] in time order, "smaller", "caveats", "basis", "memo"}, or null for a piece of fewer than 8 bars. A fast run is 6 onsets or more of one hand, each at 8 notes a second or faster at the piece's usual tempo; a hand travels in a bar where it covers 19 semitones or more in 6 onsets or more; with the jumps (the rule of "character.leaps") they join into places while they come within 2 bars; a place is main with 3 jumps or bars or more, or two kinds, at most 3, the most kinds and then the most counted first; "less" where half the bars or more repeat and the notes were not heard. Fields added.

Also within 17 (version 1.15, places by their role and the harmony's moves; Andrei 2026-12-07 20:53–20:54Z): dna's "harmony" also answers "progressions" (at most 3, `ChordProgressions`: successions of 2–4 clear chords of the lane heard twice or more within a section of the form, a chord held over bars once, an unclear chord or two bars without one breaking them, each named in its longest form heard at least half as often, one of the rounds of the same chords in turn; the sections' own first), each {"chords": [{"symbol" (by its triad without an inversion's bass: a major, minor or half-diminished seventh is its triad, a dominant and a diminished seventh keep theirs), "degree", "function"}], "symbols" ("Am → E → Am"), "steps" ("T → D → T", or the degrees where a chord has no function), "line" (the map's sentence; where sections stand on it, the times it is heard in the sections of their letters and the others it is heard in, «· 6 раз, ещё в C»), "sections" (ids), "passages": [{"onset", "end", "firstBar", "lastBar"}]}, and each of its "sections" "stands" (the progression covering most of its bars when a third or more, the same shape, or null); its "cadences" each "title" ("Конец первой фразы A: полный каданс", the kind alone without a form). "ideas"' items answer "name" (what the idea is without its bars, "Тема", "Контраст · B"; empty where the title gives only its number). "work"'s places answer "place" (where the place sits in the form, `FormPlaces`: "Середина раздела B", "Конец раздела C, перед возвращением A", "Переход от A к B"; empty without a form); "what" says what the hand does there ("правая бежит тридцать вторыми вверх и обратно, около 10 нот в секунду"), "short", "text" and "memo" name the places by their role where the piece has a form. Fields added.

Also within 17 (version 1.16, lane howto, the 1.16 plan items 1–3, «Как сыграть»): understand takes "semitones" (as notation: the key the score shows) and answers "signs": [{"kind" ("timeSignature", "treble", "bass", "trebleOctave", "tablature", "keySignature", "sharp", "flat", "natural", "doubleSharp", "doubleFlat", "dot", "tie", "grace", "rest", "triplet", "tuplet5"…, "slur", "crescendo", "diminuendo", "accent", "fermata", "pedal", "metronome", "fingering", "chordName", "dynamics", "crescendoWord", "diminuendoWord", "ritardando", "accelerando", "aTempo"), "text" (one short line: what it is and how to play it), "where" ("bar 5", «в начале каждой строки» for a clef or the key signature in force)}], the signs the score draws in the selection's bars (`DrawnSigns`, read from the MEI notation writes, so never a mark the score does not draw), each kind once in the order first drawn; the time signature only where written (the piece's start, the bar after a pickup, a change). understand stays refused ("readOnly") on a view open only to be shown, a draft's included, so its "semitones" never meets a draft's own key there. understand's "character" facts gain "character.figures" (`HandFigures`: each hand's figure bar by bar, bars with the same figure joined, at most 2 lines a hand, both hands in one line where they match and that line counting in each hand's 2, so 4 lines at most, the chords as a move only where every bar's chord is clear, a place a line; none for a hand two tracks share; inferred where the hands are the app's guess) and "character.work" (`PieceWork.SelectionFact`: the selection's places of work by the strip's rules at the piece's usual tempo, at most 3, each named by its role in the form, else one line that there is none; only where the piece has a tempo) in place of "character.leaps", removed (the jumps are one of its kinds). A fact's place may carry "bars" ("bars 2–4", «такты 32–33, 35–36»), written only where set. dna's "work" counts two kinds more, "dense" (chords of 4 notes or more, or wider than an octave, in one hand on 3 onsets or more) and "crossRhythm" (the hands divide the felt beat three against two or four on 2 beats or more); its basis says so. Fields, facts and values added; a fact removed.

Also within 17 (version 1.10, guitar-fingers-core, decision record 0038 section 9): the guitar's left-hand fingers. Each of guitar.view's and drafts.guitar's "notes" carries "finger": 1 to 4 for a fretted note, 0 for an open string, derived from where the hand is at each onset as the engine laid the notes (drafts.guitar: as the draft keeps them, the player's «другая струна» included), never saved; the fingers of every note are worked out over the whole version, whatever bars are written. Both take "fingers" (true or false, false the default; anything else `badRequest`): true writes a `<fing type="suggested">` (Verovio's class "fing suggested", the app's colour) by each note on the staff (`startid` its id; an open string's "0", as the spec writes it) and by each fretted note in the tablature (`startid` its "tab-" id; an open string's 0 is its fret there), over the melody and under the bass, and adds the fact `guitar.positions` (how often and in which bars the left hand changes position, and the frets its first finger rests at; «Левая рука не меняет позицию…» where it stays). drafts.guitar writes notes an engine heard or read (all detected: a recording's or a scan's) whose source states no key in the key that fits them, as the draft's page (drafts.open) writes them; before, only a recording's. A field added; the project file stays version 21.

Also within 17 (version 1.10, fingering-core, decision record 0039): the piano fingering. fingering.suggest (`Showing`) answers the fingers the app suggests for a passage, worked out from its notes each time and never saved. It takes the passage as the marks do ("span" {onset, end}, "bars" {first, last} or "phrase"; else the selection, `badRequest` without one; the notes struck in it), "hand" ("both", the default; "right"; "left"), "strategy" ("all", the default; "fewerShifts"; "positions"; "phrases"), "handSize" ("small"; "medium", the default; "large"), "fixed" ([{"noteId", "finger"}]: fingers the player gave notes of the passage while the suggestion is shown, kept as they are with the player's own fingering, a note outside the passage or a finger other than 1–5 `badRequest`) and "semitones" (−12 to 12, 0 by default: worked out on the notes moved, as the transposed view shows them, without the player's own fingers, which belong to the written key, while "fixed" still holds; another value `badRequest`). A note's hand is the one its staff shows over the whole piece (`StaffHands`, the score's rule): its own, else that of its track's staff (a track on two staves split at middle C), and "handsInferred" is then true. It answers {"hand", "handSize", "handsInferred", "basis" (who chose the fingers for which hand, in the player's language), "handsNote" (that the hands were worked out by the app, or null), "strategies" ([{"strategy", "same" (the strategies that came out the same, answered once), "summary" (the trade-off line), "fingers" ([{"noteId", "finger" (1–5), "hand", "own" (the player's), "provenance" ("inferred", "userEdited" for the player's), "confidence"}]), "facts" ([{"id" (`fingering.passings`, `.shifts`, `.stretch`, `.awkward`, `.own`), "text", "places"}])}]), "differ" (the notes the strategies answered give different fingers), "unfingered" (notes of a chord of more than five in a hand)}. fingering.set also takes "fingers" ([{"noteId", "finger"}], at least one) in place of "noteId" and "finger": all written as one change of the marks (a suggestion kept, one undo), and answers the marks. notation of the piece writes a `fing` by each note with a finger of the player's own (over the right hand's staff, under the left's; none of the player's own with "semitones" other than 0, the fingers being for the written key; `xml:id` "fing-" and the note's id), and takes "suggestedFingers" ([{"noteId", "finger"}]): the fingers of a suggestion shown, written with `type="suggested"` (Verovio adds it to the class), a note with a finger of the player's own keeping it. Calls and fields added; the project file stays version 21.

Also within 17 (version 1.10, key-core, «Другая тональность», decision record 0027 section 10, the 1.10 plan): notation, playback (every "of", "guitar" too), roll, guitar.view and drafts.newGuitar take "semitones" (a whole number from −12 to 12, 0 the default: as written; anything else `badRequest`, the message naming the range). Whatever the call shows or plays moves by them through one rule (`Transposition.By`): the notes, a variation, the ossias and another version alike, their ids, times, hands and provenance unchanged, a note that would leave the MIDI range an octave less; every key signature moves by the interval's fifths (a tritone the way the semitones go; a piece that states none keeps none; notes heard in a recording with none stated are written in the key worked out again for the moved notes, D♭ major rather than C♯, the key a draft of them writes too: `Transposition.WrittenIn`), and the moved notes are written as the original ones were, moved by the interval's letters (`TransposedSpelling`: Für Elise's D♯ is F♯ in C minor; the roll's names alike). guitar.view and playback with "of": "guitar" work the version out from the moved notes, so the capo «auto» is chosen again. notation answers "key" {"semitones"; "original" and "shown", each {"fifths", "mode", "name"} in the player's language and the original's "inferred" (its mode read from the notes, or the key worked out by the app that the score writes for notes heard in a recording with no key stated), both null only where the score writes no key signature (no key is named that the page does not show; "shown" and the circle name a key worked out as the page writes it once moved); "written", «Пьеса написана в ля миноре», "The piece is written in A minor", «Тональность определена приложением: ля минор», "Key worked out by the app: A minor", or «Тональность в пьесе не указана», "The piece states no key"; "circle", the twelve keys of the original's mode ordered by fifths, each {"fifths", "name", "semitones" (from the original the nearer way, −6 to 5, as `Transposition.Semitones` counts them, so the app sends them as they are)}, empty with no key}. A draft open to be shown writes the notes its places moved as they were written (drafts.open, drafts.proposal and drafts.guitar; before, by the key signature alone: G♭ for F♯) and refuses "semitones" other than 0 as `unavailable`: a draft keeps its own key. drafts.newInKey («Сохранить в этой тональности», `piece`) takes "semitones" (not 0, else `badRequest`), "name" and "now" and makes, in one change, a draft of the whole piece whatever is selected: the Notes shown as its place's base and a `transpose` step of its journal by the semitones (as drafts.transpose adds one), named by the key it is in («В до миноре», "In C minor"), by the semitones where the piece states no key, or only one the app worked out for notes heard, which the draft's page does not show («−2 полутона»), and «На октаву выше» / "An octave down" for ±12; it answers the sources with "draft", "place" and "variant", as drafts.newGuitar does. The transposition such a draft is made with is part of it (its step's "origin" is "draft" in the project file): drafts.undo inside the draft stops before it, `unavailable` as with nothing left to undo, and taking the draft back is drafts.remove; transpositions added later by drafts.transpose undo as before. drafts.newGuitar with "semitones" keeps the move the same way, a `transpose` step its version is worked out over, its name saying where in the same words («Гитара · мелодия · в до миноре», "Guitar · melody · in C minor"; unchanged with 0). A call and fields added; the project file stays version 21.

Also within 17 (version 1.9, и-3, decision record 0038): each of guitar.view's "shapes" carries "baseFret", the fret its chord diagram starts at (1, the nut, while every finger is within four frets of it, else the lowest fret a finger holds), which the app's legend and chord card draw from. A field added.

Also within 17 (version 1.9, и-4, decision record 0038 section 8): project.summary (and the open answer's "project") answers "guitar": true for a piece with a guitar draft, for the library's guitar badge and its filter «Для гитары»; left out for none. A field added; the project file stays version 21.

Also within 17 (version 1.9, я-2, decision record 0038 section 8, project file 21, Andrei's answer 2 of the 1.9 plan): the guitar draft. drafts.newGuitar («Сохранить для гитары») takes "level", "capo" and "strategy" as guitar.view reads them, "name" (else «Гитара · мелодия и аккорды», by the level) and "now", and makes a draft of the whole piece, whatever bars are shown or selected, that keeps that guitar version on the standard guitar, each note's string and fret where guitar.view puts it; it answers the sources with "draft", "place" and "variant", as drafts.add does; a piece with no notes for the guitar is `unavailable`, said in the player's language. drafts.guitar takes "draft" (a guitar draft's id, else `badRequest`), "display", "title" (the draft's name by default) and "bars" {first, last} (of the draft's bars; "selection" is `badRequest`), and answers {"draft"} and every field of guitar.view, worked out from the draft's notes with its places over the engine's and written in the keys guitar.view writes (notes heard in a recording with no key stated: the key that fits them); the notes' ids are the draft's (`v_….n_…`, as drafts.open shows them), each note also has "chosen" (true where the player put it on that string), and "facts" may hold `guitar.chosen` (how many notes are on the string the player chose, and the bars). drafts.guitarString («другая струна») takes "draft", "note", "string", "fret" and "now", and puts the note there as a step of the draft's journal, the player's, when it is one of the note's "alternatives"; it answers the sources with "draft", "place" (the draft's place the note is in) and "step" (its number). A place not listed (not playable with the notes sounding with it) is `unavailable` with the reason in the player's language; the place the note has, or a note the draft does not have, is `badRequest`. The step is undone by drafts.undo, as every draft step; there is no redo. The drafts list ("drafts" of the sources and of project.drafts) gives a guitar draft's "guitar" {"level", "strategy", "capo"}, left out for any other. Calls added; the project file is version 21.

Also within 17 (version 1.9, и-1, decision record 0038): playback takes "of": "guitar", the guitar version's notes as guitar.view works them out for the same "level", "capo" and "strategy" (what sounds is what the view shows), with "voice" ("all", the default; "melody"; "bass") one line alone, on the piece's timeline and with no pedal (a guitar has none); any other "voice" answers `badRequest`. The answer's "hands" are still the piece's.

Also within 17 (version 1.9, я-1, decision record 0038, Andrei's go of 2026-12-02): guitar.view (`Showing`, `OpenFirst`) answers the piece's guitar version, worked out from its notes and never saved. It takes "level" ("melody", the default; "melodyAndBass"; "melodyAndChords"), "capo" (a fret 0–7, or "auto", the default: chosen at "melodyAndChords" where most chords are easy open shapes, 0 otherwise), "strategy" ("comfortable", the default; "low"), "display" ("both", the default: the notes in the treble clef an octave down over the tablature; "notes"; "tab": the tablature with its note values), "title" and "bars" as notation takes them; another value is `badRequest`. It answers {"mei", "staves" (clef "treble8" and/or "tab"), "excerpt", "level", "strategy", "display", "instrument" {"tuning" (the open strings' MIDI pitches from string 1), "frets"}, "capo" {"fret", "auto"}, "melody" {"shift" (semitones the whole line moved), "singleLine"}, "notes" (the bars written: [{"id" (the piece's; "tab-" + id for the note in the tablature, "tab-c_" + the first note's id for the group struck together), "voice" ("melody" or "bass"), "pitch" (as the guitar plays it), "written", "onset", "end" (as the guitar holds it), "string", "fret" (from the capo), "provenance", "confidence", "alternatives" [{"string", "fret"}]}]), "chords" ([{"onset", "end", "bar", "beat", "symbol" (as it sounds), "shape" (as the hand holds it under the capo), "simplified" (a seventh left out), "confidence", "uncertain"}]), "shapes" (the legend, each once in order: [{"name", "frets" (string 6 to string 1, null not played), "baseFret" (since и-3), "open", "easy"}]), "facts" ([{"id" (`guitar.melody`, `.folded`, `.arpeggio`, `.bass`, `.bassMoved`, `.chords`, `.seventh`, `.capo`, `.highest`, `.hard`), "text", "places"}])}. Which levels, capos and strategies a player may ask for (Pro) is the app's to check. A call added; the project file stays version 20.

Also within 17 (version 1.8, з-5, decision record 0037, Andrei's go on the 1.8 plan, 2026-12-01): a recording's bars taken from the piece's Notes. sources.notes.hear takes "reference" (the id of the piece's Notes to take the bars from: the working ones or other Notes, never notes heard in a recording or a version; none for the bars guessed as before, 0016) and "entered" ({"signature", "quarterNotesPerMinute", "pickup" in 16ths}, each optional: what the player entered, which comes before the Notes and the guess; the signature is taken as given, the tempo and pickup go over the "hint"), and "hint" takes "pickup" too; it answers "frame" for the new Notes. A "reference" no longer among the piece's Notes (removed while the recording was with the server; v1.8 р-1) is no bad request: the notes heard are kept, written by the recording, and "refused" says «Ноты, выбранные опорой, убраны из пьесы — ноты записаны по записи» / «The Notes chosen as the reference were removed from the piece: the notes are written from the recording»; the same for sources.notes.frame. frame ("id", the working notes by default; `Showing`) answers {"frame": null for Notes not heard in a recording, else {"id", "applied", "reference": {"id", "name", "removed"} or null, "line" (the line of honesty, «Такты, размер и доли выведены из нот «…», опорных точек: N; …», with «Опора удалена: такты остались как были.» once the Notes are removed; null when not applied), "overtones" («Вероятных призвуков: N (серые)», null for none), "artefacts" (the ids of the grey notes), "refused" (why the Notes asked for were not applied, «Совпало 18 % нот — ноты записаны по записи», only in the answer of the call that asked; null otherwise), "entered" ({"signature", "quarterNotesPerMinute", "pickup"}, each null when not entered; null for nothing), "offered" ([{"id", "name", "working"}], the Notes that can be the frame)}}, and beside "frame", always, also before any Notes are heard in a recording (lead, з-5, for «Опора ▾»): "offered" (the same list: the piece's Notes but versions and Notes heard in a recording, the working ones first) and "signatures" (the metres the player may enter, [{"signature": "3/4", as "entered" takes it, "sixteenths": 12, the bar in 16ths}] for 2/4, 3/4, 4/4, 3/8 and 6/8; з-6 review 1 made each an object, before any release); a piece with no notes yet (a PDF, or only its recording) answers the frame call too, with "frame" null, "offered" [] and "signatures" (0037 case 2). An "entered" pickup of a bar or longer (of the metre entered, else of the longest offered) is `badRequest`. sources.notes.frame ("id", "reference": an id or null, "entered"? ({} for nothing; left out keeps what was entered), "tempo", "starts", "hint" as for sources.notes.hear, the beat found afresh in each section by default) writes a recording already recognised again on the frame from those Notes, or with null by the recording (0016), keeping the notes heard, their Check flags worked out again; Notes with corrections answer `unavailable` with the reason for the player, «Такты и ритм здесь не поменять: в этих нотах есть ваши правки, а они привязаны к тактам, в которых сделаны.» / «The bars and rhythm cannot change here: you corrected these notes, and your corrections belong to the bars they were made in.» (carrying the corrections to the new bars is a later item), Notes not heard in a recording, a missing "reference" or one that cannot be the frame `badRequest`. It opens the piece again, as sources.makeWorking, and answers as open with "frame". notation of the piece's own notes heard on such a frame writes each bar with the Notes' rhythm (0037 section 7) and answers "artefacts" (the grey notes' ids, for the comparison's colour of a likely artefact; left out when none). check answers the seams of the frame as flags `referenceLeft` («Шов опоры: с такта N такты по записи»), `referenceBack` («Шов опоры: с такта N снова по нотам», or «Опора: с такта N такты по нотам» when no bars before followed the Notes, after free playing) and `referenceJump` («Переход в нотах: такт 23 → 10»), each named «Шов опоры» or «Переход в нотах». Calls, fields and reasons added; the project file is version 20 (a recording Notes' `frameReference` and `frameEntered`), `minReader` 18: a build of 1.6 or 1.7 opens it read-only, keeps the frame whole and answers project.pulled and project.resolve with it byte for byte; a seam flag it keeps whole on the working notes and hides other recording Notes that carry one, their entry kept as unknown.

Also within 17 (version 1.7, p-2, the score-reading spec 6, Andrei's decision 3 of the 1.7 plan): the library's playlists as a file of their own ([playlists-file.md](playlists-file.md), `motiff-lab-playlists` version 1), on piece 0, the file as its text in "file" (none: no playlists yet). playlists reads it by the rules; playlists.create ("name", "pieces"?), playlists.rename ("id", "name"), playlists.delete, playlists.add, playlists.remove ("id", "pieces"), playlists.move ("id", "pieces", "before"?), playlists.forget ("pieces") and playlists.rekey ("pieces": [{"id", "formerIds"}]) edit it; playlists.migrate ("file"?, "pieces": [{"id", "playlists"}] in the library's order) moves the pieces' playlists into it (none: makes it; since p-4's review 1 also into a file there, a piece at the end of a playlist of its name). Each answers {"file", "readOnly", "playlists": [{"id", "name", "pieces"}]}, create and rename also "id" and "taken" (a name another playlist has whatever the letter case changes nothing and answers that playlist). playlists.resolve ("here", "savedHere", "online", "savedOnline", "base"?, "pieces"?: the library's re-keyed pieces as playlists.rekey takes them, applied to the three copies first) merges two copies three-way and answers {"file", "upload", "merged", "readOnly", "conflicts": [{"in", "id"}]}, "in" one of "playlists.name", "playlists.pieces", "playlists" (a later build's copy kept without this device's changes) or an unknown field's path. A playlist not there answers `notFound`, an edit of a later build's file `readOnly`. Calls added; the project file stays version 19. Since p-4 (the iPad's library on the playlists file) project.save and every call that answers a project file write no `metadata.playlists` (read still, for playlists.migrate); project.metadata's and library.confirm's "playlists" stay in the open piece only, and parts.split's "playlist" is answered for the app to put the pieces on it. The settings catalogue no longer has `score.layout` (a dormant second model of the page layout, «Вид страницы» owns it, e-3).

Also within 17 (version 1.7, p-1, the score-reading spec 4.3, Andrei's decision 3 of the 1.7 plan): the project file is version 19, with the piece's «Ноты крупнее» step (`workspace.largerNotes`). largerNotes answers it, {"step" (0, the A4 layout, to "maxStep"), "percent" (the notes' size, 100 + 10 × step) and "maxStep" (10)}, and largerNotes.set takes "step", a whole number from 0 to 10 (any other, or none, answers `badRequest` and changes nothing), keeps it in the project, which project.save writes, and answers as largerNotes; both on a piece with notes only (a PDF piece answers `noNotes`), as the PDF view is never laid out again. Calls added; a file of version 18 or earlier opens at step 0, and a call that answers the file writes version 19.

Also within 17 (version 1.6, c-17a, #321, #322, the 1.6 plan's decisions 9, 14 and 16): project.resolve takes "base", the copy both last agreed on, and "sendsFile" (true: the app writes "file" here and sends it when "upload" is true; without it, as the iPad before c-17b, it sends "here", so "upload" is true only when "here" was saved last and "copy" then keeps the online copy unless it adds nothing; when "upload" is false, "copy" keeps "here" unless it adds nothing to the online copy, as the file such an app writes is never sent and the next download writes over it), and merges the two copies entity by entity against it (`ProjectMerge`): it answers "conflicts" ([{"in", "id"}], what of the copy that lost "file" does not hold; "id" is null for a field merged whole and for all the corrections of a copy whose notes are others; "copy" is null when there is none, and set whenever there is one), "merged" (false when the merge failed its self-check, 0026 C5: the one saved last was kept with the other's Notes, "copy" holds the other unless it adds nothing, and "upload" is false; false too when either copy is a later build's, which is never merged: "file" is the online copy as project.pulled keeps it and "copy" this device's, a later build's read-only, else unless it adds nothing, and "upload" is false) and "readOnly" (true when "file" holds a copy a later build saved: kept here, never sent; "upload" is then false). The marks on a PDF's pages ("originals" → "marks") merge mark by mark, three-way against "base" (one erased on one side and unchanged on the other goes) or, without it, as a union (a stroke by id, a bookmark by page; "in": "originals.marks.ink" or "originals.marks.bookmarks"), the online copy bringing its own; project.pulled keeps the online copy's, unless it has none (v1.6 r-3: two iPads that hold the PDF both write them). project.pulled answers a later build's copy as it came, with "readOnly": true, rather than refusing it; project.join leaves such a file out rather than failing as a whole. project.sync takes "deletedHere" (the player removed the piece here) and answers "deleteOnline" for it, or "download" when it changed online since. A copy re-keyed from the online id (`formerIds`) resolves with it under the online id. Fields and a step added; the project file stays version 18.

17 removes "level" and "levels" from the phrases answer (version 1.6, c-13, the 1.6 plan's decision 18), and so from every answer that carries the phrases (phrases.edit, phrases.reattach): the level shown, always "phrase" since 14, and the three levels with "available" and "count", which no app read. "units" (each with its "level"), "edits", "evidence", "own", "sections" and the anchors answer as before; a request may still ask for the units of a level with "level". A change of what a call answers; the project file stays version 18.

### 16

Also within 16 (version 1.6, c-14d, #318, 0026 C1): a phrase is an object of the project, a stored anchor `ph_` (32 hex digits of the SHA-256 of "phrase|{onset}|{end}", taken when it is minted, so two devices mint one id for one phrase; it never changes). idea.keep attaches the idea to the anchor of its phrase (`Observation.Home`), resume.save a point open in phrase focus on a phrase to that phrase's, each minted when the phrase has none; ideas and resume points answer "anchor" (null when attached to none). phrases.edit carries the anchors with the player's boundaries (a moved start takes its phrase with it; two anchors on one phrase become one, the smaller id kept) and a point in phrase focus with its phrase; each step answers "step", its number in this opening, and a "restore" (Undo, Redo) that sends it back puts the anchors back as that step found them (when the edits now are those it left) or left them (when they are those it found); with no "step", one of an earlier opening or one past the latest 100, the anchors follow the edits as any other's, and the answer's "step" is null. The phrases answer says each phrase's "anchor" (null while nothing is attached to it), "anchors" (each with "id", "onset", "end" and "phrase", the number of the phrase it is, null when the notes or their analysis changed so it is no phrase any more) and "unmatched", how many are null; the new call phrases.reattach attaches all of those again, each to the phrase that holds its start, else that it overlaps most, as one step, answering the phrases with "reattached". A call and fields added; the project file stays version 18 (`phrases.anchors`, an idea's and a resume point's `anchor`).

Also within 16 (version 1.6, c-14c, #317, 0026 S3 and C4): the ids of what a piece makes (motifs, variations, ideas, resume points, bookmarks of the notes and of a PDF's pages, categories, margin notes, highlights, drafts with their places and variants, groups of steps, Notes after the first, versions compared, every original but the first PDF) come from the facade's `IdSource`: the native build's is random ("b_" and 32 hex digits, `IdSource.Random`), a facade made without one numbers them as before ("b_0002", `IdSource.Numbered`), so the answers of the fixtures do not change; drafts.bridge, drafts.carry, sources.notes.hear and sources.notes.recognise answer the ids the change made. `open` takes "onlineIds", the ids of the app's projects saved online: a project file whose id is numbered ("p_0003") and not among them opens re-keyed to the C4 id (`ProjectIds.Rekeyed`), its project answering the new id and "formerIds" (the ids it had, oldest first; left out when none), and is saved so; without "onlineIds", for a piece saved online or a file of a later version, the id stays. Fields added; the project file stays version 18 ("formerIds").

Also within 16 (version 1.6, c-14b2, «Как напечатано» step 3, the 1.6 plan's decisions 15 and 16): sources.notes.recognise puts a triplets mark in (a voice with no triplet that runs to half as long again as its bar re-timed in 3 in the time of 2 with its tuplets written, for "no" one all in triplets that runs to two thirds of it taken out of them, exact in the divisions; otherwise `MarkUnfit`, the notes as read) and counts a bar read badly as used only where the merge read it again from another engine, else `MarkUnfit` (a bar read badly that was used is not carried to the new Notes; one not used is); a page of scan.join's "replace" may be {"page", "readings", "evidence", "bad": [bars as "score" numbers them]}, merged as a page of "pages" (it then answers "merge"), each bad bar taking another engine's reading than "score" (the working notes' music) has there (a reading is the one taken before when the score with it gives the bar's notes, repaired, or repaired with the marks of "file" put in), level "check" with its variants (the reading taken before among them) and crop, marked read again in the score (`<other-direction print-object="no">Motiff Lab scan: read again from another engine</other-direction>`), which check flags `readAgain` (`CheckReason.ReadAgain`); with "file" (the piece's project file) and "original", scan.join answers the bars, check and "fingerprint" of the notes with the working notes' marks put in, as sources.notes.recognise makes them, so Check finds the crops and the engines' readings kept by that fingerprint, and each variant as those notes would be with it chosen (the page merged again with the variant's staves, the marks put in): the staves where it then differs, a variant that no longer differs left out. Fields and a reason added; the project file stays version 18.

Also within 16 (version 1.6, c-14b1, «Как напечатано» step 3, the v1.4 plan's answer 5): check.mark and check.unmark keep and take away the player's marks «что не так» on working notes read from a PDF or photos ({"kind": "meter", "key", "clef", "octave", "triplets", "hands" or "badlyRead", "bar", "last", "staff" for a clef or octave, "value": "5/4", "-3", "treble"/"bass", "8va"/"8vb", "yes"/"no"}; one of a kind at the same bar and staff takes the earlier one's place, and over bars it joins the marks of its kind, staff and value it overlaps and takes its bars from those of another value; other notes refuse them, "unavailable"), each answering as check, which answers "marks" (each as the file keeps it, with "text"); sources.notes.recognise puts the working notes' marks of the PDF read again into the new reading (hands, clef, octave, key, time signature; triplets and a bar read badly are kept and wait for c-14b2), carries them to the new Notes on their bars (a mark whose bar's music starts no bar there placed where its music lies and not put in), flags a bar whose mark the reading cannot take (`MarkUnfit`) and answers "marked": {"used", "unfit", "bars", "text"}. Calls and fields added; the project file stays version 18 (`scan.marks`). (c-14b2 puts triplets and a bar read badly in, above.)

Also within 16 (version 1.6, c-14a, #314, #315): the project file is version 18. The project answer says `"readOnly": true` for a file of a later version whose `minReader` this build meets, opened read-only, and lists in `"newerVariations"` and `"newerIdeas"` the ids of the variations and ideas kept whole for an operation this build does not know; a call that answers the file refuses such a project (`readOnly`). The settings catalogue no longer holds `phrases.granularity`, so overriding it answers `badRequest`; the answers' `level` / `levels` fields stay. `document.read` takes `"unread"` and `"read"`, the PDF pages no engine read and those of them read since, kept in the scan's notes; `scan.insert` takes `"pdfPage"`, the PDF page it puts in, which counts as read; check answers `"unreadPages"` and `"readPages"`. Fields added.

16 removes bookmark.structure (version 1.5, c-16b, #366), a Structure bookmark for each detected sentence, which no app sends since the Contents files the form's sections with bookmark.form (#347); it answers unknownCall, as the calls 14 and 10 removed do. bookmark.form answers as before, and the project file stays version 17: Structure bookmarks the removed call made open and save as any other bookmark.

Also within 16 (version 1.5, c-11b, the v1.4 plan's answer 5): sources.makeWorking moves the work kept in ticks with the piece (bookmarks, a title still by their bars retitled, phrase boundaries at every level, resume points, ideas kept with a note alone, the versions compared: their anchors, bars dismissed and Check flags) into the new working notes by bars, as the two are matched for the corrections carried (`ReadingMatch`, `FollowedWork`), a place in a bar with no match kept where the music before it went; when there was such work it answers "followed": "moved" (how many bookmarks, phrase boundaries of the level shown and ideas moved with their bars), "near" (how many were in a bar with no match), "bars" (where those are now) and "text" (the toast's line, or null); without such work the answer is as before. A field added; the project file stays version 17.

Also within 16 (version 1.5, d-11, DRAFT-11: «С ассистентом · Pro» on the card «Новый черновик»): drafts.findNewOnRecording answers, before a draft is made and nothing changed, the stretch of each of the piece's recordings that is the music of the fragment the «В черновик» sheet reads, as drafts.findOnRecording answers it for a place (the Notes the fragment is taken from left out, "recordings" how many were searched), each with "techniques", the приёмы the new draft's first place would have with it; drafts.add of a new draft takes "recording", those Notes, and makes the draft with that stretch as a variant of its first place in one change, answering "recording", the variant's id, and refuses it ("badRequest") into a draft that is there, this piece's or another file's (`DraftRecordingRequest.FindNew`, `WithStretch`, `OnRecording`); a call and a field added. The project file stays version 17.

Also within 16 (version 1.5, r-2a, #821): project.save never writes over a saved variation but the working chain's own earlier save: the chain shown goes under the id of the variation it was opened from, and a chain that went (try, select, idea.open, variation.clear, a correction) leaves its saved copy as it was, the next one saved beside it; select or idea.open on another passage, while the working motif has variations saved, leaves it in the file as it was and saves the passage beside it under a new id, which passes the motifs this build does not know by. No field changes; the project file stays version 17.

Also within 16 (version 1.5, r-2a): "bar" is optional in every corrections call, as it was in corrections.layer and .drop; without it the call answers for the piece's first bar, 0 for a pickup, so the note editor with no selection sends none rather than a bar 1 the piece may not have. A field made optional; nothing else changes.

Also within 16 (version 1.5, i-7, the v1.4 plan's answer 9): check answers "pageStarts", where each page of a scan's notes starts and ends as scan.join joined the pages read ("page", "bar", "tick", "lastBar", "lastTick"; empty for other notes), so the app marks a page of the PDF no engine read at its place; scan.insert no longer refuses a page for the bookmarks, which move on by the page's length with the resume points (a span across its place takes it in, a title still by its bars retitled; `FollowedWork.Inserted`), where it put resume points at or after the page back to the start; and a page merged from several engines' readings whose backbone is homr takes the time signature that two or more of the engines reading the printed signature agree on, counting only engines that wrote a signature at or before the bar (#647, `ScanMerge.PrintedMeters`); and scan.insert no longer refuses a page sent without "reports" into notes that keep reports: the notes then keep none (one report per page or none). Fields added; the project file stays version 17.

Also within 16 (version 1.5, r-2b, the lead's decision of 2026-11-27): scan.insert no longer refuses a page for phrases, ideas, motifs, variations or marks on the notes: they move on by the page's length by the same rule as the bookmarks (`FollowedWork.Inserted`), what names a note by its id (a motif, an idea's variation, a highlight, a finger) naming it among the notes with the page (`NoteEditLog.IdsMovedOn`); it refuses ("unavailable") while the notes are compared with a version, assembled, in a draft or keep what a later build wrote, and when a motif or an idea's variation stands across the page's place or names a note not there the same. No field changes; the project file stays version 17.

### 15

15 renames the chosen tempo of reference.explorer's answer (version 1.4, c-5): it was a second "tempo" beside the playback's "tempo" object, which a strict JSON reader refuses, and is now "chosenTempo"; the playback's "tempo" and "tempos" and "tempoChoices" stay. The iPad reads the playback's object, so it reads the answer as before.

Also within 15 (version 1.5, c-15b, #352): a circle of dna's "circles" that rests on recognised notes still to check, and is drawn as uncertain for it, answers "doubt", where they are (as its keys and chords do since 11); written only then, so the answer about imported notes is as before; a field added.

Also within 15 (version 1.5, c-11, «Как напечатано» step 2): sources.notes.recognise carries the working notes' corrections and the bars the player confirmed over to the new Notes when the working notes are a reading of the same original (`ReadingCarry`), the corrections carried in one group, and then answers "carried": "carried", "byReading" and "notCarried" (how many), "bars" (those with a correction not carried), "confirmed" (the bars confirmed again) and "text" (the toast's line, or null); without a carry the answer is as before. A field added.

### 14

14 removes phrases.level and its "remember" (version 1.2), which no app sends since the score's phrase marks; it answers unknownCall. "levels" and phrases.granularity stay, so a file carrying the setting opens as before.

Also within 14 (version 1.3, ADR 0035 section 5): a page of scan.join's "pages" may be its readings by several engines, [{"engine", "musicxml"}], merged staff by staff (`ScanMerge`), and such a page answers "merge": its engines and each bar's "level" (sure, probable, check) with the engines of each staff; a page sent as text and "score" with "replace" answer as before; a form and a field added.

Also within 14 (c-1b): such a page may be {"readings": [...], "evidence": the scan server's page evidence}, the evidence settling the staves no two engines agree on (`ScanEvidence`); a form added, the answer as before.

Also within 14 (v1.3 i-2, ADR 0035 section 6): scan.join answers "fingerprint" (the score as its Notes keep it) and a merged bar to check its "variants" (the engines' other readings of its staves to check) and "crop" (its box on the page image); check answers "fingerprint", the working notes' music; corrections.variant puts a variant in that bar as the player's corrections, one group undone whole by corrections.undoDraft; fields and a call added.

Also within 14 (v1.3 i-1b, Andrei 2026-11-24): scan.insert puts a page no engine read, read again by itself, into the same Notes of a project file, the player's corrections carried over and the bars after it numbered on; a call added.

Also within 14 (version 1.4, c-2, the call registry): on a piece without notes, a name it does not hold answers
"noNotes" whatever the request's fields; a name starting "sources." with a "language" that is not text answered
"badRequest" before. No app sends such a call.

Also within 14 (version 1.4, c-3, the plan's F1 and F2): drafts.movePlace moves a place of a draft to an index among its places, dropping the «Оставить» of a seam whose place has another before it now (`DraftRequest.Move`); drafts.findOnRecording answers the stretch of each of the piece's recordings that is a place's music and drafts.addFromRecording puts one in as a variant of the place, «Найти на записи» (`DraftRecordingRequest`, `OnRecording`); both changes of structure are undone by drafts.undo while the piece is open; calls added. The project file stays version 17.

Also within 14 (version 1.4, c-3b, Andrei's answers of 2026-11-26): drafts.length answers how long a place is in the bars of its source and whether it can change, drafts.resize cuts its base again from those Notes over other bars, the steps and seams kept as they are outside the new span dropped (`DraftLengthRequest`, `PlaceLength`); drafts.carryPlaces answers where a приём of a place fits in the draft's other places and drafts.carry puts in, for one of them, a variant music-core builds with that приём (`DraftCarryRequest`, `TechniqueCarry`); drafts.movePlace also drops a bridge place whose neighbours change, and drafts.resize one whose seam's edge moved, its steps in "dropped", a bridge place itself is not moved (unavailable), and a bridge put in or left drops the «Оставить» of the seam after it; changes of structure undone by drafts.undo while the piece is open; calls added. The project file stays version 17.

Also within 14 (version 1.4, c-4, «Как напечатано» step 1): notation writes notes with a source record (read from a PDF,
or imported MusicXML) as the score prints them where the record fits, and answers "appWrittenBarCount", the bars the app
wrote where it does not (null for notes without a record); a field added.

### 13

13 removes the calls of the bar-by-bar merge, which left the iPad in version 1.1 (ADR 0034, section 8) and which no app sends: those of 7 (performance.merge, its .open, .choose, .own, .undecide, .undo, .redo, .reset, .cancel, .apply, .undoApplied, .notation and .playback, and performance.putBack) and performance.remove of 4, as 10 removed calls; they answer unknownCall, and a performance no longer tells "mergedAt" and "mergeKept". A version is removed as other Notes are (sources.notes.remove). The project file stays version 17 and reads a performance's "taken" and "merge" and writes them back as before.

Also within 13 (version 1.1, ADR 0034 section 9 step 2, the iPad's step 5): drafts.sheet, drafts.add, drafts.open, drafts.rename and drafts.remove (`DraftRequest`), on the piece open, on Notes or a version open only to be shown, or with "into" from another piece; sources.layers and the Sources sheet's answers gain "drafts", their views the kind "draft", which sources.view.hide hides as any other; calls, a field and a value added.

Also within 13 (version 1.1, ADR 0034 section 9 step 3, the iPad's step 6): drafts.techniques answers the приёмы of a place with their numbers, kinds, labels, confidence, whether sure, and where each is found, drafts.take and drafts.leave take or leave one everywhere or at one bar, drafts.takeSure takes every sure one as a group, drafts.takeFrom a hand or a span of a variant, drafts.undo the draft's last step (`DraftTakeRequest`); calls added.

Also within 13 (version 1.1, ADR 0034 section 9 step 4, the iPad's step 7): drafts.seams answers a draft's seams, what differs of key, meter and tempo either side and what is offered, drafts.transpose and drafts.tempo add the step an offer names, drafts.leaveSeam keeps a seam as it is (`DraftSeamRequest`); calls added.

Also within 13 (version 1.1, the iPad's step 7, the draft's map): drafts.open gives each place its variants and steps and the draft its shelf, drafts.place moves a variant and drafts.base chooses a place's base (`DraftRequest`); calls added; drafts.undo takes them back while the piece is open (a draft's structure is its state, not in its journal).

Also within 13 (version 1.2, the phrases spec, «Engine»): the phrases answer is the one answer of the score's marks: a phrase's start tells "bar", "beat", "found" (what a moved one replaced), "close" and "why" («Почему здесь»), a phrase its "motifs", the answer "own" and "sections" (dna's form, each with its "phrase", bar and beat); phrases.edit takes "move", "start", "remove", "putBack", "resetAll" (the phrases only, "replaced") and "restore" with "expected" (Undo, refused when stale), answering "previous" and "changed"; fields added. A piece opens in phrases, no edit moves a bookmark. 

### Earlier

Contracts 1 to 12: ADR 0020 ([0020](architecture/adr/0020-music-core-facade.md)), point 2.
