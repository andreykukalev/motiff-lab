# The labels' words file, version 1

**Status (2026-12-25, version 2.0, build 1.27, issue #1331):** music-core reads, writes and edits it (`MotiffLab.MusicCore.Projects`: `LabelWords`, `LabelWordsFile`; the facade's `library.labels.words`), and the library's catalogue counts it; the iPad keeps it. Decision record [0044](architecture/adr/0044-place-labels.md), sections 1 and 2; brief 4.11.10: «метка без мест остаётся, пока музыкант её не удалит».

The words of the musician's labels of приёмы, whether a place carries them or not. Where a label is stands only in the pieces' files (`workspace.labels`, [project-file.md](project-file.md)); this file says nothing of places, so the two cannot disagree. A word gets in only by the musician putting a label.

## The document

```jsonc
{
  "format": "motiff-lab-labels",
  "version": 1,
  "minReader": 1,                       // the oldest version that may read the file
  "labels": [
    {
      "name": "перелёт левой",          // as the musician wrote it first, cleaned; one word once, whatever its case, ё as е
      "at": "2026-12-14T09:00:00.0000000+00:00"   // when it was put on a place last
    }
  ]
}
```

The envelope and how a file is refused are the playlists file's ([playlists-file.md](playlists-file.md)), by one rule (`Projects/LibraryFile`): a file that is not one or is damaged is refused with what cannot be read; one whose `minReader` is above 1 is refused; one of a later `version` with `minReader` 1 is read, never changed; fields this build does not know, at the top or in a word, are kept through every edit and written back after the known ones.

## The rules

- **Kept:** after each change of the labels on the piece on the screen, the words of the labels it has now and had before: a new one at the end, a known one keeps its spelling and takes the later time. So a label put before this file was there is kept as soon as it is taken off.
- **Renamed and deleted** with the label itself, in every piece at once («Переименовать, удалить» of «Метки приёмов»), one step with one «Вернуть»; renamed onto another word, the two are one.
- **The catalogue** (`LabelCatalogue`): a label with places is spelled and counted by them; a word no place carries is a label with 0 places, after the others, and is offered, found and not created anew.
- **A file that cannot be read** stops no list and no label: the catalogue goes without the words. One that cannot be changed stops only the renaming or deleting of a label with no place, which is nothing but its word; one with places is still renamed or deleted on them, and its old word stays in the list with 0 places.

## Left open

- **On the musician's other iPads:** the file is not sent. The labels on places come with their pieces; a word with no place stays on the iPad where it was taken off.
- **A piece deleted with its labels:** the words of the labels put or taken off on this iPad since this file was there stay. A label put before it, or one that came with a synced or imported piece and was never changed here, goes with its last piece.

## On the iPad

`Labels.json` beside the environment's project files (Documents, Documents/Test), written only by `Platform/LabelWordsRecord` and only with music-core's answers, over the file it read and only while that is still the one there (`Platform/LibraryFile`). Clearing the Test library deletes Test's file with its project files.

## The facade

On piece 0 (contract 18, a call added; [facade-contract.md](facade-contract.md)). `library.labels.words` takes `"file"` (the text; left out while there is none) and one of `"used"` ([{name, at}]), `"rename"` {from, to} or `"delete"` (a name), and answers `{"file"}`: the file to keep, as it came (null for none) when nothing changes. A damaged file or a word that is none answers `badRequest`, a change of a later build's file `readOnly`. `library.labels` and the calls under it take the text as `"words"`.

## Golden files

`tests/backend/Unit/MotiffLab.MusicCore.Tests/Golden/v1-worked.labels.json` is what today's writer makes of two words (`LabelWordsTests`), `v2-future.labels.json` the same with version 2 and unknown fields.
