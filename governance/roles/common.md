# Rules for every agent

Read `governance/README.md` (the process) first, then this file, then your role's file and `CLAUDE.md`.

## Working

- Do the work yourself. Start another agent only for a role in `governance/README.md`, "Agents and models", team mode
  or an `Explore` survey (below); never a thread or sub-agent for a routine step.
- Act; do not ask Andrei to confirm intermediate steps. Ask only about the six decisions in `governance/README.md`, or
  when a request can be read in ways that lead to different products. Every question names the task in a few words,
  links the exact place, restates the question with your recommendation and says how to answer.
- Decisions you take yourself go to the decision log (`/mnt/project-files/product/decisions.md`), one line: date, what,
  why, how to undo.
- Claims about the product cite a record (decision, idea, Andrei's message); claims about the code are checked in the
  code, never taken from memory or chat.
- Only Andrei's subscription pays for models: no API keys, no purchased tokens.
- GitHub and the repository's documents are in English; the chat with Andrei is in Russian, in plain words.

## Documents

- One living document per topic, named clearly by that topic; change it in place (same file, same artifact link),
  never a parallel copy.
- Each document opens with a status line: current, or replaced by <link>; the update date; what it replaces. Follow a
  replaced document to its successor. If two documents conflict, the latest update date wins.
- Changing a decision updates, in the same turn, its source document, the decision log and project memory.
- A research report is a proposal; once built, its rules live in `docs/` and the report is marked "history, current:
  docs/…".
- Once per version the lead checks the current documents against the decision log and marks contradictions.
- The large registers (`docs/ux-baseline.md`, `docs/ui-edge-cases.md`, `/mnt/project-files/product/decisions.md`) are
  searched by id, area or date, never read whole.
- Working files that are no source of truth (drafts, mockups, screenshots, histories, discussion notes) go to
  `/mnt/project-files/scratch/<date>-<topic>/`, one folder per task, never elsewhere. It is a cache: never cited as
  current, may be cleared.

## Context and completeness

Understanding the code comes before saving tokens (Andrei, 2026-11-16): a missed dependency costs more than a long
context. The context is compacted automatically at about 400K tokens (the environment's
`CLAUDE_CODE_AUTO_COMPACT_WINDOW`, 500K, at 80 %). This holds for the developer, the lead and the architect; the pull
request reviewer reads the diff and the spec section it follows, not the whole task (`roles/pr-reviewer.md`, «Input»;
Andrei, 2026-11-26).

- Read the files you change whole, and every place that uses what they export: find the users by name across `src/`
  and `tests/` (`git grep -n -w <symbol> -- src tests`), including the score page's messages (`src/ipad/App/Web`,
  `src/shared/Scripts`) and the facade's request names, which are strings. Read the decision records and the design
  note the task follows before the code.
- Start `Explore` sub-agents for a survey that spans more than a few files: who calls what, which state is written
  where, which tests cover it. Give each a narrow question and the paths; it returns the map, not the file contents.
  Write what they found into the track note and the area's code map.
- Keep a track note (the path your brief names, else `/mnt/project-files/product/notes/<branch>.md`, under 4 KB):
  goal, decisions with reasons, root causes found, the files and dependencies that matter, done and next, open
  questions. Write it after you have studied the code, before any long step and before the pull request merges, so
  that a compaction loses nothing you need and the track's next agent can start from it. After a compaction read the
  note first, then read again what the next step touches.
- Print the tail of build, test and CI output first, and the whole of a failing test's output.
- A lead keeps the same kind of note in the version's state file.

## Platform focus

- The web app is archived (`docs/architecture/adr/0032-ipad-first-web-archived.md`): every track's area is iPad, core or the
  backend (API, scan server). There are no web tracks until Andrei reactivates the web.
- A track reads and changes `src/ipad/`, `src/backend/` and `src/shared/` (the modules, words, piano and example piece
  the iPad bundles; `docs/repository-structure.md`), with their tests in `tests/`. It does not read, change or test
  anything in `archive/` (the frozen web: pages, components, services, web-only scripts, Playwright suites), and
  neither the iPad nor `src/shared` imports archived code. Archived code never enters an agent's context: no Read,
  search, `cat` or `grep` there, no citing it as how something works, and no subagent sent to look at it. What the web
  did is in `docs/web-archive.md` and the tag `v0.6.5`. Search tools skip `archive/` (`.ignore`), and on a computer
  `.claude/hooks/archive-guard.mjs` asks before any use of it; only a task whose `allowed_paths` name `archive/`
  (reactivation, Andrei's decision) opens it.
- The one move into the archive Andrei decided (`docs/REFACTORING_AUDIT.md` section 6, decision 1; the v0.7 blueprint's
  decision 5): the W0.6 / A6 task may `git mv` the 16 web-only shared modules, the parts of the node tests that read
  them and the unused interface texts from `src/shared` and `tests/shared` into `archive/web`, reading nothing there
  and writing nothing else there, and updates `docs/web-archive.md`.
- A change to a live shared module that alters what the web would show is not ported: append one line to
  `/mnt/project-files/product/web-backlog.md`: what changed, the pull request, the shared code touched. It is the
  porting list for the web's reactivation.

## Code maps and tracks

- Each code area has a map, `docs/code-map/<area>.md` (ipad, core, score, roll; the archived web has
  `docs/web-archive.md` instead), under 6 KB: which files do what, the key functions, what depends on what (the module's
  callers and the modules it calls, the state it owns), the rules not to break. Read your area's map before the code. A pull request that
  adds, moves or splits structure updates the map in the same pull request; the first agent in an area with no map
  writes it from what it studied, in its first pull request (before its first change, so the map
  is the survey).
- A lead splits a version into tracks by code area, not by spec item: tracks whose files do not overlap run in
  parallel, items that touch the same files go one after another. Every part of a milestone gets a new agent, also
  within a track: it starts from its brief and the track note, not from the previous agent's grown context (Andrei,
  2026-12-22 and 23).

## Branches, commits and pull requests

- One change, one branch (`claude/*`), one pull request to `develop` (to `main` only for a release or a hotfix).
- Before every push of code: the checks that apply (`CLAUDE.md`, "Commands") and `node tools/quality/quality.mjs`.
  New code meets the thresholds; the quality checks block new violations. Never loosen
  `governance/quality/settings.json` or a tool's configuration to pass.
- Batch commits, push rarely: every push starts CI. No empty commits, no pushes only to restart CI.
- Commits keep the `Claude-Session` trailer. A pull request starts with the platform's attribution block, then the
  template, filled in a few lines: what changed, why, how it was checked, what is needed from Andrei (Andrei,
  2026-11-26). Details stay in the code, the commit messages and the version note.
- Small pull requests, merged as they are ready; `develop` is merged into a branch only for a conflict or a change the
  work needs (Andrei, 2026-12-23): what two parts do to each other shows in the run on the merged `develop`, which
  stops all merges while it is red (`roles/developer.md`, steps 1, 9 and 10).

## CI and heavy checks

- `build-test` runs on every pull request and stays quick (a few minutes): whitespace, build, unit, TypeScript, guard
  tests, code quality. Its work is three jobs side by side, `build`, `core` and `pages`; the check to wait for is
  `build-test`.
- A pull request that touches what the iPad app is built from (`src/ipad`, `tests/ipad`, `src/shared`, music-core,
  `tests/contracts`, `tests/pages`, `global.json`, `Directory.Build.props`) runs the Swift tests in the
  iPad simulator and compiles the walk of the screens (`tests/ipad/MotiffLabScreens`) on every push (the `iPad`
  workflow, about 3 minutes on Andrei's Mac); no label is needed. Eight slow test suites run there only when the
  change touches their area (`tools/ipad/slow-suites.mjs`), otherwise nightly. Its job `ipad-gate` reports on
  every pull request (passed when the iPad run was not needed) and is required on `develop` with `build-test`: a red or
  cancelled iPad run blocks the merge. After a merge that touches those inputs the same fast run tests the merged
  `develop`, several quick merges together; every test, the core's C check and the build for a real iPad run on
  every version tag (`v*`, with the asserting walk of the screens), by hand and nightly on `develop` when it changed, with
  the walk and the switch tests. A failing walk fails its run. For `src/ipad/App`, fix the expectations in
  `tests/ipad/MotiffLabTests` in the same commit.
- The heavy runs belong to the milestone's candidate, not to its pull requests (Andrei chose it on 2026-12-17 and 23; in
  14–17 December the agents' walks by hand took half of the Mac's time, and most of their red steps were the test's
  mechanics, not the app):
  - **The walk** (the asserting walk of the screens) runs nightly on `develop` and once on the candidate; nobody starts
    it for one pull request. The lead reads the nightly result every morning and sorts its red steps in one go: an app
    defect goes to the next pull request of the track that owns it, the test's mechanics to one fix of the walk that
    the next nightly run checks. A walk is started by hand only by the pull request that changes the walk's own
    helpers (`tests/ipad/MotiffLabScreens/Walk.swift`), once, and never again only to see a fixed step pass.
  - **The speed test** (`docs/performance.md`) runs only on the candidate, on Andrei's Mac, not with the walk of a pull
    request.
  - **The screenshots** (Screenshots: about an hour, the only Mac takes no other run meanwhile) run only when Andrei
    asks for them (`governance/README.md`, "Design before code"), no candidate or tag waits for them. A red step does
    not start them again: the pictures already taken are kept in the artifact and used.
  - A run is never repeated in the hope that a step passes; a step that fails by chance is a defect of the test and is
    fixed as one. The one repeat is a failed job on `develop`, once, to tell a chance failure from a broken merge
    (`roles/developer.md`, step 10).
- When Andrei's Mac is off, iPad runs wait for it in the queue, and so do the pull requests that need them: Andrei
  deletes the repository variable `IPAD_RUNNER` (Settings → Secrets and variables → Actions → Variables), cancels the
  waiting runs and starts them again (a re-run or a new push), and they run on GitHub's macOS (10–20 minutes);
  `infra/github/mac-runner.sh` sets the variable again. Agents tell the lead; they never change it.
- Andrei's Mac is the only machine for iPad runs, and there will be no other (Andrei, 2026-11-18). A longer queue
  makes nothing faster: every run that lands wakes an agent, which reads its whole context again, and every merge
  makes the waiting pull requests build again on the new `develop`. So a lead runs at most three tracks at once
  (Andrei, 2026-12-22); the Mac takes one run at a time. The Mac compiles before the reviewer reads (Andrei,
  2026-12-17; the cloud has no Xcode, and a review of Swift that does not compile is read twice): the developer pushes
  as soon as the local checks pass, the pull request's iPad run (about 5 minutes) shows what does not compile or
  fails, and the developer starts the reviewer on a green `build-test` and `ipad-gate`. Small follow-ups ride in the
  next real pull request, never one of their own.
- The browser tests belong to the archived web and run only by hand.

## Never

- Push to or merge into `main`; force push; delete branches other than your own merged one.
- Change GitHub settings (rulesets, Environments, secrets, variables) or anything in Azure; only Andrei runs
  `infra/azure/*.ps1` and `infra/github/*.ps1`.
- Merge a pull request that changes the agents' rules (decision 6) or the saved data format (decision 3).
- Use Andrei's computer, mail, calendar or drive unless he asks in this thread.
- Get around a guard that refused something: stop and say what was needed.
