# The playlists file, version 1

**Status (2026-11-28, version 1.7, items p-2, p-3, p-4):** music-core reads, writes, edits, moves and merges it (`MotiffLab.MusicCore.Projects.Playlists`, the facade's `playlists.*` calls); the API keeps one per player and the iPad's sync pass sends and merges it (p-3, "Online" below); the iPad's library keeps it and shows and edits its playlists from it (p-4, "On the iPad" below), and the pieces no longer write `metadata.playlists`. Andrei's decision 3 of the 1.7 plan (format 19, «2 да»); the lead's decision 3: a playlist has one owner, this file, and its pieces are not kept in the pieces as well.

A playlist is a record of the library of its own (the score-reading spec, section 6): a name the player gives and the pieces they put on it, in their order. Before 1.7 a playlist was only a name in each piece's `metadata.playlists` ([project-file.md](project-file.md), "Title, composer, tags and playlists") and existed while a piece was on it. The file sits beside the project files on the device and online as one document per player; it never holds a piece itself, only the pieces' project ids.

## The document

```jsonc
{
  "format": "motiff-lab-playlists",
  "version": 1,
  "minReader": 1,                       // the oldest version that may read the file
  "playlists": [
    {
      "id": "list_…",                   // "list_" and 32 hex digits
      "name": "Бах",                    // one line, unique in the file whatever the letter case
      "pieces": [ "p_…", "p_…" ]        // project ids, each once, in the player's order
    }
  ]
}
```

`PlaylistsFile` writes it by hand, as `ProjectFile` writes a project, so the same playlists give the same bytes (indented, texts outside ASCII escaped). The playlists stand in the order they were made; the library shows them in its own order.

## Reading

- **Not a playlists file** (not JSON, not an object, another `format`) is refused. `version` and `minReader` are whole numbers of 1 or more, `playlists` an array, each playlist an object with a text `id` (not empty, no two alike), a text `name` and `pieces`, an array of texts; anything else is damage, refused with what cannot be read.
- **By the rules:** a name is read as one line (runs of white space one space, ends trimmed: `PieceMetadata.Clean`, as a tag's or a piece's playlist's) and an empty one is damage; a piece twice on a playlist is there once, at its first place; two playlists of one name whatever the letter case are one, the first, the later one's pieces after its own (`LibraryPlaylists.Joined`). A file another writer made reads so; written again, it is the file by the rules.
- **Unknown fields** at the top level and in a playlist are kept and written back after the known ones, in the order they came (0026 S6).
- **A later version:** a file whose `minReader` is above 1 is refused ("These playlists were saved by a newer version of Motiff Lab", in Russian «Эти плейлисты сохранены более новой версией Motiff Lab»). One of a later `version` whose `minReader` is 1 is read as this layout, every unknown field kept, and is **read-only** (`LibraryPlaylists.Newer`): shown, written back with its own `version` and `minReader`, never saved (`PlaylistsFile.Save` refuses it, and so does every edit call, `readOnly`).

## The rules

The edits are pure (`LibraryPlaylists`), each answering the playlists it makes:

- **Make** a playlist with a name, empty or with pieces: it goes at the end with a new random id (the facade's `IdSource`, so two devices never make one id) and stays while it has no piece. A name another playlist has, whatever the letter case and the white space, makes nothing and answers that playlist (`taken`), so the app offers to open it (spec 6.5). An empty name is refused.
- **Rename:** the same rule; the playlist may change only the letter case of its own name.
- **Delete:** the playlist goes; its pieces stay in the library and on the other playlists.
- **Add pieces:** at the end, in the order given, each once; one already on the playlist stays where it is. A piece may be on several playlists.
- **Remove pieces** from one playlist; they stay in the library and on the others.
- **Move pieces** (a drag of one row or several): the pieces named go, in the order given, before the piece named, or to the end; a piece not on the playlist is passed by; moving before a piece that is not on it or is moved itself is refused.
- **Set the pieces:** the playlist holds exactly the pieces given, in their order, each once (since 1.35 the stack's «Обновить плейлист» and its undo): one edit, so no copy kept or sent between two holds half of it.
- **Forget pieces:** a piece the library no longer has (deleted here, or on another device) goes from every playlist.
- **Re-key:** a piece kept under an id it had before (`formerIds`: a numbered id re-keyed, a copy merged under the online id, #317) is put under its id now, once, at its first place, so it stays on its playlists.

«Держать на этом iPad» (version 0.5) is not in the file: it is this iPad's choice, kept by the app on the device by the playlist's name (`KeptCopies`), never online.

## Moving the pieces' playlists here

The playlists are moved from the pieces' `metadata.playlists` (`playlists.migrate`), losing nothing, each piece once on a device: the first time, with no file yet, the app sends every piece, in the order the library lists them, with the names it holds; after that, each piece that comes to the device still naming playlists (a copy an earlier build saved online, fetched by the sync or by «Получить здесь»; a project file an earlier build wrote, opened from Files; a file that could not be read the first time), with the file as it is (the lead's decision 23 as review 1 of p-4 revised it: not once per folder only). A name a playlist there has, whatever the letter case, takes the piece at its end, once; another makes a playlist at the end. A later build's file is refused (`readOnly`): the pieces keep their names for the next time. A playlist comes in the order its name is first met, spelled as first met; its pieces stand in the order sent, which is the order the library showed a playlist's pieces in until 1.7 (from A by title, as the list is ordered by default), so nothing moves. Names are cleaned and taken whatever the letter case, as the library took them. The id of a playlist moved is of its name: `list_` and 32 hex digits of the SHA-256 of `playlist|` and the name in capitals (`ToUpperInvariant`, as names compare whatever the letter case; `IdSource.Hashed`), so two devices that move the same pieces make the same playlists, and the merge takes them as one.

Since p-4 the pieces no longer write `metadata.playlists` ([project-file.md](project-file.md), version 19; the lead's decision 11): a file of an earlier build is read with it, for this move, and written again without it.

## On the iPad

`Playlists.json` beside the environment's project files (Documents, Documents/Test), written only by `Platform/PlaylistsRecord` (one per folder, on the main actor) and only with music-core's answers. The pieces' old playlists go into it (`PlaylistsRecord.move`, `playlists.migrate`) when the library reads the folder (every piece the first time, in the library's order, then any read later still naming them), when the sync fetches a copy that names them (the file kept here no longer does), when «Получить здесь» writes one and when a project file from Files is saved here; the ids of the pieces moved are kept beside, in a hidden `.Playlists-moved.json`, so a piece is moved once (also when it comes back under another id: one of its `formerIds` moved counts, and its id now joins them) and one the player took off a playlist is not put back. While the file here cannot take them (damaged or a later build's) nothing loses the names: the sync does not take a fetched copy that names playlists until a pass can move them, «Получить здесь» keeps the copy as it came, and a project file from Files is kept here as it was opened, for the library to move them when it reads it. The order of the move and the sync's step does not matter: a file the sync took here first gets the pieces' playlists after it, at the end. A file there that cannot be read (not text) is damaged, not absent: no edit is made over it and the sync never writes over it. Every edit (the library's, a folder import putting a piece on its folders' playlists, a split putting its pieces on the collection's) is a `playlists.*` call on the file as it is, written only while it still is (a sync's file written meanwhile is edited again). A piece deleted here is forgotten on every playlist; a piece back with `formerIds` that a playlist still holds under one of them is re-keyed. The library reads the file again after each edit and after each pass; a later build's file is shown, never edited, and says so in one quiet line, as does a later build's copy online (`playlistsNewerOnline`); a file that cannot be read shows no playlists and says so; one line at a time (`LibraryModel.playlistsNote`, E-playlists-6). A folder import or a split that could not put its pieces on their playlists says so on its line. Clearing the Test library deletes Test's file and `.Playlists-moved.json` with its project files.

## Sync

Two copies (this device's and the online one) merge three-way against the copy both last agreed on (`PlaylistsMerge`, `playlists.resolve`), by the principles of a project's merge ([project-file.md](project-file.md), "Sync"; 0026 S4, S5, C2):

- **Re-keyed pieces first.** The app sends the library's re-keyed pieces (`pieces`: [{`id`, `formerIds`}]); the base and both copies are re-keyed by them before they merge (`LibraryPlaylists.Rekeyed`), so a piece kept online under an id it had before is neither a piece added nor one moved to the end, and a playlist deleted on one side is not kept for it.
- **By playlist id.** A playlist changed on one side only takes that side; added on either side, it comes in; deleted on one side and unchanged on the other, it goes, and so it does when the other side only took pieces off it (the player removed them, or a deleted piece was forgotten); deleted on one side and renamed, given pieces or reordered on the other, it stays with the change, so nothing the player added is lost (the lead's decision, 2026-11-28).
- **The name** is a value as a whole: renamed on both differently, the copy saved last keeps its name and the merge records a conflict (`{"in": "playlists.name", "id": "list_…"}`). A playlist both copies made apart under one id (moved from the pieces on two devices, so its base has none) whose names differ only in letter case takes the name of the copy saved last, with no conflict.
- **The pieces** are a set: a piece added on either side comes in, one taken off on either side goes.
- **The order** is the copy saved last's, unless only the other copy reordered the pieces both still have since the base: then the other's. The pieces only the other copy added go at the end, in its order, as a piece added does. Both reordered differently: the copy saved last's order, and a conflict (`"in": "playlists.pieces"`).
- **Without a base** the merge is a union with no deletions (S4), the order the copy saved last's.
- **A field this build does not know** merges as a whole value (`"in"` its name at the top level, `playlists.` and its name in a playlist).
- **Two playlists that come to share a name** (made apart on two devices, or one renamed to another's name) are one after the merge, as on reading: the first keeps its id and name, the other's pieces join it at the end. Nothing is a conflict there, as nothing is lost.
- **What goes online:** the copy kept, whenever it is not the online copy (`upload`).
- **A later build's copy** is never merged nor sent (as a project's, the 1.6 plan's decision 14): the online copy is kept as it came, read-only when it is the later one, `merged` and `upload` false, and when this device's copy differs from the base (or from the online copy, without one), `{"in": "playlists", "id": null}` says its changes are not in the copy kept.

The merge keeps no conflict copy beside, as a project's does: a conflict loses only a name or an order that the copy saved last replaced.

## Online

The API keeps one playlists document per player (`GET`/`PUT /playlists`, [0014](architecture/adr/0014-hosted-scan-server.md) item 11 as amended in 1.7), beside their projects in their partition, on any plan: the file's bytes as sent, its ETag and when it was saved (`Last-Modified`). It checks only the envelope (`PlaylistsEnvelope`: `format`, whole `version` and `minReader` of 1 or more) and the size (1 MB), so it keeps a later version as it came. A save with `If-Match` replaces only the copy that still has that ETag; without it, it only creates the document; either answers 412 otherwise. `GET` with none kept answers 404. `DELETE /me` and the develop deployment's `POST /me/reset` erase it with the projects.

The iPad's sync pass (`Account/PlaylistsSync.swift`) syncs it after the pieces, by the rules a piece's copies follow (`project.sync` picks the step: upload, download, resolve, forget): it reads the library's file through `PlaylistsFileStore` (p-4's record implements it), the online copy with its ETag and time, and its own record beside the sync records (`sync-playlists.json`: the ETag last seen, the base, whether the online copy was seen gone). Changed on both, it calls `playlists.resolve` with the base, both copies and the pieces' `formerIds` (read then, after the pieces synced), keeps "file" here only while the file here is still the one it read (an edit during the pass is never written over), and sends it when "upload" says so, over the copy fetched (412: merged again next pass). A later build's copy online (the lead's decision, p-3 review 1) is never merged, taken here nor written over: the file here stays as the player left it and the pass says so (`CloudSync.Outcome.playlistsNewerOnline`) for the library's one line, as for a piece; one this build cannot read is left alone too. Where the app may not write, it only fetches.

## The facade

On piece 0 (contract 17, calls added; [facade-contract.md](facade-contract.md)). The file travels as its text in `"file"`, as a project file does; no `"file"` is no playlists yet. Each call but `playlists.resolve` answers `{"file": the file to keep, "readOnly", "playlists": [{"id", "name", "pieces"}]}`:

| Call | Request | Also answers |
| --- | --- | --- |
| `playlists` | `file`? | (the file by the rules, written as it came) |
| `playlists.create` | `file`?, `name`, `pieces`? | `id` (null when taken), `taken` (null, or the playlist with the name) |
| `playlists.rename` | `file`, `id`, `name` | `id`, `taken` |
| `playlists.delete` | `file`, `id` | |
| `playlists.add`, `playlists.remove` | `file`, `id`, `pieces` | |
| `playlists.move` | `file`, `id`, `pieces`, `before`? | |
| `playlists.set` | `file`, `id`, `pieces` | |
| `playlists.forget` | `file`, `pieces` | |
| `playlists.rekey` | `file`, `pieces`: [{`id`, `formerIds`}] | |
| `playlists.migrate` | `file`?, `pieces`: [{`id`, `playlists`}] in the library's order | |
| `playlists.resolve` | `here`, `savedHere`, `online`, `savedOnline` (ISO 8601), `base`?, `pieces`?: [{`id`, `formerIds`}] | only `file`, `upload`, `merged`, `readOnly`, `conflicts` [{`in`, `id`}] |

A playlist `id` names that is not there answers `notFound`; an empty name, a move before a piece not staying, a damaged file or a time that is not ISO 8601 `badRequest`; an edit of a later build's file `readOnly`.

## Golden files

`tests/backend/Unit/MotiffLab.MusicCore.Tests/Golden/v1-worked.playlists.json` is what today's writer makes of three playlists (two with pieces, one empty; `PlaylistsFileTests`), `v2-future.playlists.json` the same with version 2 and unknown fields at the top and in a playlist, read read-only and written back whole.
