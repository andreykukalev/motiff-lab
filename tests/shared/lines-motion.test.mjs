// Which pieces of the notes go where as they come on other lines (behavior.md, part 10, «Что куда движется»; the rule:
// src/shared/Scripts/score/lines-motion.ts). Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";
import { comesFrom, comesTo, onTheWay, reachOfLines, sameLines, slicesOf, standStill } from "../../src/shared/wwwroot/js/score/lines-motion.js";

const VIEW = { left: 0, top: 0, right: 800, bottom: 1000 };

/** A line of `bars` from `top`, 40 of signs and then each bar `wide`, its staves 60 high between 10 of room over and under them. */
function line(top, bars, wide, high = 60) {
    const ends = 40 + bars.length * wide;
    return {
        starts: bars[0], top, bottom: top + high + 20, staves: { top: top + 10, bottom: top + 10 + high },
        cells: [{ key: "signs", left: 0, right: 40 }, ...bars.map((key, at) => ({ key, left: 40 + at * wide, right: 40 + (at + 1) * wide })), { key: "end", left: ends, right: 800 }],
    };
}

const goes = (slices) => slices.map(({ keys, lines, kept }) => ({ keys, lines, kept }));

test("the bars that stay on the line worked on go, those of another line do not", () => {
    // Four bars to a line, then two; the cursor in bar 6.
    const was = [line(0, [1, 2, 3, 4], 180), line(200, [5, 6, 7, 8], 180)];
    const now = [line(0, [1, 2], 360), line(100, [3, 4], 360), line(200, [5, 6], 360), line(300, [7, 8], 360)];
    assert.deepEqual(goes(slicesOf(was, now, 6, VIEW)), [
        { keys: ["signs"], lines: { was: 0, now: 0 }, kept: false },
        { keys: [1, 2], lines: { was: 0, now: 0 }, kept: false },
        { keys: ["signs"], lines: { was: 1, now: 2 }, kept: true },
        { keys: [5, 6], lines: { was: 1, now: 2 }, kept: true },
    ], "3, 4, 7 and 8 changed their line: they fade and come; the line worked on is last, over all");
});

test("the cursor's bar goes though its line begins with another, and that line's signs stay behind", () => {
    const was = [line(0, [1, 2, 3], 240), line(200, [4, 5, 6], 240)];
    const now = [line(0, [1, 2], 360), line(100, [3, 4], 360), line(200, [5, 6], 360)];
    const [slice, ...more] = slicesOf(was, now, 4, VIEW).filter(({ kept }) => kept);
    assert.deepEqual([slice.keys, slice.lines, more], [[4], { was: 1, now: 1 }, []], "alone: 5 and 6 stand on the next line");
    assert.deepEqual(slice.was, { left: 40, right: 280, top: 200, bottom: 280 });
    assert.deepEqual(slice.now, { left: 400, right: 760, top: 100, bottom: 180 });
});

test("bars that change their width unlike each other go each by itself, side by side all the way", () => {
    const was = [line(0, [1, 2, 3], 100)];
    const now = [{ ...line(50, [1, 2, 3], 100), cells: [{ key: "signs", left: 0, right: 40 }, { key: 1, left: 40, right: 100 }, { key: 2, left: 100, right: 300 }, { key: 3, left: 300, right: 340 }, { key: "end", left: 340, right: 800 }] }];
    const slices = slicesOf(was, now, 2, VIEW);
    assert.deepEqual(slices.map(({ keys }) => keys), [["signs"], [1], [2], [3], ["end"]]);
    for (const share of [0, 0.3, 0.7, 1]) {
        const seen = slices.map((slice) => onTheWay(slice.now, slice, share));
        seen.slice(1).forEach((box, at) => assert.ok(Math.abs(box.left - seen[at].right) < 1e-9, `no gap at ${share}`));
    }
});

test("the old picture comes with its staves on the new staves, and the new one leaves from the old", () => {
    const [was, now] = [line(100, [1, 2], 200, 60), line(300, [1, 2], 300, 120)];
    const slice = slicesOf([was], [now], 1, VIEW).find(({ keys }) => keys.includes(1));
    // Twice as high: ten over the staves are twenty.
    assert.deepEqual(comesTo(slice), { left: 40, right: 640, top: 290, bottom: 450 });
    const whole = Object.fromEntries(Object.entries(comesFrom(slice)).map(([side, at]) => [side, Math.round(at * 1e6) / 1e6]));
    assert.deepEqual(whole, { left: 40, right: 440, top: 105, bottom: 175 });
    assert.deepEqual(onTheWay(slice.now, slice, 1), slice.now);
});

test("a line that would lie on another's notes on its way stays behind; the line worked on always goes", () => {
    const was = [line(0, [1, 2], 200), line(200, [3, 4], 200)];
    // Side by side now, the later line first on the screen.
    const now = [line(200, [1, 2], 200), line(0, [3, 4], 200)];
    const kept = (anchor) => [...new Set(slicesOf(was, now, anchor, VIEW).map(({ lines }) => lines.was))];
    assert.deepEqual(kept(1), [0]);
    assert.deepEqual(kept(3), [1]);
});

test("lines that move apart for labels go, though the labels reach over where the line before them was", () => {
    const [first, second] = [line(0, [1, 2], 200), line(90, [3, 4], 200)];
    const [stays, lower] = [first, { ...line(150, [3, 4], 200), top: 100 }];
    assert.deepEqual([...new Set(slicesOf([first, second], [stays, lower], 1, VIEW).map(({ lines }) => lines.was))].sort(), [0, 1]);
});

test("a line out of sight before and after does not go, one that comes into sight does", () => {
    const was = [line(0, [1], 200), line(1100, [2], 200), line(1300, [3], 200)];
    const now = [line(0, [1], 200), line(900, [2], 200), line(1200, [3], 200)];
    assert.deepEqual([...new Set(slicesOf(was, now, 1, VIEW).map(({ lines }) => lines.was))].sort(), [0, 1]);
});

test("with no bar worked on the lines that begin alike go", () => {
    assert.deepEqual(slicesOf([line(0, [1, 2], 200)], [line(0, [1], 400)], null, VIEW).map(({ keys }) => keys), [["signs"], [1]]);
    assert.deepEqual(slicesOf([line(0, [1, 2], 200)], [line(0, [2, 3], 200)], null, VIEW), []);
});

test("the lines are the same while each begins where it did; pieces that did not move stand still", () => {
    assert.equal(sameLines([0, 4, 8], [0, 4, 8]), true);
    assert.equal(sameLines([0, 4, 8], [0, 2, 8]), false);
    assert.equal(sameLines([0, 4, 8], [0, 4]), false);
    assert.equal(standStill(slicesOf([line(0, [1, 2], 200)], [line(0.2, [1, 2], 200)], 1, VIEW)), true);
    assert.equal(standStill(slicesOf([line(0, [1, 2], 200)], [line(12, [1, 2], 200)], 1, VIEW)), false);
});

test("a line reaches to its marks, and never over the middle of the gap to the next", () => {
    const box = (top, bottom, ink = { top, bottom }) => ({ top, bottom, ink });
    const boxes = [box(100, 200), box(300, 400)];
    assert.deepEqual(reachOfLines(boxes, [{ top: 260, bottom: 290 }, { top: 60, bottom: 80 }]), [{ top: 60, bottom: 200 }, { top: 260, bottom: 400 }]);
    assert.deepEqual(reachOfLines(boxes, [{ top: 230, bottom: 290 }]), [{ top: 100, bottom: 200 }, { top: 250, bottom: 400 }]);
    assert.deepEqual(reachOfLines([box(100, 220), box(200, 400)], []), [{ top: 100, bottom: 210 }, { top: 210, bottom: 400 }], "two that reach into each other part in the middle");
    assert.deepEqual(reachOfLines([box(100, 220), box(180, 400, { top: 240, bottom: 400 })], []), [{ top: 100, bottom: 220 }, { top: 220, bottom: 400 }], "the air over words cuts no note");
});
