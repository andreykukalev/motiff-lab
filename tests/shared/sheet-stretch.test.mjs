// What of the piece the screen shows and where the notes go for a stretch to show (Scripts/score/sheet-stretch.ts): the frame of the
// piece's map and the sheet move together (kit rules, «Карта пьесы»; canvas NT-08).
import test from "node:test";
import assert from "node:assert/strict";
import { linesRead, stretchIn, topOf } from "../../src/shared/wwwroot/js/score/sheet-stretch.js";

// Three lines of a page with a title over them, 100 high and 40 apart; the second has twice the music.
const LINES = [
    { start: 0, end: 1000, top: 60, bottom: 160, from: 0 },
    { start: 1000, end: 3000, top: 200, bottom: 300, from: 200 },
    { start: 3000, end: 4000, top: 340, bottom: 440, from: 340 },
];

test("a view over the whole page shows all its music", () => {
    assert.deepEqual(stretchIn(LINES, 0, 900), { start: 0, end: 4000 });
    assert.deepEqual(stretchIn(LINES, -50, 900), { start: 0, end: 4000 });
});

test("a view's edges inside lines take their share of the music, the gap under a line being its own", () => {
    assert.deepEqual(stretchIn(LINES, 100, 270), { start: 500, end: 2000 });
    assert.deepEqual(stretchIn(LINES, 180, 340), { start: 900, end: 3000 });
});

test("the sheet goes where the stretch starts, and shows it from there", () => {
    for (const tick of [0, 250, 1000, 1700, 2999, 3500]) {
        const top = topOf(LINES, tick);
        assert.ok(Math.abs(stretchIn(LINES, top, top + 100).start - tick) < 1e-6, `${tick}`);
    }
    assert.equal(topOf(LINES, 0), 0, "with the title over the first line");
    assert.equal(topOf(LINES, 9999), 440, "past the end, the end");
});

test("the frame never stands still while the sheet moves", () => {
    let before = -1;
    for (let top = 0; top <= 430; top += 10) {
        const { start } = stretchIn(LINES, top, top + 200);
        assert.ok(start > before, `${top}`);
        before = start;
    }
});

test("the lines read are those with half their staves in view, or the nearest to it", () => {
    assert.deepEqual(linesRead(LINES, 0, 900), { start: 0, end: 4000 });
    assert.deepEqual(linesRead(LINES, 120, 330), { start: 1000, end: 3000 });
    assert.deepEqual(linesRead(LINES, 105, 400), { start: 0, end: 4000 });
    assert.deepEqual(linesRead(LINES, 210, 230), { start: 1000, end: 3000 }, "a narrow view inside one line");
});

test("no lines, nothing to show", () => {
    assert.equal(stretchIn([], 0, 100), null);
    assert.equal(topOf([], 0), null);
    assert.equal(linesRead([], 0, 100), null);
});
