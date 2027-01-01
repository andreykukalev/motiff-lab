# The stack file, version 1

**Status (2027-01-01):** music-core reads, writes and merges it (`MotiffLab.MusicCore.Projects.Stacks`, the facade's
`stack.resolve`) and the API keeps one a player; the iPad does not send it yet. Decision record
[0054](architecture/adr/0054-stack-on-all-ipads.md).

The stack of pieces as it goes between the musician's iPads: the pieces, each with the musician's last action on it. It
holds no piece and no title, only project ids, and nothing of what an iPad shows (the piece open, zoom, steps of undo).

## The document

```jsonc
{
  "format": "motiff-lab-stack",
  "version": 1,
  "minReader": 1,                                              // the oldest version that may read the file
  "pieces": [ { "id": "p_…", "at": "2027-01-02T10:00:00.000Z" } ],   // on the stack, in order; when each was put
  "removed": [ { "id": "p_…", "at": "2027-01-02T10:04:00.000Z" } ],  // taken off and when, the latest first
  "arranged": "2027-01-02T10:03:00.000Z",                      // when the order was last changed; absent: never
  "playlist": "list_…",                                        // the playlist the stack was taken from or saved as; absent: none
  "linked": "2027-01-02T10:00:00.000Z"                         // when "playlist" last changed, to none too; absent: never
}
```

The envelope, unknown fields (kept at the top and at a piece) and a later version (read-only, or refused by `minReader`) go
by the rules of every file of the library ([playlists-file.md](playlists-file.md), "Reading"). By the rules of the stack
(`SharedStack.Settled`): a piece is on one of the two lists, by its later action, and once; an empty stack has no playlist.
`removed` holds one entry a piece and is never cut: a removal forgotten would bring the piece back.

## Actions

- **Put:** the piece is in `pieces` with the time; no entry in `removed`.
- **Taken off** (by itself, «Очистить», or a stack replaced): in `removed` with the time.
- **Moved,** or put anywhere but at the end (a removal taken back): `arranged` is the time.
- **A playlist** taken, saved or left: `playlist` and `linked`.

## Times

ISO 8601, UTC, to the millisecond, by the server's clock: the iPad adds the difference between the last answer's `Date` and
its own clock. An action's time is the later of that and one millisecond after the latest time in the iPad's stack.

## The merge

`StackMerge.Resolve`, this iPad's stack against the copy online:

- **Re-keyed pieces first** (`formerIds`), in both.
- **Times ahead** of now by more than a minute, here, count as now: a wrong clock does not outdo every later action.
- **Each piece** by its later action; put and taken off in the same millisecond, it stays.
- **The order** is that of the side whose `arranged` is later, the online one's when neither is. The other side's pieces that
  are not there stand after them in their own order, and so does a piece the other side took off and put again since.
- **The playlist** is the one with the later `linked`.
- **The first time** (`known` false: this iPad has not synced its stack with this account): the online stack, then this
  iPad's pieces it does not hold, put now. Removals made here count for nothing, and a piece taken off online but still seen
  here comes back: a piece cannot be lost. The stack made of two is no playlist's; one that met an empty stack keeps its own.
- **A later build's copy online** is left alone: `readOnly`, the stack here stays, nothing is sent.
- **Sent** only when the online copy does not say the same. An empty stack is not sent where there is none.

## Online

`GET`/`PUT /stack`: one document a player beside the playlists, by the same rules ([playlists-file.md](playlists-file.md),
"Online"): the bytes as sent, its ETag, the envelope and 1 MB checked, `If-Match`, 412 on a stale copy, 404 with none,
erased by `DELETE /me` and the test reset.

## The facade

`stack.resolve` on piece 0: {"here": the document's fields without the envelope, "online"?: the file's text, "known",
"now": the server's time, "pieces"?: [{"id", "formerIds"}]} answers {"stack": what to keep here, as "here", "file": what goes
online or null, "readOnly"}. A damaged file, or a request without "here" or "now", answers `badRequest`.
