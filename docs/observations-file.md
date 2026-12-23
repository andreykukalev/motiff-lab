# The observations file, version 1

**Status (2026-12-23, version 2.0, assistant step A6):** music-core reads, writes and edits it (`MotiffLab.MusicCore.Assistant.Observations`, the facade's `observations.*` calls); the iPad's library keeps it and shows and edits it as «Мои наблюдения». Decision record [0045](architecture/adr/0045-assistant-full-strength.md), section 7; brief 4.14.9. The assistant is told them with every question and writes none itself: asked to remember something, it shows a card, and only the musician writes it.

The musician's own observations about music: their words, common to all pieces, kept without AI, sign-in or network. One is written only by the musician. The app proposes none, counts none and concludes nothing from them. An idea kept in a piece is another thing (`Projects.Observation`, in the project file).

## The document

```jsonc
{
  "format": "motiff-lab-observations",
  "version": 1,
  "minReader": 1,                       // the oldest version that may read the file
  "observations": [
    {
      "id": "obs_…",                    // "obs_" and 32 hex digits, random
      "text": "Если мелодия качается на полутон…",
      "createdAt": "2026-12-22T14:05:11.0000000+00:00",
      "updatedAt": "2026-12-22T14:05:11.0000000+00:00"
    }
  ]
}
```

The envelope and how a file is refused are the playlists file's ([playlists-file.md](playlists-file.md)), by one rule for both (`Projects/LibraryFile`): the same observations give the same bytes; a file that is not one or is damaged is refused with what cannot be read; one whose `minReader` is above 1 is refused; one of a later `version` with `minReader` 1 is shown, never changed; fields this build does not know, at the top or in an observation, are kept through every edit and written back after the known ones.

## The rules

- **The words** (`OwnObservations.Clean`): the ends trimmed, every line break one `\n`. No words are no observation: an edit to none is refused, and a file with an empty text is damaged.
- **Write:** a new random id at the end of the file, `createdAt` and `updatedAt` now.
- **Change:** the words and `updatedAt`; the same words change nothing.
- **Delete**, and **put back**: the answer to a deletion holds the observation whole, with what this build does not know of it, and `observations.restore` puts exactly that back.
- **The order shown:** the latest written first, by `createdAt`; an edit does not move one.

## Left open

Two things Andrei has not decided. Neither is built, and no screen says anything of them.

- **On the musician's other iPads.** Random ids and `updatedAt` are there from the first version, so the file could merge as the playlists do, three-way against the copy both devices last agreed on: a deletion needs no mark of its own.
- **The piece and place an observation came from.** An optional field of an entry later; a build that does not know it keeps it.

## On the iPad

`Observations.json` beside the environment's project files (Documents, Documents/Test), written only by `Platform/ObservationsRecord` and only with music-core's answers, over the file it read and only while that is still the one there (`Platform/LibraryFile`, which the playlists' record uses too). A file that cannot be read is never written over. Clearing the Test library deletes Test's file with its project files.

## The assistant

- **It reads them** as the musician's words (`Context/ObservationsPart`): the latest first, each with its day, at most 100 of them and 10 000 characters; what does not fit is left out whole and counted ("left"). They go only within a question, under the consent, which names them. A file that cannot be read goes as none and stops no question.
- **It never writes one.** «Запомни это» calls `observation.offer`, which is refused unless the musician asked for it in this question or the one before, and unless every word of the text is theirs (small tying words aside); a word left out, a «не» too, is for the musician to see on the card. The iPad shows the text on a card to correct (`AssistantObservationCards`); «Записать» adds it by `observations.add`, «Вернуть как было» takes it out again unless the musician has changed it since.

## The facade

On piece 0 (contract 18, calls added; [facade-contract.md](facade-contract.md)). The file travels as its text in `"file"`; no `"file"` is no observations yet. Each call answers `{"file": the file to keep, "readOnly", "observations": [{"id", "text", "createdAt", "updatedAt"}]}`, the latest written first:

| Call | Request | Also answers |
| --- | --- | --- |
| `observations` | `file`? | (written as it came) |
| `observations.add` | `file`?, `text`, `now`? | `id` |
| `observations.edit` | `file`, `id`, `text`, `now`? | |
| `observations.delete` | `file`, `id` | `removed`, the observation whole |
| `observations.restore` | `file`?, `observation` (a `removed`) | |

An `id` that is not there answers `notFound`; no words, a damaged file or an observation that cannot be read `badRequest`; an edit of a later build's file `readOnly`.

## Golden files

`tests/backend/Unit/MotiffLab.MusicCore.Tests/Golden/v1-worked.observations.json` is what today's writer makes of two observations (`ObservationsFileTests`), `v2-future.observations.json` the same with version 2 and unknown fields.
