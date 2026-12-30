// The marks at noteheads (Scripts/score/head-marks.ts; instruction of 29 Dec, part 8): the musician's own digits, a
// suggestion's and the notes' names stand over the middle of their noteheads, clear of the bar's staff, notes, stems and beams,
// over the upper staff and under the lower, the marks of the notes struck together stacked outward; and a touch beside a
// notehead means the nearest within reach.
// Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";
import { nearestHead, placeHeadMarks } from "../../src/shared/wwwroot/js/score/head-marks.js";

import { svg } from "./closed-page.mjs";
import { readPage } from "../../src/shared/wwwroot/js/score/page-reader.js";

/** A notehead 12 wide and 10 high with no stem, but for `stemEnd`. */
const head = (id, left, top, staff = 1, stemEnd = undefined) => ({ id, bar: 0, staff, left, top, right: left + 12, bottom: top + 10, cx: left + 6, stemEnd });
const bars = [{ staves: [{ n: 1, top: 100, bottom: 140 }, { n: 2, top: 200, bottom: 240 }] }];
const onsets = { a: 0, b: 0, c: 480, d: 0, e: 0 };
/** The marks placed with the kit's `help-clear`. */
const place = (marks, heads, staves = bars) => placeHeadMarks(marks, heads, staves, (id) => onsets[id], 3);
const own = (id, text) => ({ id, text, kind: "own" });
const suggested = (id, text) => ({ id, text, kind: "suggested" });

test("a digit stands over the middle of its notehead in the right hand and under it in the left, the musician's as the app's", () => {
    for (const digit of [own, suggested]) {
        const placed = place([digit("a", "1"), digit("d", "5")], [head("a", 50, 120), head("d", 50, 210, 2)]);
        assert.deepEqual(placed.map(({ x, y, at, row }) => ({ x, y, at, row })), [{ x: 56, y: 97, at: "above", row: 0 }, { x: 56, y: 243, at: "below", row: 0 }]);
    }
    assert.equal(place([own("a", "2")], [head("a", 50, 120)], [{ staves: [bars[0].staves[0]] }])[0].at, "above", "one staff alone has its digits over it");
});

test("the marks of a bar's staff are one line, 3 clear of its notes, stems and beams", () => {
    const heads = [head("a", 50, 120, 1, 85), head("c", 90, 110), head("d", 50, 210, 2, 262), head("e", 90, 230, 2)];
    const line = [["a", "above", 82], ["c", "above", 82], ["d", "below", 265], ["e", "below", 265]];
    for (const kind of ["own", "suggested", "name"]) {
        assert.deepEqual(place(heads.map(({ id }) => ({ id, text: "1", kind })), heads).map((mark) => [mark.id, mark.at, mark.y]), line, kind);
    }
});

test("the digits of the notes struck together are one column in the order of the notes, whoever's they are, a name beyond them", () => {
    const heads = [head("a", 50, 130), head("b", 50, 110), head("c", 90, 110)];
    const over = place([{ id: "b", text: "C5", kind: "name" }, own("b", "5"), suggested("a", "1"), suggested("c", "3")], heads);
    assert.deepEqual(over.map((mark) => [mark.text, mark.row, mark.x]), [["1", 0, 56], ["5", 1, 56], ["C5", 2, 56], ["3", 0, 96]], "over the staff the top note's digit is the highest");
    const under = place([own("e", "5"), suggested("d", "1")], [head("d", 50, 210, 2), head("e", 50, 230, 2)]);
    assert.deepEqual(under.map((mark) => [mark.text, mark.row]), [["1", 0], ["5", 1]], "under it the bottom note's is the lowest");
});

test("a second's digits stand in one column, over the note nearest them", () => {
    const placed = place([own("a", "1"), own("b", "2")], [head("a", 50, 130), head("b", 62, 120)]);
    assert.deepEqual(placed.map((mark) => mark.x), [56, 56]);
});

test("a mark whose note is not engraved now is left out, and no marks read no notes", () => {
    assert.deepEqual(place([own("zz", "1")], [head("a", 50, 120)]), []);
    assert.deepEqual(place([], [head("a", 50, 120)]), []);
});

test("the page read gives each note its stem's end", () => {
    const notes = new Map(readPage(svg, 1).notes.map((note) => [note.id, note]));
    assert.ok(notes.get("a1").stemEnd > notes.get("a1").bottom, "a stem down ends under its head");
    assert.ok(notes.get("b1").stemEnd < notes.get("b1").top, "a stem up ends over it");
    assert.equal(notes.get("a6").stemEnd, notes.get("a7").stemEnd, "a chord's notes share its stem");
    assert.equal(notes.get("a6-2").stemEnd, undefined, "a whole note has none");
});

test("a touch means the notehead it lies on, else the nearest whose middle is within reach", () => {
    const heads = [head("a", 50, 120), head("b", 80, 120)];
    assert.equal(nearestHead(52, 121, heads, 22), "a");
    assert.equal(nearestHead(72, 125, heads, 22), "b", "between two: the nearer middle");
    assert.equal(nearestHead(56, 105, heads, 22), "a", "20 px above its middle");
    assert.equal(nearestHead(56, 80, heads, 22), null, "45 px away is the music's");
    assert.equal(nearestHead(56, 125, [], 22), null);
});
