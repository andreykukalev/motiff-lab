// The choice of the slow Swift suites (slow-suites.mjs): what a change skips, and that every named suite exists.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { SLOW_SUITES, skipped } from './slow-suites.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const tests = path.join(here, '..', '..', 'tests', 'ipad');
const all = Object.keys(SLOW_SUITES);
const app = 'src/ipad/App/MotiffLab';

test('every slow suite is a test class of the Swift tests, so a renamed one is noticed', () => {
  const swift = ['MotiffLabTests', 'Baseline'].flatMap((folder) => readdirSync(path.join(tests, folder))
    .filter((file) => file.endsWith('.swift')).map((file) => readFileSync(path.join(tests, folder, file), 'utf8'))).join('\n');
  for (const suite of all) assert.match(swift, new RegExp(`class ${suite}: \\w*TestCase`), suite);
});

test('a change beside the slow suites\' areas leaves all of them for later', () => {
  assert.deepEqual(skipped([`${app}/Library/LibraryModel.swift`, 'tests/ipad/MotiffLabTests/TempoTests.swift']), all);
});

test('a change in a suite\'s area, or of the suite itself, runs it', () => {
  const runs = (file) => all.filter((suite) => !skipped([file]).includes(suite));
  const sound = ['InstrumentTests', 'PlaybackBaselineTests', 'PlayerInterruptionTests', 'RecordingPlayerSegmentTests', 'RecordingPlayerTests'];
  assert.deepEqual(runs(`${app}/Playback/Player.swift`), sound);
  assert.deepEqual(runs(`${app}/Platform/EngineKeeper.swift`), sound);
  assert.deepEqual(runs(`${app}/Reference/Reference.swift`), sound);
  assert.deepEqual(runs(`${app}/Ink/PenModel.swift`), ['PencilTests']);
  assert.deepEqual(runs(`${app}/Import/ScanJobs.swift`), ['ScanTests']);
  assert.deepEqual(runs(`${app}/Import/RecordingNotes/Transkun/TranskunPath.swift`), [...sound, 'ScanTests', 'TranskunSourceTests']);
  assert.deepEqual(runs(`${app}/Platform/MusicCore.swift`), ['MusicCoreOrderTests']);
  assert.deepEqual(runs('src/ipad/App/Web/score.js'), ['PageScenarioTests', 'PencilTests']);
  assert.deepEqual(runs('src/shared/Scripts/score/geometry.ts'), ['PageScenarioTests', 'PencilTests']);
  assert.deepEqual(runs('tests/contracts/page-scenarios/sel-grid.json'), ['PageScenarioTests']);
  assert.deepEqual(runs('tests/ipad/Baseline/PlaybackBaselineTests.swift'), ['PlaybackBaselineTests']);
});

test('what every suite is built from or shares, or no list of files at all, skips nothing', () => {
  for (const file of ['src/ipad/App/project.yml', '.github/workflows/ipad.yml', 'tools/ipad/slow-suites.mjs', 'global.json',
    'Directory.Build.props', 'src/ipad/Verovio/build.sh', 'src/ipad/Verovio/verovio-classic-locale.patch',
    'tests/ipad/MotiffLabTests/Waiting.swift', 'tests/ipad/MotiffLabTests/KitPiece.swift', 'tests/contracts/elise.musicxml']) {
    assert.deepEqual(skipped([`${app}/Library/LibraryModel.swift`, file]), [], file);
  }
  assert.deepEqual(skipped([]), []);
});

test('the command answers with xcodebuild\'s flags', () => {
  const run = (input) => spawnSync(process.execPath, [path.join(here, 'slow-suites.mjs')], { input, encoding: 'utf8' }).stdout.trim();
  assert.equal(run(`${app}/Playback/Player.swift\n${app}/Ink/PenModel.swift\nsrc/ipad/App/Web/score.js\n`),
    '-skip-testing:MotiffLabTests/MusicCoreOrderTests -skip-testing:MotiffLabTests/ScanTests -skip-testing:MotiffLabTests/TranskunSourceTests');
  assert.equal(run('src/ipad/App/project.yml\n'), '');
});
