#!/usr/bin/env node
// The parts of an iPad run (.github/workflows/ipad.yml, job `changes`): each is a job of its own on the one Mac, one after
// another, so a pull request that waits can go in between instead of behind a run of an hour or two. Measured 2026-12-23..24:
// a pull request's answer took 8 minutes at the median, and 31 when a run by hand held the Mac. The arguments name what
// the run does besides the tests (walk, pictures, speed), or `only=Class/test`, the pictures of one journey and nothing
// else; stdout is the matrix, as JSON.
import { readdirSync, readFileSync, realpathSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const SCREENS = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'tests', 'ipad', 'MotiffLabScreens');
/** Classes with a part or a step of their own, never journeys of the walk. */
const NOT_JOURNEYS = ['SpeedUITests', 'SwitchUITests'];
/** How many parts each kind is cut into, for about a quarter of an hour each: the pictures walk every appearance. */
const CUT = { walk: 6, pictures: 8 };

/** The walk's test classes and the number of journeys in each, read from their Swift files. */
export function journeys(folder = SCREENS) {
  return readdirSync(folder).filter((file) => file.endsWith('.swift')).flatMap((file) => {
    const swift = readFileSync(path.join(folder, file), 'utf8');
    const classes = [...swift.matchAll(/\bclass (\w+)\s*:\s*XCTestCase\b/g)];
    return classes.map(({ 1: name, index }, at) => ({
      name,
      tests: swift.slice(index, classes[at + 1]?.index).match(/^\s*(?:@\w+\s+)*func test\w*\(/gm)?.length ?? 0,
    }));
  }).filter(({ name }) => !NOT_JOURNEYS.includes(name));
}

/** The classes shared out over `count` parts, the largest first, each to the part with the fewest journeys so far. */
export function share(classes, count) {
  const parts = Array.from({ length: Math.min(count, classes.length) }, () => ({ tests: 0, names: [] }));
  for (const { name, tests } of [...classes].sort((a, b) => b.tests - a.tests || a.name.localeCompare(b.name))) {
    const least = parts.reduce((a, b) => (b.tests < a.tests ? b : a));
    least.tests += tests;
    least.names.push(name);
  }
  return parts.map((part) => part.names);
}

/** The matrix of a run that photographs one class, or one test of it, and runs nothing else. */
function one(journey, classes) {
  const [, name] = journey.match(/^(\w+)(?:\/test\w*)?$/) ?? [];
  if (!classes.some((known) => known.name === name)) throw new Error(`No such journey in tests/ipad/MotiffLabScreens: ${journey}`);
  return [{ kind: 'pictures', name: `ipad pictures of ${journey}`, suffix: '-pictures-one', only: `-only-testing:MotiffLabScreens/${journey}` }];
}

/** The matrix of a run: the tests, then every part of what was asked for. */
export function parts(asked, classes = journeys()) {
  const journey = asked.find((word) => word.startsWith('only='))?.slice('only='.length);
  if (journey) return one(journey, classes);
  const walked = ['walk', 'pictures'].filter((kind) => asked.includes(kind)).flatMap((kind) => share(classes, CUT[kind])
    .map((names, index, all) => ({
      kind,
      name: `ipad ${kind} ${index + 1} of ${all.length}`,
      suffix: `-${kind}-${index + 1}`,
      only: names.map((name) => `-only-testing:MotiffLabScreens/${name}`).join(' '),
    })));
  const speed = asked.includes('speed') ? [{ kind: 'speed', name: 'ipad speed', suffix: '-speed', only: '-only-testing:MotiffLabScreens/SpeedUITests' }] : [];
  return [{ kind: 'tests', name: 'ipad', suffix: '', only: '' }, ...speed, ...walked];
}

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  console.log(JSON.stringify(parts(process.argv.slice(2))));
}
