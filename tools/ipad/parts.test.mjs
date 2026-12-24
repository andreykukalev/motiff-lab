// The parts of an iPad run (parts.mjs): a fast run is the tests alone, and a walk cut into parts leaves no journey out.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { journeys, parts, share } from './parts.mjs';

const only = (matrix) => matrix.flatMap((part) => part.only.split(' ').filter(Boolean)).map((flag) => flag.split('/')[1]);

test('a run with nothing asked for is the tests alone, under the name the checks know', () => {
  assert.deepEqual(parts([]), [{ kind: 'tests', name: 'ipad', suffix: '', only: '' }]);
});

test('every journey of the walk is in exactly one part, of the pictures too', () => {
  const classes = journeys().map(({ name }) => name).sort();
  assert.ok(classes.includes('ScreensUITests') && classes.length > 15, classes.join(' '));
  assert.ok(!classes.includes('SpeedUITests'));
  for (const kind of ['walk', 'pictures']) assert.deepEqual(only(parts([kind])).sort(), classes);
});

test('the speed test is a part of its own, and every part has a name and a log of its own', () => {
  const matrix = parts(['speed', 'pictures']);
  assert.deepEqual(only(matrix.filter(({ kind }) => kind === 'speed')), ['SpeedUITests']);
  for (const key of ['name', 'suffix']) assert.equal(new Set(matrix.map((part) => part[key])).size, matrix.length);
});

test('the journeys are shared evenly, and fewer classes than parts leave no part empty', () => {
  const classes = [['A', 5], ['B', 4], ['C', 3], ['D', 2]].map(([name, tests]) => ({ name, tests }));
  assert.deepEqual(share(classes, 2), [['A', 'D'], ['B', 'C']]);
  assert.deepEqual(share(classes, 8).length, 4);
});
