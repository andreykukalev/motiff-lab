// How many bars the two hands' rhythm shows (Scripts/roll/rhythm-zoom.ts), run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import test from "node:test";

const { RhythmZoom } = await import("../../src/shared/wwwroot/js/roll/rhythm-zoom.js");

const opened = (barTicks, width = 907) => {
    const zoom = new RhythmZoom();
    zoom.fit({ barTicks, width, touch: 44 });
    return zoom;
};

test("an opening shows about thirty sixteenths in whole bars, at least one", () => {
    assert.deepEqual([720, 960, 1440, 1920, 9600].map((ticks) => opened(ticks).report().bars), [5, 4, 3, 2, 1]);
    assert.equal(opened(720).scale, 907 / (5 * 720), "as the canvas draws it");
});

test("a step is a bar, never narrower than two touch targets; a pinch settles on whole bars; the next opening forgets both", () => {
    const zoom = opened(720);
    zoom.step("timeIn");
    assert.equal(zoom.report().bars, 4);
    zoom.scaleTo(907 / (6.4 * 720));
    assert.ok(Math.abs(zoom.scale - 907 / (6.4 * 720)) < 1e-9);
    zoom.settle();
    assert.equal(zoom.scale, 907 / (6 * 720));
    for (let i = 0; i < 9; i++) {
        zoom.step("timeOut");
    }
    assert.deepEqual([zoom.report().bars, zoom.report().timeOut, zoom.report().timeIn], [10, false, true]);
    for (let i = 0; i < 12; i++) {
        zoom.step("timeIn");
    }
    assert.deepEqual([zoom.report().bars, zoom.report().timeOut, zoom.report().timeIn], [1, true, false]);
    zoom.open();
    assert.equal(zoom.report().bars, 5);
});
