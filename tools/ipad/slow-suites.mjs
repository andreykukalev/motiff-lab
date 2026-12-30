#!/usr/bin/env node
// Which slow Swift suites a pull request (or a merge to develop) leaves to the nightly run and the version's candidate:
// .github/workflows/ipad.yml, job `changes`, passes the changed files on stdin and takes xcodebuild's -skip-testing flags
// from stdout. A suite runs at once when the change touches what it tests. Measured 2026-12-20..23: these eight of 187
// suites took 90 of the 150 seconds of tests and caught one of 37 red runs. A full run (a tag, nightly, by hand) skips none.
import { readFileSync, realpathSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const SOUND = /\/Playback\/|\/Reference\/|EngineKeeper|Recording|Sound|Takes|\/wwwroot\/audio\//;
const PAGES = /^src\/shared\/(?!wwwroot\/(i18n|audio)\/)|^src\/ipad\/App\/Web\/|ScorePage|RollPage|BundleSchemeHandler/;

/** The slow suites and the files whose change runs each of them. */
export const SLOW_SUITES = {
  InstrumentTests: SOUND,
  MusicCoreOrderTests: /\/Platform\/(MusicCore|PieceCore\w*|ProbeCounts)\.swift$|^src\/ipad\/Core\//,
  PageScenarioTests: new RegExp(`${PAGES.source}|^tests/(contracts/page-scenarios|pages)/`),
  PencilTests: new RegExp(`${PAGES.source}|/Ink/|/Marks/`),
  PlaybackBaselineTests: SOUND,
  PlayerInterruptionTests: SOUND,
  RecordingPlayerSegmentTests: SOUND,
  RecordingPlayerTests: SOUND,
  ScanTests: /Scan|Photo|\/Import\//,
  TranskunSourceTests: /\/RecordingNotes\/|\/Import\/Recording\.swift$|Instrument/,
};

/** What every suite is built or chosen by, and the helpers the slow ones share: a change here skips nothing. */
const EVERYTHING = [
  /^(global\.json|Directory\.Build\.props|\.github\/workflows\/ipad\.yml)$/,
  /^tools\/ipad\/|^src\/ipad\/Verovio\/|^src\/ipad\/App\/(project\.yml$|Config\/)/,
  /^tests\/ipad\/MotiffLabTests\/(IntakeTestSupport|KitPiece|Silence|Waiting)\.swift$|^tests\/contracts\/elise\.musicxml$/,
];

/** The slow suites that the changed files leave for later. */
export function skipped(files) {
  if (files.length === 0 || files.some((file) => EVERYTHING.some((area) => area.test(file)))) return [];
  return Object.entries(SLOW_SUITES)
    .filter(([suite, area]) => !files.some((file) => area.test(file) || file.endsWith(`/${suite}.swift`)))
    .map(([suite]) => suite);
}

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const files = readFileSync(0, 'utf8').split('\n').filter(Boolean);
  console.log(skipped(files).map((suite) => `-skip-testing:MotiffLabTests/${suite}`).join(' '));
}
