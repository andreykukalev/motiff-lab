// The marks at noteheads (2.0 stage 3; Scripts/score/head-marks.ts): the musician's own digit stands beside its notehead,
// or over or under the note where the next note or sign is near, a chord's digits a column (kit rules, «Свои пальцы»);
// a suggestion's digits and the reference notes' names stand clear of the bar's staff and notes, over the upper staff and
// under the lower, the marks of the notes struck together stacked outward; and a touch beside a notehead means the
// nearest within reach.
// Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";
import { nearestHead, placeHeadMarks } from "../../src/shared/wwwroot/js/score/head-marks.js";

import { svg } from "./closed-page.mjs";
import { readPage } from "../../src/shared/wwwroot/js/score/page-reader.js";

/** A notehead 12 wide and 10 high with room to spare on its right and no stem, but for `more`. */
const head = (id, left, top, staff = 1, bar = 0, more = {}) => ({ id, bar, staff, left, top, right: left + 12, bottom: top + 10, cx: left + 6, room: 100, ...more });
const bars = [{ staves: [{ n: 1, top: 100, bottom: 140, space: 10 }, { n: 2, top: 200, bottom: 240, space: 10 }] }];
const onsets = { a: 0, b: 0, c: 480, d: 0, e: 0 };
const onsetOf = (id) => onsets[id];
/** The kit's measures for the musician's own digit (`hand-digit-beside`, `-room`, `-clear`). */
const rule = { beside: 14, room: 24, clear: 6, name: 3 };
const place = (marks, heads, staves = bars) => placeHeadMarks(marks, heads, staves, onsetOf, rule);
const own = (id, text) => ({ id, text, kind: "own" });

test("the musician's own digit stands 14 right of its notehead, level with it, in either hand", () => {
    const placed = place([own("a", "1"), own("d", "5")], [head("a", 50, 120), head("c", 90, 70), head("d", 50, 210, 2)]);
    assert.deepEqual(placed, [
        { id: "a", text: "1", kind: "own", x: 76, y: 125, at: "beside", row: 0 },
        { id: "d", text: "5", kind: "own", x: 76, y: 215, at: "beside", row: 0 },
    ], "from 14 right of the head's right edge, its middle at the head's middle");
    assert.equal(place([own("a", "1")], [head("a", 50, 120, 1, 0, { room: 24 })])[0].at, "beside", "24 to the next note or sign is room enough");
});

test("with less than 24 to the next note or sign it goes over the right hand's note and under the left hand's, in the head's middle", () => {
    const tight = { room: 23 };
    const placed = place([own("a", "2"), own("d", "4")], [head("a", 50, 120, 1, 0, tight), head("d", 50, 210, 2, 0, tight)]);
    assert.deepEqual(placed, [
        { id: "a", text: "2", kind: "own", x: 56, y: 114, at: "above", row: 0 },
        { id: "d", text: "4", kind: "own", x: 56, y: 226, at: "below", row: 0 },
    ], "6 clear of the notehead");
    const one = [{ staves: [bars[0].staves[0]] }];
    assert.equal(place([own("a", "2")], [head("a", 50, 120, 1, 0, tight)], one)[0].at, "above", "one staff alone: over the note");
});

test("over or under the note it stands 6 from the notehead or from the stem's end, whichever is farther from the staff", () => {
    const at = (staff, top, stemEnd) => place([own("a", "3")], [head("a", 50, top, staff, 0, { room: 0, stemEnd })])[0].y;
    assert.equal(at(1, 120, 85), 79, "the right hand's stem up: 6 over its end");
    assert.equal(at(1, 120, 160), 114, "its stem down: 6 over the notehead");
    assert.equal(at(2, 210, 255), 261, "the left hand's stem down: 6 under its end");
    assert.equal(at(2, 210, 175), 226, "its stem up: 6 under the notehead");
});

test("a chord's own digits are one column in the order of the notes, beside the chord or beyond it", () => {
    const chord = (more) => [head("a", 50, 130, 1, 0, more), head("b", 50, 110, 1, 0, more)];
    const digits = [own("a", "1"), own("b", "5")];
    assert.deepEqual(place(digits, chord({})).map((mark) => [mark.text, mark.at, mark.x, mark.y, mark.row]),
        [["5", "beside", 76, 125, -0.5], ["1", "beside", 76, 125, 0.5]], "beside: the top note's digit over the bottom note's, round the chord's middle");
    assert.deepEqual(place(digits, chord({ room: 10, stemEnd: 75 })).map((mark) => [mark.text, mark.at, mark.x, mark.y, mark.row]),
        [["1", "above", 56, 69, 0], ["5", "above", 56, 69, 1]], "over the stem's end: the top note's digit the highest");
    const left = [head("d", 50, 210, 2, 0, { room: 10 }), head("e", 50, 230, 2, 0, { room: 10 })];
    assert.deepEqual(place([own("e", "5"), own("d", "1")], left).map((mark) => [mark.text, mark.at, mark.y, mark.row]),
        [["1", "below", 246, 0], ["5", "below", 246, 1]], "under the left hand's chord: the bottom note's digit the lowest");
    const second = [head("a", 50, 130, 1, 0, { room: 100 }), head("b", 62, 120, 1, 0, { room: 2 })];
    assert.equal(place(digits, second)[0].at, "above", "one note of it with no room: the whole column goes");
});

test("what the app writes stands over the upper staff and under the lower, a staff space clear of the staff and of the bar's notes", () => {
    const heads = [head("a", 50, 120), head("c", 90, 70), head("d", 50, 210, 2), head("e", 90, 260, 2)];
    const placed = place([{ id: "a", text: "1", kind: "suggested" }, { id: "d", text: "5", kind: "suggested" }], heads);
    assert.deepEqual(placed, [
        { id: "a", text: "1", kind: "suggested", x: 56, y: 60, at: "above", row: 0 },
        { id: "d", text: "5", kind: "suggested", x: 56, y: 280, at: "below", row: 0 },
    ], "the bar's highest note is above the staff, its lowest below: the marks clear them");
    const inStaff = place([{ id: "a", text: "C5", kind: "name" }], [head("a", 50, 120)]);
    assert.equal(inStaff[0].y, 97, "a name stands nearer: 3 above the staff's top line");
    const one = [{ staves: [{ n: 1, top: 100, bottom: 140, space: 10 }] }];
    assert.equal(place([{ id: "a", text: "2", kind: "suggested" }], [head("a", 50, 120)], one)[0].at, "above", "one staff alone has its marks over it");
});

test("the app's marks of the notes struck together stack outward in the order of the notes, a name beyond the digits and beyond an own digit there", () => {
    const heads = [head("a", 50, 130), head("b", 50, 110), head("c", 90, 110)];
    const marks = [{ id: "b", text: "C5", kind: "name" }, { id: "b", text: "5", kind: "suggested" }, { id: "a", text: "1", kind: "suggested" }, { id: "c", text: "3", kind: "suggested" }];
    const rows = place(marks, heads).map((mark) => [mark.text, mark.row, mark.x]);
    assert.deepEqual(rows, [["1", 0, 56], ["5", 1, 56], ["C5", 2, 56], ["3", 0, 96]], "over the staff the bottom note's digit is nearest, the top note's above it");
    const under = [head("d", 50, 210, 2), head("e", 50, 230, 2)];
    const below = place([{ id: "e", text: "5", kind: "suggested" }, { id: "d", text: "1", kind: "suggested" }], under);
    assert.deepEqual(below.map((mark) => [mark.text, mark.row]), [["1", 0], ["5", 1]], "under the staff the top note's digit is nearest");
    const high = [head("a", 50, 60, 1, 0, { room: 0 })];
    const both = place([own("a", "2"), { id: "a", text: "C6", kind: "name" }], high);
    assert.deepEqual(both.map((mark) => [mark.text, mark.at, mark.y, mark.row]), [["2", "above", 54, 0], ["C6", "above", 54, 1]], "the name a row beyond the digit, so it never lies on it");
    const stemmed = place([own("a", "2"), { id: "a", text: "C5", kind: "name" }], [head("a", 50, 100, 1, 0, { room: 0, stemEnd: 60 })]);
    assert.deepEqual(stemmed.map((mark) => [mark.text, mark.y, mark.row]), [["2", 54, 0], ["C5", 54, 1]], "the own digit over the stem's end is nearer: the name a row beyond it");
});

test("the names of a bar's staff are one line, 3 clear of its notes, stems and beams, over the upper staff and under the lower", () => {
    const heads = [head("a", 50, 120, 1, 0, { stemEnd: 85 }), head("c", 90, 110), head("d", 50, 210, 2, 0, { stemEnd: 262 }), head("e", 90, 230, 2)];
    const names = place(heads.map(({ id }) => ({ id, text: "C", kind: "name" })), heads);
    assert.deepEqual(names.map((name) => [name.id, name.at, name.y]), [["a", "above", 82], ["c", "above", 82], ["d", "below", 265], ["e", "below", 265]]);
});

test("a mark whose note is not engraved now is left out, and no marks read no notes", () => {
    assert.deepEqual(place([own("zz", "1")], [head("a", 50, 120)]), []);
    assert.deepEqual(place([], [head("a", 50, 120)]), []);
});

test("the page read gives each note the room right of its head, to the next note or sign or the barline, and its stem's end", () => {
    const notes = new Map(readPage(svg, 1).notes.map((note) => [note.id, note]));
    const near = (id) => Math.round(notes.get(id).room);
    assert.ok(near("a1") < 6, "a dotted note: its dot is the sign next to it");
    assert.ok(near("a2") < near("b1") && near("a3") < 10, "beamed sixteenths and a triplet's notes stand close");
    assert.ok(near("b1") > 30, "a quarter note before a rest has room");
    assert.equal(near("a6"), near("a7"), "a chord's notes have the same room, to the barline");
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
