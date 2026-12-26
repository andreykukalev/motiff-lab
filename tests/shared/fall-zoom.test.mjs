// How much the falling notes show (kit rules, «Падающие ноты», «Масштаб»: «Авто» shows the place whole, the musician's own
// scale stays), run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { autoScale, FallZoom } from "../../src/shared/wwwroot/js/roll/fall-zoom.js";

const place = { span: { start: 0, end: 5760 }, barTicks: 720, lowest: 40, highest: 76, once: false };
const opened = (height = 400) => {
    const zoom = new FallZoom(() => 8);
    zoom.resize(height);
    zoom.show(place);
    return zoom;
};
const bars = (zoom) => Math.round(zoom.report().bars * 100) / 100;

test("«Авто» shows a place whole; one whose sixteenths would be too low opens on as much as goes in", () => {
    assert.equal(autoScale(400, { start: 720, end: 3600 }, 8), 400 / 2880);
    assert.equal(autoScale(400, { start: 0, end: 6000 }, 8), 8 / 120, "a sixteenth of exactly the least");
    assert.equal(autoScale(400, { start: 0, end: 60000 }, 8), 8 / 120, "the rest comes down");
    assert.equal(autoScale(400, { start: 0, end: 120 }, 8), 1, "no larger than the largest scale");
});

test("under «Авто» another place, a turn of the iPad and another size fit the place anew", () => {
    const zoom = opened();
    assert.deepEqual([bars(zoom), zoom.report().auto], [8, true]);
    const { range } = zoom;
    zoom.show({ ...place, span: { start: 0, end: 1440 }, lowest: 60, highest: 90 });
    assert.equal(bars(zoom), 2);
    assert.ok(zoom.range.high >= 90);
    zoom.resize(700);
    assert.equal(bars(zoom), 2);
    zoom.show(place);
    assert.equal(bars(zoom), 8);
    assert.deepEqual(zoom.range, range, "the place's own keys again");
});

test("any − or + or pinch switches «Авто» off, and then the scale stays; only the keys move to hold the notes", () => {
    for (const change of [(zoom) => zoom.step("timeIn"), (zoom) => zoom.step("keysIn"), (zoom) => zoom.step("lower"),
        (zoom) => zoom.scaleTo(0.2), (zoom) => zoom.keysTo(20), (zoom) => zoom.shift(1)]) {
        const zoom = opened();
        change(zoom);
        assert.equal(zoom.report().auto, false, String(change));
        const { scale } = zoom;
        const keys = zoom.report().octaves;
        zoom.resize(700);
        zoom.show(null);
        zoom.show({ ...place, barTicks: 1920, lowest: 60, highest: 90 });
        assert.deepEqual([zoom.scale, zoom.report().octaves], [scale, keys], String(change));
        assert.ok(zoom.range.high >= 90);
    }
});

test("«Авто» brings the place's own view back", () => {
    const zoom = opened();
    const { scale, range } = zoom;
    zoom.step("timeIn");
    zoom.step("keysOut");
    zoom.step("lower");
    zoom.step("auto");
    assert.deepEqual([zoom.scale, zoom.range, zoom.report().auto], [scale, range, true]);
});

test("the steps go by whole bars and by octaves, and say when there are no more", () => {
    const zoom = opened();
    zoom.step("timeIn");
    assert.equal(bars(zoom), 6);
    zoom.step("timeIn");
    assert.equal(bars(zoom), 4);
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

test("a place longer than sixteen bars is stepped out to its whole", () => {
    const zoom = opened();
    zoom.show({ ...place, span: { start: 0, end: 40 * 720 } });
    for (let i = 0; i < 20 && zoom.report().timeOut; i++) {
        zoom.step("timeOut");
    }
    assert.deepEqual([bars(zoom), zoom.report().timeOut], [40, false]);
});

test("a piece with no place chosen opens on two bars, and is stepped out to sixteen", () => {
    const zoom = opened();
    zoom.show({ ...place, span: { start: 0, end: 72_000 }, once: true });
    assert.deepEqual([bars(zoom), zoom.report().auto], [2, true]);
    while (zoom.report().timeOut) {
        zoom.step("timeOut");
    }
    assert.equal(bars(zoom), 16);
});

test("nothing to tell before there is a place and a height", () => {
    const zoom = new FallZoom(() => 8);
    zoom.show(place);
    assert.equal(zoom.report(), null);
    zoom.step("timeIn");
    zoom.resize(400);
    assert.deepEqual([bars(zoom), zoom.report().auto], [8, true]);
});
