# 0054 · The stack of pieces on all the musician's iPads

Status: accepted by Andrei, 2027-01-01 (his message of that day: the stack appears on all the musician's iPads, as the
playlists do; the earlier "one iPad only" is cancelled; actions are saved, not the stack as a whole). Extends
[0014](0014-hosted-scan-server.md) (what the API keeps).

## Context

The stack (behaviour of «Полка», part 11) lives in a hidden file of one iPad. It must be the same on every iPad signed in
with saving online on: the same pieces in the same order. Two iPads change it offline, and every change must count: put on
either it is on the stack, taken off it is off, for one piece the last action holds, the order is the one changed later,
and a piece is never lost. The view of an open piece, the open pieces and the steps of undo stay each iPad's own.

The playlists are merged three-way against the copy both iPads last agreed on ([playlists-file.md](../../playlists-file.md)).
That cannot answer "the last action holds": the base says what changed on each side, not when.

## Decision

### 1. The last action on each piece is what is kept

The stack online is one file a player, `motiff-lab-stack` ([stack-file.md](../../stack-file.md)): the pieces on the stack
with the time each was put, the pieces taken off with the time of that, when the order was last changed, and the playlist
the stack is with its time. An iPad keeps the same beside its stack. Put, taken off and moved are written down as they are
made; of several actions on one piece only the last can matter, so only it is kept, and no log grows.

### 2. One merge, in music-core, without a base

`stack.resolve` makes two such stacks one. Per piece the later action holds. The order is the later changed one's; the
pieces the other side put since stand at the end. No copy of the last agreed state is needed, merging twice changes
nothing, and a pass cut short is only repeated.

The first time an iPad meets the stack of an account there is nothing to compare by: the two are united as «Объединить»
does, the online one first, without repeats, without a question, and with no removals.

### 3. Times by the server's clock

iPads' clocks differ, so an action's time is the iPad's clock corrected by the difference last seen to the server's `Date`.
An action is always stamped later than every one the iPad has seen: what the musician did after seeing a change stands
over it, however wrong the clock. A time ahead of the server's now is brought back to now by the merge. Of two actions of
one moment the one that keeps the piece holds.

No id of the iPad is kept: the server takes one save at a time (`If-Match`), so what is online is always the one other side,
and who made an action decides nothing. This also leaves one thing less about the musician on the server.

### 4. The API keeps it as it keeps the playlists

`GET` and `PUT /stack`, on any plan: one document in the player's partition, checked by envelope and size, saved over the
copy last seen only, erased by `DELETE /me` and by the test reset. Both files go through one endpoint
(`LibraryFileEndpoints`) and one pair of methods of the store.

## Consequences

- What leaves the iPad for the Motiff Lab API grows by the ids of the stack's pieces, the times and a playlist's id: no
  title, no notes. Only signed in with saving online on. The privacy texts that list the playlists must name the stack.
- A piece known to one iPad only (no room online) is on the other's stack unseen and keeps its place.
- A piece that leaves one iPad's library is not an action on the stack: it stays on the other's.
- An older build neither reads nor sends the file; its stack stays on its iPad until it is updated, and is then united.
- The stack is never in a package for another musician.

## Alternatives

- **The whole stack, the last save wins**: loses the other iPad's changes; ruled out by Andrei.
- **Three-way merge, as the playlists**: cannot tell which of two actions on one piece was the last.
- **A full log of actions replayed in order**: the same result for more data, and it needs pruning that can lose an action.
- **Inside the playlists file**: older builds would keep the field, but they merge it as one value, so a stack would be lost.
