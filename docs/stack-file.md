# The stack file, version 1

**Status (2027-01-01):** music-core reads, writes and merges it (`MotiffLab.MusicCore.Projects.Stacks`, the facade's
`stack.resolve`) and the API keeps one a player and the iPad sends it. Decision record
[0054](architecture/adr/0054-stack-on-all-ipads.md).

The stack of pieces as it goes between the musician's iPads: the pieces, each with the musician's last action on it. It
holds no piece and no title, only project ids, and nothing of what an iPad shows (the piece open, zoom, steps of undo).

## The document

```jsonc
{
  "format": "motiff-lab-stack",
  "version": 1,
  "minReader": 1,                                    // the oldest version that may read the file
  "pieces": [ { "id": "p_…", "at": 1798884000000 } ],   // on the stack, in order; when each was put
  "removed": [ { "id": "p_…", "at": 1798884240000 } ],  // taken off and when, the latest first
  "arranged": 1798884180000,                         // when the order was last changed; 0: never
  "playlist": "list_…",                              // the playlist the stack was taken from or saved as, or null
  "linked": 1798884000000                            // when "playlist" last changed, to none too; 0: never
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

Whole milliseconds since 1970 (UTC), so a time is the same number in C# and Swift, by the server's clock: the iPad adds the difference between the last answer's `Date` and
its own clock. An action's time is the later of that and one millisecond after the latest time in the iPad's stack.

## The merge

`StackMerge.Resolve`, this iPad's stack against the copy online:

- **Re-keyed pieces first** (`formerIds`), in both.
- **Times ahead** of now by more than a minute, here, count as now: a wrong clock does not outdo every later action.
- **Each piece** by its later action; put and taken off in the same millisecond, it stays.
- **The order** is that of the side whose `arranged` is later, the online one's when neither is. The other side's pieces that
  are not there stand after them in their own order, and so does a piece the other side
  took off and put again after that `arranged`.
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

## On the iPad

`.Stack.json` beside the environment's project files holds the stack as before ("pieces" with their files, "playlist") and
"sharing" (`StackSharing`): the times, and what is known online (`StackOnline`: the account, whether the two have met, the last
action both hold, how far the server's clock is ahead). A change and its time are written at once. A file of an earlier build
has no "sharing": the stack meets the one online as the first time.

- **What is an action:** the musician's change only, found by comparing the stack before and after it (`LibraryStack.change`).
  What the library changes by itself is none.
- **A piece that is not on this iPad,** of a stack that has met the one online, keeps its place unseen: one never here, one
  deleted here, one whose file is gone. «Убрать все» and «Заменить стопку» leave it: the musician did not see it.
- **A sync of the stack** (`Account/StackSync`) reads the file online, merges, keeps the answer here only while the stack is
  still the one it read, then sends. Refused (412), it begins again, three times at most. The read never comes from the
  system's cache; its `Date`, of a 404 too, is the server's time, and without one nothing is merged or sent for the first
  time. Once sent, that the two have met is noted also when the stack changed here meanwhile. It runs at the end of every sync
  pass and two seconds after the musician's last change of the stack, while signed in with saving online on.
- **Gone online** (erased from another iPad), or another account's: the stack stays here and is sent once it changes here.
- **The open piece** and the steps of «Отменить» are not touched.

## The facade

`stack.resolve` on piece 0: {"here": the document's fields without the envelope, "online"?: the file's text, "known",
"now": the server's time, "pieces"?: [{"id", "formerIds"}]} answers {"stack": what to keep here, as "here", "file": what goes
online or null, "readOnly"}. A damaged file, or a request without "here", "known" or "now", answers `badRequest`.
