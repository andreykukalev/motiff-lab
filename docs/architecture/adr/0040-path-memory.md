# 0040 · The path memory: the doors passed at each place, kept in the project file (version 22)

Status: proposed (version 1.16, lane `path`, item 4 of the 1.16 plan), 2026-12-08. Andrei's go of 2026-12-08 01:03 UTC on
the 1.16 plan («1.16 давай»); the plan's lead decision 1 sets where the memory lives and how it merges. Amended
2026-12-08 (version 1.18, lane `self`, issue #977): the door «Сам» and project file version 23 (section 10).

## Context

Version 1.15 gave each selection a path of doors («Послушать», «Как сыграть», «Понять», «Своё», «Дальше»;
`Workspace/DoorPath.swift`), forgotten when the selection changes or the piece closes. A player who comes back to a piece
starts the path again and does not see where they worked. The 1.16 plan asks the piece to remember it, on every device
the player uses, without ever judging how well the player did.

## Decision

1. **In the project file, not on the device** (lead decision 1). The path is the player's work on the piece, as
   bookmarks are: it goes online with the project and is not lost on a second iPad. Project file version 22 adds
   `workspace.path`; `minReader` stays 18, so builds 1.6 to 1.15 open a file of 22 read-only and keep `path` as an
   unknown field of the workspace, written back as it came (checked with 1.15's music-core, `Golden/README.md`).
2. **A place is a span** of the working notes, of whatever length the player selected; the same span is the same place,
   one entry. `{"onset", "duration", "doors", "last", "at"}`: the doors passed there, each once, in the shelf's order
   (`listen`, `howToPlay`, `understand`, `own`, `next`), the one passed last and when (`Projects.PathMemory`,
   `PathPlace`). «Послушать» counts once the place sounded whole. Only that a door was passed is kept: no score,
   grade, count or percentage.
3. **Names are never kept.** music-core names a place by its role in the form each time it is shown (`FormPlaces`:
   «Середина раздела A», in a line «середина раздела A», short «середина A»), its bars small and after; the iPad never
   makes one up. The lead's decision of 2026-12-08: the shelf's door keeps the short place, «Продолжить · середина A»
   (the shelf has little room); its VoiceOver label says the full name, «Продолжить · середина раздела A» (music-core's
   `nameInLine`), and the library card's line keeps the full name too.
4. **At most 200 places** a piece; a step past that drops the place passed longest ago, never the one just worked.
   A merge does not apply the cap: two devices that each kept 200 different places merge to up to 400, until the next
   step kept trims them. Trimming in the merge would drop a place one copy passed since the base, and `MergeCheck` (the
   merged file holds every change of each copy, 0026 C5) would then fail and the merge not be sent.
5. **The work follows the notes.** When other Notes become the working ones, or a page is put into the notes, the places
   move with their bars as bookmarks do (`FollowedWork`), and tell nothing in the toast; two that land on one span
   are one.
6. **Two devices merge, never a conflict.** Place by place, by span, against the copy both last agreed on: a place
   changed on one side takes that side; changed on both, its doors are united and the later `at` says the last door;
   without a base, a union (`PathMemory.Merged`, in `ProjectMerge`; `MergeCheck` holds a place as kept when the place
   on its span has every door the copy passed and an `at` no earlier).
7. **Only the piece remembers.** A view open only to be shown (other Notes, a version, a draft's view) keeps no path:
   the facade refuses `path` and `path.step` there (`readOnly`), as for every call not flagged `Showing`. The guitar
   version and a key-moved view are views of the piece's own notes in its ticks: they read and keep the piece's places.
   A PDF without notes has no doors and no path.
8. **The facade** (contract 17, calls added): `path.step` {"span", "door", "now"} keeps a door passed (changes the
   project; saved by the existing `project.save`, no timer of its own); `path` {"language"} answers the places in time
   order with their doors, last, next door, bars and names, and `latest`, the place passed last.
9. **The iPad.** `DoorPath` stays the one owner of the path on screen: it starts from the place's remembered doors and
   keeps each door opened or heard whole through `path.step`. Quiet dots (`ink-3`) mark the phrase numbers where the
   player worked, never in concert mode; a dot means «вы здесь работали», never «выучено». With no selection the door
   «С фразы N» becomes «Продолжить · {place}», which selects the place passed last, its next door emphasised as advice:
   every door stays open. A lit door pressed again only closes its panel (E-doors-2) and keeps no step. The library's
   «Продолжить» card says «{place}: {what was done last}. Дальше — {next door}» («Середина раздела A: сделали своё.
   Дальше — следующие такты») in a line kept on the device when the piece closes, as 1.15's map line is
   (`PieceMemoLines`).
10. **Amendment (1.18): the door «Сам».** «Сам» (`tryFirst`) is the path's first door after «Послушать» (`listen`,
    `tryFirst`, `howToPlay`, `understand`, `own`, `next`). It is passed only once the player opened the notes the door
    closed (`ClosedNotes.open()`), never by pressing the door. Project file version 23 adds the value; `minReader` stays
    18: builds 1.6 to 1.17 open a file of 23 read-only and keep a place with `tryFirst` whole as unknown, written back
    as it came (checked with 1.17's music-core, `Golden/README.md`), so they never lose the door. The next door
    (`PathPlace.Next(tried)`, `path`'s `next`) skips «Сам» unless the player passed it at some place of the piece
    (`PathMemory.Tried`): the plan's default 2, «Сам» advised only on a piece where it was passed at least once. «Сам»
    passed at a place passes «Послушать» there for the next door (trying on one's own began by listening), so the next is
    «Как сыграть», as the shelf fills it and the «Продолжить» card says (the plan's item 7); `doors` keep what was passed.

## Alternatives

- **On the device only** (UserDefaults, as 1.15's map line): no format change, but lost on a second iPad and not part
  of the work that goes online. Rejected by lead decision 1.
- **A place by phrase id or bars**: a phrase boundary moved or another phrase level would lose or merge places the player
  chose; a span in ticks follows the notes by the rule the bookmarks already use.
- **Keeping the name**: a stale name after the form or the language changes; music-core names it each time instead.

## Consequences

A build before 1.16 cannot change a piece saved by 1.16 until it is updated (it opens read-only). A place with a door
a later build adds within version 23 (0026 S6) is kept whole as unknown and written back; the merge, as for drafts,
carries such a place of the copy that lost only through the copy kept beside: `MergeCheck` misses it, so the merge is not
sent (the lead's decision B of 1.6) and nothing is lost. Edge cases: `docs/ui-edge-cases.md`, E-path-1 to E-path-12 and E-self-*.

## Amended for version 2.0 (22 December 2026): no next door

Version 2.0 «Полка» advises no next step (brief 4.3.17, 7.1 rule 19), so what points 8 to 10 of the decision say of a next door (the answer's
next door, «Продолжить · {place}» with its advice, «Сам» advised only where it was passed) no longer holds: `PathPlace.Next`, `PathMemory.Tried` and the answer's
"next" and "tried" are gone (within facade contract 18). The memory itself stays as it is kept: the same places and the
same six doors in `workspace.path`, project file version unchanged, so a file of any build reads and merges as before.
Version 2.0 passes two doors, «listen» (the place's own notes heard whole) and «tryFirst» (the notes hidden and shown
after a try), and reads the memory for the trace of the musician's work (brief 4.3.16; canvas B-106), which says what
was done at a stretch and when last, never how often. The four doors only older builds passed stay in the format;
dropping them would change saved data, which is Andrei's to decide.
