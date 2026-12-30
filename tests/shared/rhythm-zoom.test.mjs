// How many bars a row of the two hands' rhythm holds (kit rules, «Падающие ноты», «Масштаб»; canvas IN-10;
// Scripts/roll/rhythm-zoom.ts), run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { RhythmZoom } from "../../src/shared/wwwroot/js/roll/rhythm-zoom.js";

const fitted = (room) => {
    const zoom = new RhythmZoom();
    zoom.fit({ bars: 8, width: 1050, touch: 44, rows: 2, ...room });
    return zoom;
};

test("«Авто» takes as many bars a row as are easily read, more only where that shows them all", () => {
    assert.equal(fitted().perRow, 4, "eight bars in two rows, as on the canvas");
    assert.equal(fitted({ width: 730, rows: 4 }).perRow, 4);
    assert.equal(fitted({ width: 700, rows: 4 }).perRow, 2, "all of them in four rows");
    assert.equal(fitted({ width: 700, rows: 2 }).perRow, 4, "narrower, for all to be seen");
    assert.equal(fitted({ width: 700, rows: 1 }).perRow, 2, "all cannot be seen: as they read best");
    assert.equal(fitted({ bars: 3 }).perRow, 3);
    assert.equal(fitted({ bars: 0 }).perRow, 1);
});

test("a step takes one bar a row less or more, says when there are no more, and stays until «Авто»", () => {
    const zoom = fitted();
    const seen = () => { const { bars, auto, timeIn, timeOut } = zoom.report(); return [bars, auto, timeIn, timeOut]; };
    const steps = (step, count) => { for (let i = 0; i < count; i++) { zoom.step(step); } };
    assert.deepEqual(seen(), [4, true, true, true]);
    zoom.step("timeOut");
    assert.deepEqual(seen(), [5, false, true, true]);
    steps("timeOut", 9);
    assert.deepEqual(seen(), [8, false, true, false], "all the bars there are");
    steps("timeIn", 9);
    assert.deepEqual(seen(), [1, false, false, true]);
    steps("timeOut", 2);
    zoom.fit({ bars: 16, width: 700, touch: 44, rows: 1 });
    assert.deepEqual(seen(), [3, false, true, true], "another place keeps the musician's own");
    steps("timeOut", 9);
    assert.deepEqual(seen(), [7, false, true, false], "none narrower than two touch targets");
    zoom.step("auto");
    zoom.fit({ bars: 3, width: 1050, touch: 44, rows: 2 });
    assert.deepEqual(seen(), [3, true, true, false], "as many as there are");
});
