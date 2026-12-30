// How much the falling notes show (brief, part 9; kit rules, «Падающие ноты»: «Авто» shows a few seconds ahead and every
// octave of the place, the musician's own scale stays), run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { autoBars, FallZoom } from "../../src/shared/wwwroot/js/roll/fall-zoom.js";

const LIMITS = { sixteenth: 20, aheadMin: 4, aheadMax: 6 };
/** Für Elise: a bar of 3/8, at ♪ = 101 in ticks a second. */
const BAR = 720, PACE = 101 * 240 / 60;
/** The lanes' heights on the boards, from the red line to the top: IN-06 in landscape, IN-05 upright. */
const LANDSCAPE = 296, UPRIGHT = 404;

const place = { span: { start: 0, end: 8 * BAR }, barTicks: BAR, lowest: 40, highest: 76, ownLowest: 40, ownHighest: 76 };
const opened = (height = UPRIGHT) => {
    const zoom = new FallZoom(() => LIMITS);
    zoom.setPace(PACE);
    zoom.resize(height);
    zoom.show(place);
    return zoom;
};
const shown = (zoom) => [zoom.report().bars, zoom.report().octaves, zoom.report().auto];

test("«Авто» shows the theme of Für Elise at ♪ = 101 as the boards do: two bars in landscape, three upright, four octaves", () => {
    assert.deepEqual(shown(opened(LANDSCAPE)), [2, 4, true]);
    assert.deepEqual(shown(opened(UPRIGHT)), [3, 4, true]);
    assert.equal(opened(LANDSCAPE).scale, LANDSCAPE / (2 * BAR));
});

test("«Авто» shows whole bars of four to six seconds, more of them the faster it goes, and at least one", () => {
    const high = 4000;
    const bars = (seconds) => autoBars(high, BAR, BAR / seconds, LIMITS);
    assert.deepEqual([1, 1.5, 2, 3, 4, 6].map(bars), [6, 4, 3, 2, 1, 1], "the most that are no more than six seconds");
    assert.equal(bars(3.5), 2, "one bar is fewer than four seconds, so two");
    assert.equal(bars(9), 1, "a slow bar alone");
    let before = Infinity;
    for (let seconds = 0.3; seconds < 10; seconds += 0.05) {
        assert.ok(bars(seconds) <= before, `never more bars at a slower tempo: ${seconds}`);
        before = bars(seconds);
    }
});

test("«Авто» shows fewer bars where a sixteenth would be lower than twenty, but never less than one", () => {
    const fast = 100000;
    assert.equal(autoBars(20 * 6 * 3, BAR, fast, LIMITS), 3, "a sixteenth of exactly twenty");
    assert.equal(autoBars(20 * 6 * 3 - 1, BAR, fast, LIMITS), 2);
    assert.equal(autoBars(50, 1920, fast, LIMITS), 1);
});

test("under «Авто» another place, another tempo and another height fit the view anew", () => {
    const zoom = opened();
    zoom.show({ ...place, barTicks: 1920, lowest: 60, highest: 90 });
    assert.deepEqual(shown(zoom), [1, 3, true], "a bar of 4/4 is 4.75 seconds");
    zoom.show(place);
    zoom.setPace(PACE / 2);
    assert.equal(zoom.report().bars, 3, "a tempo waits to be fitted");
    zoom.fit();
    assert.equal(zoom.report().bars, 2, "3.6 seconds a bar: one is too few");
    zoom.setPace(PACE);
    zoom.resize(LANDSCAPE);
    assert.equal(zoom.report().bars, 2);
});

test("any − or + or pinch switches «Авто» off, and then the bars stay; the octaves grow only as far as other notes need", () => {
    for (const change of [(zoom) => zoom.step("timeIn"), (zoom) => zoom.step("keysOut"), (zoom) => zoom.step("lower"),
        (zoom) => zoom.scaleTo(0.4), (zoom) => zoom.keysTo(6), (zoom) => zoom.keysTo(4, zoom.range, 4)]) {
        const zoom = opened();
        change(zoom);
        zoom.settle();
        const [bars, octaves, auto] = shown(zoom);
        assert.equal(auto, false, String(change));
        zoom.setPace(PACE * 3);
        zoom.fit();
        zoom.resize(700);
        zoom.show(null);
        zoom.show({ ...place, lowest: 60, highest: 70 });
        assert.deepEqual(shown(zoom), [bars, octaves, false], String(change));
        zoom.show({ ...place, lowest: 22, highest: 100 });
        assert.deepEqual(shown(zoom), [bars, 7, false], String(change));
    }
});

test("a touch that changes nothing leaves «Авто» on", () => {
    const zoom = opened();
    zoom.scaleTo(zoom.scale);
    zoom.keysTo(4.2, zoom.range, 0);
    zoom.step("keysIn");
    assert.deepEqual(shown(zoom), [3, 4, true], "four octaves are the fewest these notes need");
});

test("«Авто» brings the place's own view back", () => {
    const zoom = opened();
    const { scale, range } = zoom;
    for (const step of ["timeOut", "keysOut", "lower", "auto"]) {
        zoom.step(step);
    }
    assert.deepEqual([zoom.scale, zoom.range, zoom.report().auto], [scale, range, true]);
});

test("a step is one bar or one octave, and says when there are no more", () => {
    const zoom = opened();
    assert.deepEqual([zoom.report().keysIn, zoom.report().timeIn], [false, true]);
    zoom.step("timeOut");
    zoom.step("keysOut");
    assert.deepEqual(shown(zoom), [4, 5, false]);
    zoom.step("keysIn");
    zoom.step("timeIn");
    assert.deepEqual(shown(zoom), [3, 4, false]);
    for (let i = 0; i < 20; i++) {
        zoom.step("timeOut");
        zoom.step("keysOut");
    }
    const report = zoom.report();
    assert.deepEqual([report.bars, Math.round(report.octaves * 7)], [16, 52], "the whole keyboard is seven octaves and three keys");
    assert.deepEqual([report.timeOut, report.timeIn, report.keysOut, report.lower, report.higher], [false, true, false, false, false]);
    zoom.step("keysIn");
    assert.equal(zoom.report().octaves, 7);
    for (let i = 0; i < 20; i++) {
        zoom.step("timeIn");
    }
    assert.deepEqual([zoom.report().bars, zoom.report().timeIn], [1, false]);
});

test("a place longer than sixteen bars is stepped out to its whole", () => {
    const zoom = opened();
    zoom.show({ ...place, span: { start: 0, end: 40 * BAR } });
    for (let i = 0; i < 60; i++) {
        zoom.step("timeOut");
    }
    assert.deepEqual([zoom.report().bars, zoom.report().timeOut], [40, false]);
    zoom.show(place);
    assert.equal(zoom.report().bars, 16);
});

test("two fingers spread the bars freely, and whole ones stay once they are lifted", () => {
    const zoom = opened();
    zoom.scaleTo(UPRIGHT / (2.4 * BAR));
    assert.equal(zoom.scale, UPRIGHT / (2.4 * BAR));
    assert.equal(zoom.report().bars, 2, "said in whole ones meanwhile");
    zoom.settle();
    assert.equal(zoom.scale, UPRIGHT / (2 * BAR));
});

test("a bar more while the keys are widened for the sound outside the place leaves the place its own keys", () => {
    const zoom = opened();
    const { low, high } = zoom.range;
    zoom.show({ ...place, lowest: 24, highest: 100 });
    zoom.step("timeOut");
    zoom.show(place);
    assert.deepEqual([zoom.range.low, zoom.range.high, zoom.report().auto], [low, high, false]);
});

test("with no place chosen «Авто» is the same, and the steps end at sixteen bars however long the rest is", () => {
    const zoom = opened(LANDSCAPE);
    zoom.show({ ...place, span: { start: 0, end: 72_000 }, whole: true });
    assert.deepEqual([zoom.report().bars, zoom.report().auto], [2, true]);
    for (let i = 0; i < 60; i++) {
        zoom.step("timeOut");
    }
    assert.deepEqual([zoom.report().bars, zoom.report().timeOut], [16, false]);
});

test("nothing to tell before there is a place and a height", () => {
    const zoom = new FallZoom(() => LIMITS);
    zoom.setPace(PACE);
    zoom.show(place);
    assert.equal(zoom.report(), null);
    zoom.step("timeIn");
    zoom.resize(UPRIGHT);
    assert.deepEqual(shown(zoom), [3, 4, true]);
});
