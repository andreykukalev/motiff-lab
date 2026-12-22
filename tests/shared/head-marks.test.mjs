// The marks at noteheads (2.0 stage 3; Scripts/score/head-marks.ts): the musician's own fingers, a suggestion's digits
// and the reference notes' names stand clear of the bar's staff and notes, over the upper staff and under the lower, the
// marks of the notes struck together stacked outward; and a touch beside a notehead means the nearest within reach.
// Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";
import { nearestHead, placeHeadMarks } from "../../src/shared/wwwroot/js/score/head-marks.js";

/** A notehead 12 wide and 10 high. */
const head = (id, left, top, staff = 1, bar = 0) => ({ id, bar, staff, left, top, right: left + 12, bottom: top + 10, cx: left + 6 });
const bars = [{ staves: [{ n: 1, top: 100, bottom: 140, space: 10 }, { n: 2, top: 200, bottom: 240, space: 10 }] }];
const onsets = { a: 0, b: 0, c: 480, d: 0, e: 0 };
const onsetOf = (id) => onsets[id];

test("a mark stands over the upper staff and under the lower, a staff space clear of the staff and of the bar's notes", () => {
    const heads = [head("a", 50, 120), head("c", 90, 70), head("d", 50, 210, 2), head("e", 90, 260, 2)];
    const placed = placeHeadMarks([{ id: "a", text: "1", kind: "own" }, { id: "d", text: "5", kind: "suggested" }], heads, bars, onsetOf);
    assert.deepEqual(placed, [
        { id: "a", text: "1", kind: "own", x: 56, y: 60, below: false, row: 0 },
        { id: "d", text: "5", kind: "suggested", x: 56, y: 280, below: true, row: 0 },
    ], "the bar's highest note is above the staff, its lowest below: the marks clear them");
    const inStaff = placeHeadMarks([{ id: "a", text: "1", kind: "own" }], [head("a", 50, 120)], bars, onsetOf);
    assert.equal(inStaff[0].y, 90, "notes within the staff: a space above its top line");
});

test("one staff alone has its marks over it", () => {
    const one = [{ staves: [{ n: 1, top: 100, bottom: 140, space: 10 }] }];
    assert.equal(placeHeadMarks([{ id: "a", text: "2", kind: "own" }], [head("a", 50, 120)], one, onsetOf)[0].below, false);
});

test("the marks of the notes struck together stack outward in the order of the notes, a name beyond the digits", () => {
    const heads = [head("a", 50, 130), head("b", 50, 110), head("c", 90, 110)];
    const marks = [{ id: "b", text: "C5", kind: "anchor" }, { id: "b", text: "5", kind: "own" }, { id: "a", text: "1", kind: "own" }, { id: "c", text: "3", kind: "suggested" }];
    const rows = placeHeadMarks(marks, heads, bars, onsetOf).map((mark) => [mark.text, mark.row, mark.x]);
    assert.deepEqual(rows, [["1", 0, 56], ["5", 1, 56], ["C5", 2, 56], ["3", 0, 96]], "over the staff the bottom note's digit is nearest, the top note's above it");
    const under = [head("d", 50, 210, 2), head("e", 50, 230, 2)];
    const below = placeHeadMarks([{ id: "e", text: "5", kind: "own" }, { id: "d", text: "1", kind: "own" }], under, bars, onsetOf);
    assert.deepEqual(below.map((mark) => [mark.text, mark.row]), [["1", 0], ["5", 1]], "under the staff the top note's digit is nearest");
});

test("a mark whose note is not engraved now is left out, and no marks read no notes", () => {
    assert.deepEqual(placeHeadMarks([{ id: "zz", text: "1", kind: "own" }], [head("a", 50, 120)], bars, onsetOf), []);
    assert.deepEqual(placeHeadMarks([], [head("a", 50, 120)], bars, onsetOf), []);
});

test("a touch means the notehead it lies on, else the nearest whose middle is within reach", () => {
    const heads = [head("a", 50, 120), head("b", 80, 120)];
    assert.equal(nearestHead(52, 121, heads, 22), "a");
    assert.equal(nearestHead(72, 125, heads, 22), "b", "between two: the nearer middle");
    assert.equal(nearestHead(56, 105, heads, 22), "a", "20 px above its middle");
    assert.equal(nearestHead(56, 80, heads, 22), null, "45 px away is the music's");
    assert.equal(nearestHead(56, 125, [], 22), null);
});
