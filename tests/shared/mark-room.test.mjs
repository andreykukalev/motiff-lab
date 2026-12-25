// Where a pencil's stroke may stand once its bars went to other lines (#1354; Scripts/score/mark-room.ts), run in Node on the
// compiled module:   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { barsOfPage, movedIntoRoom, pageRooms } from "../../src/shared/wwwroot/js/score/mark-room.js";

const box = (left, right, top, bottom) => ({ left, right, top, bottom });

test("a page's room goes to the middle of the paper between the pages, and to the document's edge at the ends", () => {
    const whole = box(0, 1000, 0, 700);
    assert.deepEqual(pageRooms([box(20, 460, 10, 690), box(500, 980, 10, 690)], whole), [box(0, 480, 0, 700), box(480, 1000, 0, 700)]);
    assert.deepEqual(pageRooms([box(20, 460, 10, 300), box(20, 460, 324, 690)], box(0, 480, 0, 700)), [box(0, 480, 0, 312), box(0, 480, 312, 700)]);
});

test("in two columns a page is stopped by the one beside it and the one under it only", () => {
    const pages = [box(0, 400, 0, 500), box(424, 824, 0, 500), box(0, 400, 524, 1024), box(424, 824, 524, 1024)];
    assert.deepEqual(pageRooms(pages, box(0, 824, 0, 1024)), [box(0, 412, 0, 512), box(412, 824, 0, 512), box(0, 412, 512, 1024), box(412, 824, 512, 1024)]);
});

const rooms = [box(0, 480, 0, 700), box(480, 1000, 0, 700)];
const bar = box(380, 460, 100, 180);

test("a stroke that reaches past its page is moved back by just what it reached past it, up and down too", () => {
    assert.deepEqual(movedIntoRoom([{ x: 400, y: 120 }, { x: 530, y: 130 }], bar, rooms), { x: -50, y: 0 });
    assert.deepEqual(movedIntoRoom([{ x: 490, y: 690 }, { x: 500, y: 760 }], bar, rooms), { x: -20, y: -60 });
    assert.deepEqual(movedIntoRoom([{ x: 470, y: -30 }, { x: 600, y: 10 }], box(500, 580, 100, 180), rooms), { x: 10, y: 30 });
});

test("a stroke in its page's room stands where it is, in the page's margin too", () => {
    assert.deepEqual(movedIntoRoom([{ x: 400, y: 120 }, { x: 478, y: 5 }], bar, rooms), { x: 0, y: 0 });
    assert.deepEqual(movedIntoRoom([{ x: 9000, y: 0 }], bar, []), { x: 0, y: 0 });
});

test("a stroke longer than the room starts at the room's edge", () => {
    assert.deepEqual(movedIntoRoom([{ x: 300, y: 120 }, { x: 900, y: 130 }], bar, rooms), { x: -300, y: 0 });
});

test("a stroke begun on a page is kept against that page's bars, though one of the page beside is nearer", () => {
    const beside = box(380, 460, 600, 680), own = box(500, 580, 100, 180);
    assert.deepEqual(barsOfPage([beside, own], { x: 500, y: 640 }, rooms), [own]);
    assert.deepEqual(barsOfPage([beside], { x: 500, y: 640 }, rooms), [beside], "a page with no bars");
    assert.deepEqual(barsOfPage([beside, own], { x: 500, y: 640 }, []), [beside, own]);
});
