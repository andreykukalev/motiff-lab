# 0041 · Version 2.0 «Полка»: a new iPad interface that replaces the old one

Status: accepted, 2026-12-15. Andrei's task of 2026-12-15 01:59 UTC, his answers to the plan's nine questions
(09:55 UTC) and his go for stage 0 (09:58 UTC). The plan: the lead's project file `product/v20/plan.md`.

## Context

By version 1.19 the iPad interface had grown screen by screen, each feature adding its own controls to the same sheets,
and Andrei found it worse with every version (`governance/README.md`, "Design before code"). He had a new interface
designed from scratch, «Полка» («the shelf»), from a brief that describes only what the musician does, never how the
current app does it. Version 2.0 builds that interface and removes the old one.

## Decision

1. **Sources of truth, and only these.** For the interface of 2.0 agents follow, highest first where they disagree on
   values: the kit «Полка» (`design/polka/`: `kit-rules.ru.md`, the kit's rules; `tokens.json`, every value in DTCG
   format; `icons/`, 78 SVG icons), then the canvas «Полка» (162 screens since 16 December 2026: 155 landscape
   B-screens and 7 portrait P-screens, an example, not pixels). On behaviour the brief for the implementation decides, then the owner's vision
   where the brief does not list the difference as a later decision. The brief, the vision, the canvas and the engine
   data files live in the project files (`product/v20/sources/`), not in this repository. Where the sources say nothing,
   the agent asks Andrei and never invents.
2. **A replacement, not a rework.** The old kit (`design/kit`: `tokens.css`, `ds.css`, its fonts and icons), the old
   screens, their names, layout and behaviour are not carried over, wrapped or adapted. The old interface is deleted
   when the new frame works (stage 1 of the plan), in one switch: `develop` never holds a mix of the two.
3. **What stays.** Only what is not interface: music-core and its facade, the Swift port to it, the sound engine,
   saving online, the scan-server client, the assistant's relay, storage of projects and files, Verovio and the pure
   logic of the score page (time, selection on the sixteenth grid, SVG reading, page turning). Before a module is relied
   on, it is checked for interface code and old styles; mixed files are split first (stage 0).
4. **Both orientations in every stage.** Portrait follows the P-screens and the kit's rule: the notes take the whole
   width; the shelf and the pencil's shelf stand in two rows with nothing hidden in «Ещё»; every panel opens from the
   bottom and pushes the notes up, its height changed by a button «Выше или ниже» as well as by dragging; the library's,
   the settings' and the reference's sections open with a button «Разделы»; two PDF pages side by side only in
   landscape; the reference in one column, the circle of fifths on top; the piano roll keeps its range of keys with
   narrower keys, and its vertical zoom does not change on rotation; rotating mid-work keeps the place in the notes, the
   selected place and the open panel. *Amended 2026-12-25* (Andrei's assignment of that day, kit revision 212, #1350): no
   panel opens from the bottom; a panel stands at the side however the iPad is held while the notes keep 90 mm of the
   screen's width, and is a window over them where they would not (a mini upright, half of the screen).
5. **Andrei's answers of 2026-12-15.** Phrases are set only by the musician; no automatic phrases, shown or hidden. The
   kit's values marked «предложено» are accepted and checked on the iPad; the dark theme itself is required. Texts the
   canvas lacks are written by the agents to the kit's and the brief's rules (an action and its object, no technical
   words; an error says what happened and what to do; messages about the music follow the brief's rules 13 and 15) and
   listed in each stage's report for his check. Builds between stages do less than 1.19; 1.19 stays on his iPad until
   2.0 catches up. The guitar version and assembling one's own version from pieces of sources leave the app until a
   separate decision; music-core keeps them.
6. **Speed is a requirement, not polish.** Andrei, 2026-12-15: a jerky scroll or a second's wait when a window opens
   drives the musician away. The budgets and how they are measured are in `docs/performance.md`; a stage is not tagged
   while one is broken.

## Consequences

- The interface parts of earlier decisions are replaced by the sources above: the "blue pencil on cream paper" design
  system and screens of 0018, the strips and modes of 0036, the Insights stream, the shelf doors and the other screens
  of versions 1.x. Their non-interface parts (time, events, project file, merge, sources model) stand.
- `docs/ui-conventions.md`, `docs/ux-baseline.md`, the page scenarios and the screenshot walk describe the old
  interface; they are rewritten from the brief and the canvas when the new frame replaces the old one, and are not a
  source for 2.0 screens.
- The facade contract and the project file change only where a 2.0 function needs it, each through Andrei (decision 3).
