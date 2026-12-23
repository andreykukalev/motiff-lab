// The sign of a place's labels of приёмы over the notes (kit «Полка», «Метки приёмов»; canvas T-01, T-02; brief
// 4.11.10): Scripts/score/label-signs.ts.
import assert from "node:assert/strict";
import { test } from "node:test";

import { placeLabel } from "../../src/shared/wwwroot/js/score/label-signs.js";

const sizes = { right: 12, above: 58, numberAbove: 50, number: 28, icon: 15, gap: 8, target: 44 };
/** The top of an icon's ink: it stands in the middle of the sign's height. */
const inkTop = (placed) => placed.top + (24 - sizes.icon) / 2;
// A place whose first bar is as long as its system.
const anchor = { x: 100, staffTop: 300, bar: 600, limit: 600, end: 612, ceiling: 0 };

test("a label's sign stands above the start of its place", () => {
    const placed = placeLabel(anchor, 120, 24, [], sizes);
    assert.equal(placed.left, 112);
    assert.equal(placed.top, 242);
});

test("its touch target is 44 high around the words and as wide as they are", () => {
    const { target } = placeLabel(anchor, 120, 24, [], sizes);
    assert.deepEqual(target, { left: 112, top: 232, right: 232, bottom: 276 });
});

test("a short sign still takes a touch target 44 wide", () => {
    const { target } = placeLabel(anchor, 20, 24, [], sizes);
    assert.equal(target.right - target.left, 44);
    assert.equal((target.left + target.right) / 2, 122);
});

test("a sign never lies on a phrase's number: it moves right past it", () => {
    const number = { left: 112, top: 250, right: 126, bottom: 278 };
    assert.equal(placeLabel(anchor, 120, 24, [number], sizes).left, 134);
});

test("a sign never lies on a printed mark nor on the sign before it", () => {
    const tempo = { left: 100, top: 240, right: 180, bottom: 262 };
    const other = { left: 190, top: 242, right: 260, bottom: 266 };
    assert.equal(placeLabel(anchor, 120, 24, [tempo, other], sizes).left, 268);
});

test("what is printed above or below the sign does not move it", () => {
    const high = { left: 100, top: 200, right: 300, bottom: 241 };
    const low = { left: 100, top: 267, right: 300, bottom: 290 };
    assert.equal(placeLabel(anchor, 120, 24, [high, low], sizes).left, 112);
});

test("with no room left in the place's first bar the sign stands a row higher, over what it would lie on", () => {
    const name = { left: 112, top: 250, right: 230, bottom: 278 };
    const placed = placeLabel({ ...anchor, bar: 200 }, 120, 24, [name], sizes);
    assert.deepEqual([placed.left, placed.top, placed.width], [112, 242 - 24, 120]);
    assert.deepEqual(placed.target, { left: 112, top: 242 - 44, right: 232, bottom: 242 }, "its target ends where the numbers' targets begin");
});

test("a title in the row above sends the sign over the title, and never off the page", () => {
    const wide = { left: 100, top: 222, right: 590, bottom: 270 };
    assert.equal(placeLabel({ ...anchor, bar: 200 }, 120, 24, [wide], sizes).top, 242 - 48);
    const low = { ...anchor, staffTop: 90, bar: 200 };
    const top = { left: 100, top: 10, right: 590, bottom: 60 };
    assert.ok(placeLabel(low, 120, 24, [top], sizes).top >= 0);
});

test("a sign whose words have no room is its icon alone, and never lies on a phrase's number or name", () => {
    const name = { left: 112, top: 250, right: 400, bottom: 278 };
    const above = (left) => ({ left, top: 0, right: 600, bottom: 236 });
    const bar = { ...anchor, bar: 200 };
    const icon = placeLabel(bar, 120, 24, [name, above(130)], sizes);
    assert.deepEqual([icon.left, icon.width], [112, 15], "the icon alone");
    assert.deepEqual([icon.top + (24 - 15) / 2, icon.top + (24 + 15) / 2], [235, 250], "right over the numbers and their touch targets");
    assert.ok(icon.target.top <= 235 && icon.target.bottom === 250, "the icon stands inside its own target");
    const none = placeLabel(bar, 120, 24, [name, above(100)], sizes);
    assert.deepEqual([none.left, inkTop(none), none.width], [408, 264 - 7.5, 15], "no clear room over the number: after its name, in its row");
    assert.deepEqual([none.target.bottom - none.target.top, none.target.right - none.target.left], [44, 44]);
    const second = placeLabel(bar, 120, 24, [name, above(100)], sizes, [none.target]);
    assert.ok(second.target.left >= none.target.right, "another label at the same start stands beside it");
});

test("no sign rises into the system above, whose notes are another place's: its icon stands after the phrase's name", () => {
    // Build 1.25's walk: phrase 4 of «К Элизе» in landscape, the whole page on the screen. Between the staves of the
    // system above there is room for the words, and they would seem to be that system's.
    const name = { left: 112, top: 250, right: 216, bottom: 278 };
    const close = { ...anchor, bar: 160, end: 400, ceiling: 243 };
    const placed = placeLabel(close, 120, 24, [name], sizes);
    assert.deepEqual([placed.left, inkTop(placed), placed.width], [224, 264 - 7.5, 15]);
    assert.equal(placed.target.right - placed.target.left, 44);
    const free = placeLabel({ ...close, bar: 600, limit: 600, ceiling: 242 }, 120, 24, [], sizes);
    assert.deepEqual([free.top, free.width], [242, 120], "the words stand in their own row where it is free");
});

test("between close systems an icon with no room for a whole target shares it with the numbers beside it", () => {
    const number = { left: 112, top: 250, right: 125, bottom: 278 };
    const next = { left: 162, top: 250, right: 175, bottom: 278 };
    const targets = [{ left: 97, top: 250, right: 141, bottom: 294 }, { left: 147, top: 250, right: 191, bottom: 294 }];
    const close = { ...anchor, bar: 150, end: 162, ceiling: 243 };
    const placed = placeLabel(close, 120, 24, [number, next], sizes, targets, [number, next]);
    assert.deepEqual([placed.left, placed.target.left, placed.target.right], [133, 133, 148], "its ink takes its tap, and the numbers keep theirs");
    const print = { left: 100, top: 255, right: 400, bottom: 290 };
    const over = placeLabel(close, 120, 24, [print, number, next], sizes, targets, [number, next]);
    assert.deepEqual([over.left, inkTop(over)], [129, 264 - 7.5], "over its own system's high notes, as a number, and never on a number");
});

test("words that would run past the system's end are cut there", () => {
    const placed = placeLabel({ ...anchor, x: 500, bar: 600 }, 120, 24, [], sizes);
    assert.deepEqual([placed.left, placed.width], [512, 88]);
});

test("a sign's touch target keeps off the target of a phrase's number: the sign moves right of it", () => {
    // The number's ink is under the sign's row, so only the targets meet.
    const number = { left: 100, top: 262, right: 144, bottom: 306 };
    const placed = placeLabel(anchor, 120, 24, [], sizes, [number]);
    assert.equal(placed.target.left, 144, "its target starts where the number's ends");
    assert.equal(placed.left, 144, "a sign wider than a target is its target's width");
    const narrow = placeLabel(anchor, 20, 24, [], sizes, [number]);
    assert.equal(narrow.target.left, 144);
    assert.equal(narrow.left, 144 + (44 - 20) / 2, "a narrow sign stands in its target's middle");
});

test("a sign keeps off the targets of the signs before it, and of what is printed after them", () => {
    const first = placeLabel(anchor, 60, 24, [], sizes).target;
    const tempo = { left: first.right + 4, top: 240, right: first.right + 40, bottom: 270 };
    const second = placeLabel(anchor, 60, 24, [tempo], sizes, [first]);
    assert.ok(second.target.left >= first.right, "off the first sign's target");
    assert.equal(second.left, tempo.right + 8, "and past the printed mark it would then lie on");
});

test("with no room for its target off the others a sign stands a row higher at its place", () => {
    const wide = { left: 90, top: 242, right: 590, bottom: 286 };
    const placed = placeLabel(anchor, 120, 24, [], sizes, [wide]);
    assert.deepEqual([placed.left, placed.top], [112, 218]);
    assert.equal(placed.target.bottom, wide.top);
});
