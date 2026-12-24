// Where the words «+1 перед местом» stand by the bar before the place (Scripts/score/lead-label.ts; C-04, E-leadbar-5):
// under its left end, on no note, nearest to where C-04 has them. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { placeLeadLabel } from "../../src/shared/wwwroot/js/score/lead-label.js";

const LABEL = { bar: { left: 400, right: 500, top: 100, bottom: 200 }, width: 120, height: 20, inset: 8, clear: 2, ceiling: 40, floor: 260, page: { left: 0, right: 1000 } };
const box = (left, right, top, bottom) => ({ left, right, top, bottom });

test("with nothing there the words stand on the bar's lower border, right of its left end", () => {
    assert.deepEqual(placeLeadLabel(LABEL, []), { left: 408, top: 190 });
    assert.deepEqual(placeLeadLabel(LABEL, [box(300, 600, 150, 180)]), { left: 408, top: 190 }, "notes higher in the bar are no matter");
});

test("low notes send them down past the lowest", () => {
    assert.deepEqual(placeLeadLabel(LABEL, [box(300, 600, 180, 204), box(300, 600, 205, 214)]), { left: 408, top: 216 });
});

test("they move aside where that is nearer, and stay by their bar", () => {
    assert.deepEqual(placeLeadLabel(LABEL, [box(520, 540, 180, 230)]), { left: 398, top: 190 }, "left of a handle at the bar's end");
    const { left } = placeLeadLabel({ ...LABEL, floor: 220 }, [box(410, 430, 180, 250)]);
    assert.ok(Math.min(left + 120, 500) - Math.max(left, 400) >= 50, "half of the bar is over them");
});

test("they stay on the bar's page: a narrow bar at its right edge has them end there", () => {
    const narrow = { ...LABEL, bar: { left: 294, right: 335, top: 100, bottom: 200 }, page: { left: 0, right: 375 } };
    assert.deepEqual(placeLeadLabel(narrow, []), { left: 255, top: 190 });
    const second = { ...LABEL, page: { left: 390, right: 1000 } };
    assert.ok(placeLeadLabel(second, [box(500, 540, 180, 260)]).left >= 390, "nor on the page beside it");
});

test("with no room before the next system they stand over the bar, and with none there either they do not show", () => {
    const low = box(300, 600, 180, 245);
    assert.deepEqual(placeLeadLabel(LABEL, [low]), { left: 408, top: 90 }, "on the upper border");
    assert.deepEqual(placeLeadLabel(LABEL, [low, box(300, 600, 80, 105)]), { left: 408, top: 58 }, "over what is printed there");
    assert.equal(placeLeadLabel(LABEL, [low, box(300, 600, 50, 105)]), null);
});
