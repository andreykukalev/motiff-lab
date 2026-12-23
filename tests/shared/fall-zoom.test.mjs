// How much the falling notes show (brief 4.4.9: the scale is the musician's), run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { FallZoom } from "../../src/shared/wwwroot/js/roll/fall-zoom.js";

const place = { span: { start: 0, end: 5760 }, barTicks: 720, lowest: 40, highest: 76 };
const opened = (height = 400) => {
    const zoom = new FallZoom(() => ({ sixteenth: 20, gap: 3 }));
    zoom.resize(height);
    zoom.show(place);
    return zoom;
};

test("a turn of the iPad and another place leave the scale; only the keys move to hold the notes", () => {
    const zoom = opened();
    const scale = zoom.scale;
    assert.equal(scale, 400 / 1440, "two bars");
    zoom.resize(700);
    assert.equal(zoom.scale, scale);
    zoom.show({ ...place, barTicks: 1920, lowest: 60, highest: 90 });
    assert.equal(zoom.scale, scale);
    assert.ok(zoom.range.high >= 90);
});

test("opened again it starts anew, unless the musician chose the scale", () => {
    const zoom = opened();
    zoom.show(null);
    zoom.resize(800);
    zoom.show(place);
    assert.equal(zoom.scale, 800 / 1440);
    zoom.step("timeOut");
    const chosen = zoom.scale;
    zoom.show(null);
    zoom.show(place);
    assert.equal(zoom.scale, chosen);
});

test("the size the view is given as it opens is the opening's; a scale the musician chose stays", () => {
    const zoom = opened();
    zoom.show(null);
    zoom.show(place);
    zoom.resize(800, true);
    assert.equal(zoom.scale, 800 / 1440, "two bars in the room it has now");
    zoom.step("timeOut");
    const chosen = zoom.scale;
    zoom.resize(400, true);
    assert.equal(zoom.scale, chosen);
});

test("the steps go by whole bars and by octaves, and say when there are no more", () => {
    const zoom = opened();
    const bars = () => zoom.report().bars;
    zoom.step("timeOut");
    assert.equal(Math.round(bars() * 100), 300);
    zoom.step("timeIn");
    zoom.step("timeIn");
    assert.equal(Math.round(bars() * 100), 100);
    const whites = zoom.report().octaves * 7;
    zoom.step("keysIn");
    assert.equal(Math.round(zoom.report().octaves * 7), whites - 7);
    for (let i = 0; i < 20; i++) {
        zoom.step("timeOut");
        zoom.step("keysOut");
    }
    const report = zoom.report();
    assert.equal(Math.round(report.bars), 16);
    assert.deepEqual([report.timeOut, report.timeIn, report.keysOut, report.lower, report.higher], [false, true, false, false, false]);
});

test("the place goes whole into the view, and the opening's view comes back", () => {
    const zoom = opened();
    const { scale, range } = zoom;
    zoom.step("place");
    assert.equal(zoom.report().bars, 8);
    zoom.step("lower");
    zoom.step("opening");
    assert.equal(zoom.scale, scale);
    assert.deepEqual(zoom.range, range);
});

test("nothing to tell before there is a place and a height", () => {
    const zoom = new FallZoom(() => ({ sixteenth: 20, gap: 3 }));
    zoom.show(place);
    assert.equal(zoom.report(), null);
    zoom.step("timeIn");
    zoom.resize(400);
    assert.equal(zoom.report().bars, 2);
});
