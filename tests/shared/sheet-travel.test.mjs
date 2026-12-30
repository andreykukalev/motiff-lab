// Which way the sheet goes to another place of the notes, how far, and which part of the screen it passes (Scripts/score/
// sheet-travel.ts; behavior.md, part 10, «Движение»). Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";
import { apart, bandOf, between, passes, sheetFor, stepOf } from "../../src/shared/wwwroot/js/score/sheet-travel.js";

const ROOM = { width: 800, height: 1000 };
const at = (view, top = 0, half = null) => ({ view, top, half });
const step = (was, now) => stepOf(was, now, ROOM);

test("a page goes the way one leafs, whatever its number, by the room's width", () => {
    assert.deepEqual(step(at(1), at(2)), { x: 800, y: 0 });
    assert.deepEqual(step(at(9), at(2)), { x: -800, y: 0 });
    assert.deepEqual(step(at(1, 700), at(2)), { x: 800, y: 0 }, "from the foot of one across the width too");
});

test("up to a screen away the sheet goes just so far; farther, one screen", () => {
    assert.deepEqual(step(at(0, 100), at(0, 700)), { x: 0, y: 600 });
    assert.deepEqual(step(at(0, 9000), at(0, 100)), { x: 0, y: -1000 });
    assert.equal(step(at(0, 100), at(0, 100.4)), null);
});

test("half a page ahead: the top half goes alone, then the rest under the seam, and back the top half", () => {
    const half = at(1, 0, 480);
    assert.deepEqual([step(at(1), half), bandOf(at(1), half, ROOM)], [{ x: 800, y: 0 }, { top: 0, bottom: 480 }]);
    assert.deepEqual([step(half, at(2)), bandOf(half, at(2), ROOM)], [{ x: 800, y: 0 }, { top: 480, bottom: 1000 }]);
    assert.deepEqual([step(half, at(1)), bandOf(half, at(1), ROOM)], [{ x: -800, y: 0 }, { top: 0, bottom: 480 }]);
    assert.deepEqual(bandOf(half, at(5), ROOM), { top: 0, bottom: 1000 }, "another page than the next: all of the screen");
    assert.equal(apart({ top: 0, bottom: 480 }, { top: 480, bottom: 1000 }), true);
    assert.equal(apart({ top: 0, bottom: 480 }, { top: 0, bottom: 1000 }), false);
});

const first = { key: "one", at: { x: 0, y: 0 }, run: 0 };
const on = (film, from, key, step) => sheetFor(film, from, key, step, ROOM);

test("turned on, the film goes on to a third picture; turned back, to the one it left", () => {
    const second = on([first], first, "two", { x: 800, y: 0 });
    assert.deepEqual(second.at, { x: 800, y: 0 });
    assert.deepEqual(on([first, second], second, "three", { x: 800, y: 0 }).at, { x: 1600, y: 0 });
    assert.equal(on([first, second], second, "one", { x: -800, y: 0 }), first);
});

test("a picture of another place is laid past those in its way, one near by lies as in the notes", () => {
    const far = on([first], first, "far", { x: 0, y: 1000 });
    assert.deepEqual(on([first, far], far, "elsewhere", { x: 0, y: -1000 }).at, { x: 0, y: -1000 }, "the first place is not covered");
    const near = on([first, far], far, "near", { x: 0, y: 300 });
    assert.deepEqual([near.at, near.run], [{ x: 0, y: 1300 }, far.run]);
    assert.deepEqual(on([first, far], far, "above", { x: 0, y: -300 }).at, { x: 0, y: -1000 });
});

test("a picture the film has passed is not needed, the ones it goes between are", () => {
    const needed = (x) => passes({ key: "", at: { x, y: 0 }, run: 0 }, { x: 900, y: 0 }, { x: 1600, y: 0 }, ROOM);
    assert.deepEqual([0, 800, 1600, 2400].map(needed), [false, true, true, false]);
});

test("on the way", () => {
    assert.deepEqual(between({ x: 0, y: 100 }, { x: 800, y: 0 }, 0.25), { x: 200, y: 75 });
});
