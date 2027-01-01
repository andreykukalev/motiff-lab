// The parts of an iPad run (parts.mjs): a fast run is the tests alone, and a walk cut into parts leaves no journey out.
import assert from 'node:assert/strict';
import { mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { journeys, parts, share } from './parts.mjs';

const only = (matrix) => matrix.flatMap((part) => part.only.split(' ').filter(Boolean)).map((flag) => flag.split('/')[1]);

test('a run with nothing asked for is the tests alone, under the name the checks know', () => {
  assert.deepEqual(parts([]), [{ kind: 'tests', name: 'ipad', suffix: '', only: '' }]);
});

test('every journey of the walk is in exactly one part, of the pictures too', () => {
  const classes = journeys().map(({ name }) => name).sort();
  assert.ok(classes.includes('ScreensUITests') && classes.length > 15, classes.join(' '));
  assert.ok(!classes.includes('SpeedUITests'));
  // Counted another way than journeys() reads them, so that a class written differently is not left out in silence.
  const folder = fileURLToPath(new URL('../../tests/ipad/MotiffLabScreens/', import.meta.url));
  const declared = readdirSync(folder).filter((file) => file.endsWith('.swift'))
    .flatMap((file) => readFileSync(path.join(folder, file), 'utf8').match(/^[^/\n]*\bclass\b.*\bXCTestCase\b/gm) ?? [])
    .filter((line) => !/\b(Speed|Switch)UITests\b/.test(line));
  assert.equal(classes.length, declared.length, declared.join('\n'));
  for (const kind of ['walk', 'pictures']) assert.deepEqual(only(parts([kind])).sort(), classes);
});

test('a second class in a file and one with an attribute before it are journeys too', (t) => {
  const folder = mkdtempSync(path.join(tmpdir(), 'parts-'));
  t.after(() => rmSync(folder, { recursive: true }));
  writeFileSync(path.join(folder, 'Two.swift'), `final class A: XCTestCase {
    func testOne() {}
    @MainActor func testTwo() {}
}
@MainActor final class B: XCTestCase {
    func testThree() {}
}
`);
  assert.deepEqual(journeys(folder), [{ name: 'A', tests: 2 }, { name: 'B', tests: 1 }]);
});

test('the speed test is a part of its own, and every part has a name and a log of its own', () => {
  const matrix = parts(['speed', 'pictures']);
  assert.deepEqual(only(matrix.filter(({ kind }) => kind === 'speed')), ['SpeedUITests']);
  for (const key of ['name', 'suffix']) assert.equal(new Set(matrix.map((part) => part[key])).size, matrix.length);
});

test('the pictures of one journey run alone, and an unknown or malformed one is refused', () => {
  const classes = [{ name: 'LibraryUITests', tests: 2 }];
  for (const journey of ['LibraryUITests', 'LibraryUITests/testShelf']) {
    assert.deepEqual(parts(['pictures', `only=${journey}`], classes).map(({ kind, only: flags }) => [kind, flags]),
      [['pictures', `-only-testing:MotiffLabScreens/${journey}`]]);
  }
  for (const wrong of ['ShelfUITests', 'LibraryUITests/testShelf -quiet', 'LibraryUITests/shelf']) {
    assert.throws(() => parts([`only=${wrong}`], classes), /No such journey/);
  }
});

test('the journeys are shared evenly, and fewer classes than parts leave no part empty', () => {
  const classes = [['A', 5], ['B', 4], ['C', 3], ['D', 2]].map(([name, tests]) => ({ name, tests }));
  assert.deepEqual(share(classes, 2), [['A', 'D'], ['B', 'C']]);
  assert.deepEqual(share(classes, 8).length, 4);
});
