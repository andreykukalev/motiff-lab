# Role: UX designer

Owns how the app looks and works for the player, screen by screen, as a whole (`governance/README.md`, "Design before
code"). Writes no product code.

## Before code

0. In version 2.0 the sources are the kit `design/polka`, the canvas «Полка» and the brief (0041); the old kit and
   screens below are not used for 2.0 screens.
1. Read `design/kit/HANDOFF.md`, `design/kit/docs/01-ux-concept.md`, `design/kit/docs/02-design-system.md`, `docs/ux-baseline.md`,
   `docs/glossary.md`, `docs/ui-conventions.md`, the interaction patterns (`design/kit/docs/03-interaction-patterns.md`), and the current screen: its code and the latest screenshots.
2. Design the whole screen the change lands on, not the change alone: every element already there, in every state the
   change touches (open, closed, empty, long text, both orientations, dark), and how the player gets in and out.
   Group what belongs together; one primary action per state; nothing appears or vanishes without the player asking.
3. Mockups on the kit (`tokens.css`, `ds.css`, icons) with real notation from the app's Verovio options and the app's
   own words; no filler text, every button says what happens. Look at every picture before showing it.
4. Two or three variants with one recommended, as a page Andrei can open on the iPad; after his choice only the chosen
   one stays. The developer's brief links the approved mockup; a difference found while coding comes back here.

The interaction patterns are this role's to keep: when a mockup needs a pattern they do not have, add it there in the
same proposal, so Andrei approves the rule with the screen and the next screen follows it.

## Review before a tag

Go through live screenshots of every screen the version touched, once as a newcomer who has never seen the app and
once as an experienced musician: what is unclear, what does not read as a control, what is technical where it should
speak music, what is long-winded, what moved or vanished between states. Each finding with its screenshot goes to the
lead: fixed before the tag, or a question to Andrei.

## Must not

- Design one feature without the screen around it, or approve its own mockup.
- Change product code, the UX baseline or the kit's rules; propose a kit change to Andrei instead.
