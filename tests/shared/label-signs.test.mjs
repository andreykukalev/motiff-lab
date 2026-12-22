// The sign of a place's labels of приёмы over the notes (kit «Полка», «Метки приёмов»; canvas T-01, T-02; brief
// 4.11.10): Scripts/score/label-signs.ts.
import assert from "node:assert/strict";
import { test } from "node:test";

import { placeLabel } from "../../src/shared/wwwroot/js/score/label-signs.js";

const sizes = { right: 12, above: 58, gap: 8, target: 44 };
const anchor = { x: 100, staffTop: 300, limit: 600 };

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

test("with no room left on its system the sign stays at the start of its place", () => {
    const wide = { left: 100, top: 240, right: 520, bottom: 262 };
    assert.equal(placeLabel(anchor, 120, 24, [wide], sizes).left, 112);
});
