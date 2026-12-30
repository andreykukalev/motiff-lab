// The sign of a place's labels of приёмы over the notes (kit «Полка», «Метки приёмов»; canvas T-01, T-02; brief
// 4.11.10): Scripts/score/label-signs.ts.
import assert from "node:assert/strict";
import { test } from "node:test";

import { placeLabel } from "../../src/shared/wwwroot/js/score/label-signs.js";

const sizes = { right: 12, above: 58, icon: 15, gap: 8, target: 44 };
const place = (at, words, height, printed, measures, targets = []) => placeLabel(at, words, height, printed, targets, measures);
// A place whose first bar is as long as its system.
const anchor = { x: 100, staffTop: 300, bar: 600, limit: 600 };

test("a label's sign stands above the start of its place", () => {
    const placed = place(anchor, 120, 24, [], sizes);
    assert.equal(placed.left, 112);
    assert.equal(placed.top, 242);
});

test("its touch target is 44 high around the words and as wide as they are", () => {
    const { target } = place(anchor, 120, 24, [], sizes);
    assert.deepEqual(target, { left: 112, top: 232, right: 232, bottom: 276 });
});

test("a short sign still takes a touch target 44 wide", () => {
    const { target } = place(anchor, 20, 24, [], sizes);
    assert.equal(target.right - target.left, 44);
    assert.equal((target.left + target.right) / 2, 122);
});

test("a sign never lies on a printed mark nor on the sign before it", () => {
    const tempo = { left: 100, top: 240, right: 180, bottom: 262 };
    const other = { left: 190, top: 242, right: 260, bottom: 266 };
    assert.equal(place(anchor, 120, 24, [tempo, other], sizes).left, 268);
});

test("what is printed above or below the sign does not move it", () => {
    const high = { left: 100, top: 200, right: 300, bottom: 241 };
    const low = { left: 100, top: 267, right: 300, bottom: 290 };
    assert.equal(place(anchor, 120, 24, [high, low], sizes).left, 112);
});

test("with no room left in the place's first bar the sign stands over what it would lie on", () => {
    const slur = { left: 105, top: 250, right: 230, bottom: 278 };
    const placed = place({ ...anchor, bar: 200 }, 120, 24, [slur], sizes);
    assert.deepEqual([placed.left, placed.top, placed.width], [112, 250 - 8 - 24, 120]);
    const higher = { left: 200, top: 200, right: 240, bottom: 230 };
    assert.equal(place({ ...anchor, bar: 200 }, 120, 24, [slur, higher], sizes).top, 200 - 8 - 24, "and over what it would lie on there");
});

test("words that would run past the system's end are cut there", () => {
    const placed = place({ ...anchor, x: 500, bar: 600 }, 120, 24, [], sizes);
    assert.deepEqual([placed.left, placed.width], [512, 88]);
    const icon = place({ ...anchor, x: 520 }, 120, 24, [], sizes);
    assert.deepEqual([icon.left, icon.width], [532, 15], "the icon alone where not a word of them has room");
});

test("a sign keeps off the targets of the signs before it, and of what is printed after them", () => {
    const first = place(anchor, 60, 24, [], sizes).target;
    const tempo = { left: first.right + 4, top: 240, right: first.right + 40, bottom: 270 };
    const second = place(anchor, 60, 24, [tempo], sizes, [first]);
    assert.ok(second.target.left >= first.right, "off the first sign's target");
    assert.equal(second.left, tempo.right + 8, "and past the printed mark it would then lie on");
});

test("two labels of one start stand one over the other where the bar has no room beside the first", () => {
    const first = place({ ...anchor, bar: 200 }, 120, 24, [], sizes);
    const second = place({ ...anchor, bar: 200 }, 80, 24, [], sizes, [first.target]);
    assert.equal(second.left, 112);
    assert.equal(second.target.bottom, first.target.top, "each with a whole touch target");
});
