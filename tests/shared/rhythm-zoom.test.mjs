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

test("an opening shows five bars (IN-10), and bars of another length or another room do not change the number", () => {
    const zoom = opened(1440);
    assert.equal(zoom.report().bars, 5);
    zoom.fit({ barTicks: 1920, width: 700, touch: 44 });
    assert.equal(zoom.report().bars, 5);
    assert.equal(zoom.scale, 700 / (5 * 1920));
    zoom.step("timeOut");
    zoom.fit({ barTicks: 720, width: 907, touch: 44 });
    assert.equal(zoom.report().bars, 6, "the musician's own");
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
