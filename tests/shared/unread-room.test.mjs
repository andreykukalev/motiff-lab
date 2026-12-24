// Room among the engraved systems for the pages of a PDF not read (canvas PD-18; src/shared/Scripts/score/unread-room.ts):
// where it goes and the page with its systems lower. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";
import { roomPlace, shifts, withRooms } from "../../src/shared/wwwroot/js/score/unread-room.js";

/** A page of systems 100 high, 200 apart, each with bars named by their ticks. */
function page(number, ...systems) {
    const bars = systems.flatMap((ticks, system) => ticks.map((tick) => {
        const box = { left: 0, right: 50, top: system * 200, bottom: system * 200 + 100 };
        return { id: `m${tick}`, system, ...box, staves: [{ n: 1, space: 10, ...box }], ink: { ...box, bottom: box.bottom + 20 } };
    }));
    let index = 0;
    return {
        number, width: 500, height: 600, bars,
        systems: systems.map((ticks, system) => ({ left: 0, right: 500, top: system * 200, bottom: system * 200 + 100, bars: ticks.map(() => index++) })),
        notes: bars.map((bar, at) => ({ id: `n${at}`, bar: at, staff: 1, left: 0, right: 10, top: bar.top, bottom: bar.top + 10, cx: 5, cy: bar.top + 5, room: 40, ...(at === 0 ? {} : { stemEnd: bar.top + 60 }) })),
    };
}

const pages = [page(1, [0, 100], [200, 300]), page(2, [400, 500])];
const onsetOf = (id) => Number(id.slice(1));
const place = (tick, after = false, of = pages) => roomPlace(of, onsetOf, tick, after);

test("the room goes before the system its bar opens, at the foot of the page before where it opens a page", () => {
    assert.deepEqual(place(200), { page: 0, before: 1 });
    assert.deepEqual(place(400), { page: 0, before: 2 });
    assert.deepEqual(place(0), { page: 0, before: 0 }, "the piece's first");
});

test("a bar inside a system has it after that system, and the end of the piece after the last", () => {
    assert.deepEqual(place(300), { page: 0, before: 2 });
    assert.deepEqual(place(500, true), { page: 1, before: 1 });
    assert.deepEqual(place(500, true, [...pages, page(3)]), { page: 1, before: 1 }, "a page with no systems has no foot");
    assert.equal(place(150), null);
    assert.equal(place(0, true, []), null);
});

test("the systems after a room stand lower by it, with their bars, ink and notes, the page as high as told", () => {
    const [first] = pages;
    assert.deepEqual(shifts(first, [{ before: 1, height: 70 }]), [0, 70]);
    assert.deepEqual(shifts(first, [{ before: 0, height: 30 }, { before: 1, height: 70 }, { before: 2, height: 9 }]), [30, 100]);
    const lower = withRooms(first, [0, 70], 670);
    assert.equal(lower.height, 670);
    assert.deepEqual(lower.systems.map(({ top, bottom }) => [top, bottom]), [[0, 100], [270, 370]]);
    assert.deepEqual([lower.bars[1].top, lower.bars[2].top, lower.bars[2].ink.bottom, lower.bars[2].staves[0].top], [0, 270, 390, 270]);
    assert.deepEqual([lower.notes[2].cy, lower.notes[2].stemEnd, lower.notes[0].stemEnd], [275, 330, undefined]);
    assert.equal(first.systems[1].top, 200, "the engraved page stays as it was read");
});
