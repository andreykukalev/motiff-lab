# Repository structure

Status: current, 2026-11-16. Decision: [0033](architecture/adr/0033-repository-layout.md). One living document: update it in the
pull request that adds, moves or removes a top-level folder.

One source tree, one test tree, clear platform boundaries, and each platform's own conventions inside its folder.

```text
motiff-lab/
├── src/                          all active production code
│   ├── backend/
│   │   ├── MotiffLab.MusicCore/  C# music-core: event model, parsing, analysis, variations (pure, no I/O)
│   │   ├── MotiffLab.Api/        ASP.NET Core API (projects in Cosmos DB, the assistant relay, feedback letters)
│   │   └── omr/                  the scan server (Python: homr, Basic Pitch), with its pytest tests inside
│   ├── ipad/                     the native iPad app (SwiftUI, XcodeGen); src/ipad/README.md
│   │   ├── App/                  the app: project.yml, MotiffLab/ (feature folders, each with its Words/), Web/ (score page), Config/
│   │   ├── Core/                 music-core as a NativeAOT framework and the facade's C functions
│   │   ├── Verovio/              Verovio built from source
│   │   └── build-version.sh      builds a version from its tag and installs it on the iPad (Andrei's Mac)
│   └── shared/                   what the iPad bundles from the former web project; src/shared/README.md
│       ├── Scripts/              TypeScript: score, roll, selection, layout, storage, playback (compiled to wwwroot/js)
│       ├── wwwroot/              i18n (interface words), audio/piano and audio/guitar, lib/verovio
│       ├── Playback/             FurElise.musicxml, the example piece; Starter/, the other pieces the app carries (v1.17)
│       └── MotiffLab.Shared.csproj, tsconfig.json, package.json, eslint.config.mjs
├── tests/
│   ├── backend/
│   │   ├── Unit/                 MotiffLab.MusicCore.Tests
│   │   ├── Integration/          MotiffLab.Api.Tests
│   │   └── Acceptance/           MotiffLab.Acceptance.Tests (protected scenarios: Andrei merges)
│   ├── ipad/                     MotiffLabTests (unit) and MotiffLabScreens (UI), built by src/ipad/App/project.yml
│   ├── shared/                   node tests of src/shared (after dotnet build)
│   ├── pages/                    the page scenarios' replayer and their Chromium runner (Playwright), the fixtures' maker
│   └── contracts/                fixtures both sides of a contract read (the score page's, the facade's call names); page-scenarios/
├── archive/                      code that is kept but not built, tested or deployed
│   ├── Directory.Build.props     empty: stops the root MSBuild rules reaching archived projects
│   └── web/                      the archived web app (0032); docs/web-archive.md
│       ├── src/MotiffLab.Web/    the Blazor WebAssembly app, its web-only scripts, styles and hosting files
│       ├── tests/                e2e (Playwright) and web (node tests of web-only code)
│       ├── tools/                pdfjs, perf (web-only tools)
│       └── workflows/            browser-tests.yml (GitHub runs only .github/workflows)
├── design/polka/                 the kit «Полка» of version 2.0 (0041): rules, tokens.json, icons
├── docs/                         specifications; architecture/adr/ holds the decision records
├── governance/                   how the work is run (agents' rules: Andrei merges)
├── infra/                        Azure (Bicep, scripts)
├── tools/                        repository tools: quality, polka, piano, guitar, fur-elise, verovio, pencil-grain, transkun
├── MotiffLab.slnx                the .NET solution: backend, shared, iPad core and their tests
└── Directory.Build.props, global.json, .editorconfig, …
```

## Where things go

| Adding | Goes in |
| --- | --- |
| Analysis, notes, rules, a facade function | `src/backend/MotiffLab.MusicCore` (`docs/code-map/core.md`), its tests in `tests/backend/Unit` |
| An API endpoint | `src/backend/MotiffLab.Api`, its tests in `tests/backend/Integration` |
| The scan server's code | `src/backend/omr` (`docs/code-map/scan-server.md`), its tests in `src/backend/omr/tests` (Python's own layout, run with `python -m pytest` there) |
| An iPad screen or controller | its feature folder in `src/ipad/App/MotiffLab` (`docs/code-map/ipad.md`), its tests in `tests/ipad/MotiffLabTests` (UI walks in `tests/ipad/MotiffLabScreens`) |
| Score, roll, selection, layout, storage or playback behaviour the score page runs | `src/shared/Scripts`, its tests in `tests/shared` |
| What a player does on the score or roll page, pressed as on the iPad | A scenario in `tests/contracts/page-scenarios` (its README), replayed by `tests/pages` in Chromium and by `tests/ipad` in WebKit |
| A sentence of music-core | `src/backend/MotiffLab.MusicCore/Text/<area>.{en,ru}.json`, said by `Words.Say` (`docs/architecture/adr/0052-languages.md`) |
| An interface text | `src/ipad/App/MotiffLab/<Folder>/Words/<Folder>.{en,ru}.json` for what only that folder says (a screen of the workspace its own pair, `SCREENS` in `tests/shared/i18n.test.mjs`), else `src/shared/wwwroot/i18n/{en,ru}.json` (the pages and several folders) |
| A repository tool | `tools/` |
| Anything in `archive/` | Nothing: archived code is frozen. Bringing it back moves it out of `archive/` again |

Each platform keeps its native layout inside its folder: .NET projects one per folder with their `.csproj`, XcodeGen's
`project.yml` with relative paths in `src/ipad/App`, Python's `requirements*.txt` and `tests/` beside its code.

## Archive

`archive/` holds code that is kept for a possible return, not maintained: today the web app (0032). It is not built,
tested, linted or deployed, and agents do not read, search or change it, so it never enters their context
(`governance/roles/common.md`, "Platform focus"). Search tools skip it (`.ignore`: ripgrep, the agents' Grep, VS Code
search; `git grep` and `find` still see it), and `.claude/hooks/archive-guard.mjs` asks before a read, search or change
there, except in a task whose `allowed_paths` name `archive/`. Bringing a part back moves it out of `archive/`.

## How the builds find things

- `dotnet build MotiffLab.slnx` builds the backend, `src/shared` (its TypeScript to `src/shared/wwwroot/js`, not
  committed), `src/ipad/Core` and the backend tests. The solution does not list anything in `archive/`.
- `src/ipad/App/project.yml` reads `../../shared/…` (compiled scripts, words, piano, guitar, example piece),
  `../../../tests/ipad` and `../../../tests/contracts`; `src/ipad/Core` references `../../backend/MotiffLab.MusicCore`.
  The page scenarios' replay (`PageScenarioTests.swift`) reads its files from the repository beside it, not the bundle.
- CI runs the page scenarios after the build: `tests/pages/run.mjs` with `playwright-core` from `tests/pages/package.json`
  and the runner's Chrome; the same run makes the fixtures again (`tests/pages/fixture.mjs --check`) and fails on a stale
  one.
- CI (`ci.yml`) treats a change under `archive/` like documentation: no build, no tests. The quality check
  (`tools/quality`) and jscpd skip `archive/**`; `governance/risk-paths.yml` puts it at low risk.
- The `iPad` workflow runs `dotnet build src/shared` before XcodeGen; `src/ipad/build-version.sh` does the same, and for a
  tag made before this layout it uses the old paths (`ipad/`, `src/MotiffLab.Web`).

## iPad builds

- The `iPad` workflow starts on every pull request; its first job decides whether the pull request touches what the
  app is built from (`src/ipad`, `tests/ipad`, `src/shared`, music-core, `tests/contracts`, `tests/pages`,
  `global.json`, `Directory.Build.props`), and only then are the app built, the Swift tests run in the simulator and the
  walk's UI tests compiled (not run), on every push.
  Its job `ipad-gate` reports on every pull request and is a required check on `develop` (`infra/github/protect.ps1`).
  This is the fast run (Andrei, 2026-12-23): the core is built for the simulator alone, and eight slow test suites run
  only when the change touches their area (`tools/ipad/slow-suites.mjs`). On `develop` after a merge that touches those
  inputs the same fast run tests the merged code; merges that come while one runs are tested together in the next one.
  A full run (every version tag, by hand, nightly) has every test, the check of the core's C functions and the build
  for a real iPad. The walk of the screens' journeys (`tests/ipad/MotiffLabScreens`, asserting, one appearance, about
  an hour) runs on tags, nightly and with Walk ticked; the pictures for the mockups only with Screenshots ticked
  (every appearance, up to two hours), or of one journey alone, without the tests, with its name in Only
  (`ScreensUITests/testHalfPage`). Either fails its run when the walk fails. The walk, the pictures and the speed
  test are cut into parts of about a quarter of an hour (`tools/ipad/parts.mjs`), one job after another, so pull
  requests that wait for the Mac can go in between. A scheduled job starts the walk and the switch test on `develop` each
  night it changed; a schedule runs the default branch's copy of the workflow, so it works once the workflow is
  released to `main`.
- music-core's framework is cached by the hash of its sources, one cache for the fast run and one for the full run. The
  `iPad` run on `develop` after a change saves it, so pull requests to `develop` take it from the cache. The Swift
  packages (448 MB) are not downloaded on Andrei's Mac: a clean copy stays in the runner's own tools folder
  (`_work/_tool/motifflab-swift-packages`), one per version of the packages; deleting it only makes the next run fetch
  them again.
- It runs on GitHub's macOS, or on Andrei's Mac as a self-hosted runner when the repository variable `IPAD_RUNNER`
  names its label (`motiff-mac`). A pull request from a fork always runs on GitHub's machines; outside collaborators'
  runs need approval (Settings → Actions → General). Removing the variable moves the runs back to GitHub.
  `infra/github/mac-runner.sh` on the Mac sets all of this up, under a hidden account `runner` as a background daemon
  that keeps the Mac awake on the charger with the lid closed (`--remove` undoes it).

## The move of 2026-11-16 (0033)

| Before | After |
| --- | --- |
| `ipad/` | `src/ipad/` |
| `ipad/MotiffLabTests`, `ipad/MotiffLabScreens` | `tests/ipad/MotiffLabTests`, `tests/ipad/MotiffLabScreens` |
| `src/MotiffLab.MusicCore`, `src/MotiffLab.Api` | `src/backend/MotiffLab.MusicCore`, `src/backend/MotiffLab.Api` |
| `services/omr` | `src/backend/omr` |
| `tests/MotiffLab.MusicCore.Tests` | `tests/backend/Unit/MotiffLab.MusicCore.Tests` |
| `tests/MotiffLab.Api.Tests` | `tests/backend/Integration/MotiffLab.Api.Tests` |
| `tests/MotiffLab.Acceptance.Tests` | `tests/backend/Acceptance/MotiffLab.Acceptance.Tests` |
| `docs/decisions` | `docs/architecture/adr` |
| `src/MotiffLab.Web/Scripts/{score,roll,layout,storage,playback}` (what the iPad loads) | `src/shared/Scripts/…` |
| `src/MotiffLab.Web/wwwroot/{i18n,audio,lib/verovio}`, `Playback/FurElise.musicxml` | `src/shared/…` |
| `src/MotiffLab.Web/{package.json,package-lock.json,eslint.config.mjs}` | `src/shared/…` (`tsconfig.json` copied) |
| the rest of `src/MotiffLab.Web` | `archive/web/src/MotiffLab.Web` |
| `tests/e2e` | `archive/web/tests/e2e` |
| `tests/web` | `tests/shared`, except the tests of web-only code: `archive/web/tests/web` |
| `tools/pdfjs`, `tools/perf` | `archive/web/tools/` |
| `.github/workflows/browser-tests.yml` | `archive/web/workflows/browser-tests.yml` |

Files were moved, not rewritten, so git records them as renames and `git log --follow` shows their history. No code
changed except paths, and no test was removed: the node tests `design`, `i18n`, `stylesheets` and `pencil-marks` were
split, their web-only checks moved to `archive/web/tests/web`. The web's publish and deploy steps left `ci.yml`; they
are in `ci.yml` at commit 6088b98.
