// Only whole systems at the foot of the notes while the panels are away (kit rules, «Только целые строки»; canvas BP-11;
// the rule: src/shared/Scripts/score/cut-line.ts). Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";
import { backTop, cutLine } from "../../src/shared/wwwroot/js/score/cut-line.js";

/** Five systems of 120 with 40 between them, from 60 down the page. */
const lines = [0, 1, 2, 3, 4].map((index) => ({ top: 60 + index * 160, bottom: 180 + index * 160 }));
const cut = (top, foot, slack = 8, of = lines) => cutLine(of, { top, foot }, slack);

test("the system the foot cuts gives way to paper from its top, and the next view starts at it", () => {
    assert.deepEqual(cut(0, 600), { from: 540, next: 492 }, "the fourth, 540 to 660; the third's ink ends at 492");
    assert.deepEqual(cut(200, 790), { from: 700, next: 652 }, "scrolled: the fifth, 700 to 820");
});

test("a system whole but for the room under its ink is not cut, nor is one that begins at the foot", () => {
    assert.equal(cut(0, 652), null, "its ink ends at 652");
    assert.notEqual(cut(0, 651), null);
    assert.equal(cut(0, 540), null, "the fourth begins there");
    assert.equal(cut(0, 520), null, "a gap between two");
});

test("the notes never give way to paper alone: a system taller than the view stays, though it is cut", () => {
    assert.equal(cut(0, 150), null);
    assert.equal(cut(100, 300), null, "the first cut at the top, the second at the foot");
});

test("where two systems reach into each other the paper leaves the whole one its ink", () => {
    const close = [{ top: 0, bottom: 210 }, { top: 190, bottom: 400 }];
    assert.deepEqual(cut(0, 300, 8, close), { from: 202, next: 190 });
});

test("a turn back stops where the system cut at the top stands whole at the foot", () => {
    const back = (top, foot, of = lines) => backTop(of, { top, foot }, 8);
    assert.equal(back(600, 1100), 152, "the fourth, 540 to 660, whole over a foot at 652");
    assert.equal(back(700, 1200), 200, "none is cut at the top: a whole view back");
    assert.equal(back(655, 1155), 155, "only the room under the fourth's ink is over the top: it was seen whole");
    assert.equal(back(1000, 1500, [{ top: 400, bottom: 1300 }]), 500, "taller than the view, and its top further than one");
    assert.equal(back(700, 1200, [{ top: 400, bottom: 1300 }]), 400, "taller than the view: from its own top");
});
