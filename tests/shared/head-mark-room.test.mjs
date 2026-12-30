// Where the marks at noteheads lie by their sizes (issue #1256; Scripts/score/head-mark-room.ts): what the app writes
// lies on no other mark, note, system or phrase's sign, stays by its own note, and is left out where it has no room.
// Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { homeBox, settleHeadMarks } from "../../src/shared/wwwroot/js/score/head-mark-room.js";

const CLEAR = 2;
const box = (left, right, top, bottom) => ({ left, right, top, bottom });
/** Under a staff at 100–140 whose next system starts at 260; a notehead 6 wide. */
const room = (around = [], more = {}) => ({ around, ceiling: 0, floor: 260, page: { left: 0, right: 400 }, staff: { top: 100, bottom: 140 }, ...more });
/** One of the app's marks 20 high at the note whose middle is `x`, `row` of its column, 150 under the staff or 90 over it. */
const mark = (kind, x, width, { row = 0, at = "below", around, more } = {}) =>
    ({ mark: { id: `${x}`, text: "", kind, x, y: at === "below" ? 150 : 90, at, row }, width, height: 20, head: box(x - 3, x + 3, 110, 116), room: room(around, more) });
const settle = (...marks) => settleHeadMarks(marks, CLEAR);
const lying = (boxes) => boxes.map((one) => (one === null ? null : [one.left, one.top]));

test("the musician's own digits lie at their place: beside, over and under the note, each a line of its own apart", () => {
    const own = (at, row) => homeBox({ mark: { id: "a", text: "1", kind: "own", x: 100, y: 50, at, row }, width: 10, height: 20 });
    assert.deepEqual(own("beside", -0.5), box(100, 110, 30, 50));
    assert.deepEqual(own("above", 1), box(95, 105, 10, 30));
    assert.deepEqual(own("below", 1), box(95, 105, 70, 90));
});

test("a mark with room round it lies at its place, a digit and a name of one note a row apart", () => {
    assert.deepEqual(lying(settle(mark("suggested", 100, 16), mark("name", 100, 30, { row: 1 }))), [[92, 150], [85, 172]]);
    assert.deepEqual(lying(settle(mark("suggested", 100, 16, { at: "above" }), mark("name", 100, 30, { row: 1, at: "above" }))), [[92, 70], [85, 48]]);
});

test("a name's sign hangs right of the letter, whose own middle is over the note", () => {
    const [box] = settleHeadMarks([{ ...mark("name", 100, 18), middle: 5 }], CLEAR);
    assert.deepEqual([box.left, box.right], [95, 113]);
});

test("the digits of quick notes stand side by side round them, the first giving way too", () => {
    assert.deepEqual(lying(settle(mark("suggested", 90, 16), mark("suggested", 100, 16), mark("suggested", 110, 16))), [[74, 150], [92, 150], [110, 150]]);
    const names = settle(mark("name", 100, 30), mark("name", 110, 30));
    assert.deepEqual(lying(names), [[74, 150], [106, 150]], "two names, each still over its notehead or edge to edge with it");
});

test("a mark that would leave its notehead goes to the row beyond instead", () => {
    const placed = settle(...[96, 100, 104].map((x) => mark("name", x, 30, { more: { floor: 300 } })));
    assert.equal(new Set(placed.map((one) => one.top)).size > 1, true);
    for (const [index, one] of placed.entries()) {
        const { head } = mark("name", [96, 100, 104][index], 30);
        assert.ok(one.left <= head.right && one.right >= head.left, "by its note");
    }
});

test("it moves off a note, another system or a phrase's sign to the nearest clear spot by its note", () => {
    assert.deepEqual(lying(settle(mark("name", 100, 30, { around: [box(110, 200, 145, 180)] }))), [[78, 150]], "aside");
    assert.deepEqual(lying(settle(mark("name", 100, 30, { around: [box(60, 140, 145, 160)] }))), [[85, 162]], "or down, where aside is off its note");
    assert.deepEqual(lying(settle(mark("name", 100, 30, { around: [box(60, 140, 165, 200)] }))), [[85, 142]], "or nearer the staff");
});

test("one with no room by its note is left out: never on the notes, nor nearer the next system than its own", () => {
    assert.deepEqual(settle(mark("name", 100, 30, { around: [box(0, 400, 140, 200)] })), [null], "room only by the next system, whose name it would seem");
    assert.deepEqual(settle(mark("name", 100, 30, { around: [box(0, 400, 140, 400)] })), [null]);
    const digitFirst = settle(mark("name", 100, 30, { around: [box(0, 85, 140, 300), box(115, 400, 140, 300), box(0, 400, 171, 300)] }),
        mark("suggested", 100, 16, { around: [box(0, 85, 140, 300), box(115, 400, 140, 300), box(0, 400, 171, 300)] }));
    assert.deepEqual(lying(digitFirst), [null, [92, 150]], "the digit asked for has the room before the name");
});

test("a chord's digits keep the order of its notes where they move", () => {
    const around = [box(60, 140, 145, 160)];
    const [near, far] = settle(mark("suggested", 100, 16, { around }), mark("suggested", 100, 16, { row: 1, around }));
    assert.ok(near.bottom <= far.top, "the second beyond the first");
});

test("it stays on its page", () => {
    const edge = settle(mark("name", 390, 30, { around: [box(300, 388, 140, 300)] }));
    assert.deepEqual(edge, [null], "right of what is printed there it would leave the page");
});
