# Motiff Lab

Musical exploration workspace: help musicians move from reproducing music to understanding, transforming and creating it. Specs: `docs/` (start with `docs/README.md`). Stage 1, notation-based motif exploration (`docs/01-mvp-stage-1.md`), is built, and stage 2 has begun with «Сначала сам» (1.18); the work now is version 2.0 «Полка» (below). The frame stays `docs/08-central-product-model.md`: the loaded piece is the context for a work session, the phrase is the unit of work.

**iPad first** (`docs/architecture/adr/0032-ipad-first-web-archived.md`): the iPad app is the only actively developed client. The web app is archived in `archive/web`: it gets no changes, features, fixes, ports or browser tests, and is not built or deployed. What moved to `src/shared` because the iPad bundles it, and how the web comes back: `docs/web-archive.md`. Where everything lives and where new code and tests go: `docs/repository-structure.md` (0033). Never read, search or cite `archive/`: archived code stays out of an agent's context (`governance/roles/common.md`, "Platform focus").

This file holds the rules of the product and its code. How the work is run (versions on `develop` and `main`, no experimental switches, the six things only Andrei decides, roles and models) is in `governance/README.md`: read it, `governance/roles/common.md` and your role's file before you start. `CLAUDE.md`, `governance/`, `.claude/`, `.github/`, `tests/backend/Acceptance/` and the UX baseline (`docs/ux-baseline.md`, `tests/ipad/Baseline/`, `tests/contracts/page-scenarios/`) are the agents' own rules: a pull request that changes them is merged by Andrei.

## Stack

Decision records: `docs/architecture/adr/`, listed with what each decides in `docs/README.md`.

- `src/backend/MotiffLab.MusicCore`: C# music-core: shared event model, parsing, analysis, variation operations. Pure and deterministic; no UI, I/O or browser dependencies. Tests: `tests/backend/Unit/MotiffLab.MusicCore.Tests`.
- `src/backend/MotiffLab.Api`: ASP.NET Core API saving a signed-in player's projects in Cosmos DB (0014); tests in `tests/backend/Integration/MotiffLab.Api.Tests`. Deployed by the `API` workflow, not CI.
- `src/shared`: what the iPad bundles from the former web project: the TypeScript modules `Scripts/score`, `roll`, `selection`, `layout`, `storage`, `playback` (compiled to `wwwroot/js/`, not committed, by `dotnet build src/shared`), `wwwroot/i18n`, `wwwroot/audio/piano`, `wwwroot/lib/verovio`, `Playback/FurElise.musicxml`; `tests/shared` node tests run on the compiled output.
- `src/backend/omr`: the scan server: homr (AGPL-3.0, unmodified) and Basic Pitch (Apache-2.0) behind a Python HTTP service, run by the player in Docker (0011) or hosted in Azure Container Apps (0014, `Scan server` workflow, not CI). Tests: `python -m pytest` there.
- `src/ipad`: native iPad app (0019, `src/ipad/README.md`): SwiftUI in `src/ipad/App` (XcodeGen, Mac); music-core as a NativeAOT framework with the facade's C functions in `src/ipad/Core` (in the solution, so CI compiles it); Verovio from source in `src/ipad/Verovio`; Swift tests in `tests/ipad`. Swift is built and tested by the `iPad` workflow, not CI.
- `design/polka`: the kit «Полка» of version 2.0 (0041): `kit-rules.ru.md`, `tokens.json` (DTCG), `icons/`, and `behavior.ru.md`, the interface behaviour moved out of the brief on 2026-12-22, part of the kit (where it and `kit-rules.ru.md` differ, the kit rules win). The old kit (`design/kit`, 0018) was deleted with the old interface at the 2.0 cutover.
- `archive/`: **archived**, not built, tested or deployed (0032, 0033): the Blazor WebAssembly PWA in `archive/web/src/MotiffLab.Web`, its Playwright specs and web-only node tests in `archive/web/tests`, its tools and its browser-tests workflow.

## Interface 2.0 «Полка»

The web Music Studio and the iPad Practice Studio are two workspaces of one product with no parity (`docs/architecture/adr/0025-two-studios.md`); while the web is archived (0032) only the iPad Practice Studio is built, and a function is not ported to or from the web. Weigh product decisions by 0025's six questions.

Version 2.0 replaces the iPad interface with «Полка» (`docs/architecture/adr/0041-polka-interface.md`; the plan in the project files, `product/v20/plan.md`).

- Sources of truth, and only these: the kit `design/polka` (rules, `tokens.json`, icons), the canvas «Полка» (155 landscape B-screens, 7 portrait P-screens), the brief for the implementation, the owner's vision and the engine data files (copies in the project files, `product/v20/sources/`). The kit beats the canvas on values; the brief decides behaviour. What the sources do not say, ask Andrei; never invent.
- Never the old kit (`design/kit`, deleted at the cutover), its tokens, colours, fonts, icons or components, nor the old screens' names, layout or behaviour, nor design decisions from past threads. Replace, never wrap or adapt; no compatibility with the old interface.
- Never hard-code a colour, size, radius, shadow, font or timing: use a `tokens.json` token by name. Port tokens, the kit's rules and icons, never the canvas HTML.
- Both orientations in every screen, by the P-screens and the kit's portrait rule; light and dark themes; Russian and English; VoiceOver and Dynamic Type; every gesture has a button; every touch target at least 44 pt.
- Speed is a requirement: the budgets in `docs/performance.md` (a tap answers within 100 ms, scrolling without hitches, a panel's content within 150 ms); the main thread only draws; marks over the notes never engrave them again.
- What stays from the product rules: nothing covers the notes; the score is the selection surface; phrases are set only by the musician; anything the app infers is marked as such; on the device = free, cloud or AI = Pro, except sync between the workspaces, free with a quota (0025).

## Writing code

Every agent that changes code follows these rules (Andrei, 2026-11-16); `docs/guidelines.md` names the official guides
behind them and the pull request reviewer (`governance/roles/pr-reviewer.md`) checks them.

1. **Read before writing.** Read the area's code map (`docs/code-map/`), then find how the code base already does this
   (search the names, helpers and similar features) and follow it. No new helper, utility, type or file when one that
   does the same exists: reuse or extend it. Read the files you change whole and every user of what they export, and
   start `Explore` sub-agents for a survey of callers, state and tests that spans more than a few files
   (`governance/roles/common.md`, "Context and completeness").
2. **The smallest diff.** Change the existing function rather than add a second one beside it; touch only what the task
   needs (a refactoring task aside). Extend or replace, never stack: replaced code is deleted in the same pull request,
   no new layer beside one that still runs.
3. **One model per concept, one owner per state.** Selection, time, structure and playback state each have one model; a
   piece of state is written in one place, the rest read it or get an event, no second copy kept in sync by hand.
4. **The right layer and module.** Analysis, notes and rules in music-core; the apps display and route input; shared score
   and roll behaviour once, in `Scripts/score` and `Scripts/roll`, and the selection's rules both use once, in
   `Scripts/selection`. Which module may use which: the `dependencies` check (`governance/quality/README.md`). One
   responsibility per type: rule 12.
5. **A duplicate** is the same logic in two places, copied or reworded: 10 or more copied lines (jscpd), a second
   implementation of an existing rule (a tick conversion, a hit test, a selection rule, a text format), a helper that
   does what another does. Call the existing one, or move it where both can.
6. **Style:** the official guides in `docs/guidelines.md`, `.editorconfig` and the linters; within a file, its naming and
   layout.
7. **No hidden side effects.** A function that changes shared state, starts a timer or posts an event says so in its
   name or signature; the pull request lists what else reads the state it touches.
8. **A rule has a test** that fails without the change; a test is never rewritten to match a regression.
9. **Delete what is unused** in the change's area: dead code, an experiment called «убрать», a switch with no owner.
10. **A cleanup pass before the push.** Once the change works, read the whole diff again as a reviewer would
    (`git diff origin/develop...`): duplicates, dead code, broken conventions, abstractions the task does not need,
    anything added that existing code already does. Simplify, then run the checks again.
11. **The checks are the limit.** Tests and the quality checks (size of functions, files and types, complexity,
    duplicates, suppressions, dependencies) block a merge; they are never loosened to pass.
12. **Small types with one responsibility (SOLID; Andrei, 2026-12-22: clean structured code, never layers piled onto a
    big class).** A type does one thing and its name says what. A change that brings a new responsibility (a piece of
    state with the code that writes it, a concern of a screen, a kind of request) creates a type that owns it, and the
    old type holds or calls it through a narrow interface; the code map names it. A big type is never grown by another
    Swift extension or C# partial part in a file of its own (those are for a protocol conformance, or to split what
    is already one responsibility), nor kept under a limit by squeezing lines.
    - Single responsibility: one reason to change per type. A composition root (the app, a screen's session) creates
      and wires its parts and holds no feature state of its own.
    - Open for extension: a new kind (a request, a panel, a mark) is a new type behind an existing protocol or table,
      not one more branch in a central `switch`.
    - Small interfaces: a protocol is named for what its user needs and holds only that; a view observes only the model
      it shows.
    - Dependencies point at contracts: a module reaches another (music-core, the score page, the player, storage)
      through a typed port, a protocol or a facade request with its contract, not through a big concrete type.
    - The limits (`governance/quality/README.md`): a type at most 400 code lines over all its files, a class at most 15
      stored properties, a file 400 lines, a function 80. A type already over them only shrinks: a change that must
      add to it first moves a responsibility out into a type of its own.

## Commands

```bash
dotnet build MotiffLab.slnx
dotnet test MotiffLab.slnx
node --test "tests/shared/*.test.mjs"  # after a build (src/shared compiled); Node 22+
node --test "governance/tests/*.test.mjs"  # the guards
node tools/quality/quality.mjs  # code quality against the ratchet baseline (governance/quality/README.md, blocking); before every push of code
src/ipad/build-version.sh v1.19  # on Andrei's Mac: build a version from its tag and install it on the iPad
dotnet format MotiffLab.slnx  # CI: dotnet format whitespace --folder --verify-no-changes
```

Archived with the web (0032, `docs/web-archive.md`), not part of the active workflow and not working until the web is reactivated: `dotnet run --project archive/web/src/MotiffLab.Web`, `dotnet publish archive/web/src/MotiffLab.Web -c Release -o publish` and the Playwright run in `archive/web/tests/e2e`.

Warnings are errors (`Directory.Build.props`). What CI `build-test` runs and when heavy tests may run: `governance/roles/common.md`.

## Conventions

- Musical time: absolute `Tick`s and `TickSpan`s at 480 per quarter (`MotiffLab.MusicCore.Time`). Importers convert source units via `MidiTimeBase` or `MusicXmlDivisions` to exact `QuarterFraction`s, accumulate exactly, round only via `CanonicalTime` (onset and end separately). MusicXML divisions are never MIDI PPQ; no floating point for timing.
- Every event carries provenance and confidence. Anything inferred (hands, alignment, keys, chords) is marked inferred, never shown as imported fact.
- Variation operations are pure: same events, context, parameters and seed give the same events and diff. Explanations state only facts in the diff.
- In Stage 1 nothing the player imports leaves the device, except: a PDF or photo picked for scanning (0011) and a recording's sound picked for transcription (0014) go only to the scan server address the player set, and the notes returned are marked detected, never imported; after sign-in with saving online on, project files and the library's playlists file go only to the Motiff Lab API (0014), and so does the stack of pieces (0054): the ids of its pieces in order, when each was put or taken off, when the order and its playlist changed and that playlist's id, no titles and no notes; when the musician asks the assistant (Pro), only what the consent they gave lists goes to the Motiff Lab API, which relays it to the model provider (0045): the piece's title and composer, the notes of the places the musician attached to the question and, only when they attached the whole piece, all its notes (in a draft, the place's base and variant, at most 32 bars), and of the places they name in the question (at most 32 bars together on top), the app's facts, the key, meter and tempo the musician named, the musician's work in words and signs with its names, bookmarks included, their own observations, the question and the conversation; never a file, sound, hand drawings, the notes of places neither attached nor named, or another piece; a message the musician sends from «Написать нам» goes to the Motiff Lab API, which passes it to the support mailbox and keeps nothing (0055): their words and, shown to them beside the text, the app's and iPadOS's versions, the iPad's model, the language and the screen, and only when they add them their address, the piece's title with the place, and a screenshot; never a file of notes, a recording or the account; a package (0051) goes only where the musician sends it through «Поделиться». Only a piece with notes has the assistant. New sending ships only together with a new consent version that names it; the consent names the company whose model answers before the release, and another company asks again. Analytics carry no note content: events are built only via `MotiffLab.MusicCore.Analytics.AnalyticsCatalogue` (counts, flags, fixed choices), are off until the player opts in, and the privacy notice lists them from the catalogue.
- The UI only displays music-core output, never changes analysis or variation code or its data shapes. The interface's rules are the kit «Полка» (`design/polka`, 0041); `docs/ui-conventions.md` only points there.
- AI never produces notes, timing, the app's analysis or Keep checks itself: it calls music-core tools from the assistant's tool registry, music-core produces the notes as a draft, and only the player accepts a draft. music-core has no AI or Azure dependency. The assistant answers at full strength (0045): the app's facts are cited by id and checked, its own reading of the notes and general knowledge are marked as such, never shown as the app's facts. By words it does only catalogue actions with in-range parameters: at once what leaves the notes as they are, a mark only at a place the musician named; it never sets phrases for them, deletes, sends out, buys or changes the consent. A stage that adds something the musician does or sees adds its part of the assistant's context and its actions. Every feature works with AI off.
