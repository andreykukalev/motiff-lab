// How much the falling notes show (behavior.md, part 9; kit rules, «Падающие ноты»: each opening begins with two bars and
// five octaves, then only the musician changes them), run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { FallZoom } from "../../src/shared/wwwroot/js/roll/fall-zoom.js";

/** Für Elise: a bar of 3/8. */
const BAR = 720;
const HEIGHT = 404;

const place = { span: { start: 0, end: 8 * BAR }, barTicks: BAR, lowest: 40, highest: 76 };
const opened = () => {
    const zoom = new FallZoom();
    zoom.resize(HEIGHT);
    zoom.show(place);
    return zoom;
};
const shown = (zoom) => [zoom.report().bars, zoom.report().octaves];

test("an opening shows two bars and five octaves with the place's notes in the middle", () => {
    const zoom = opened();
    assert.deepEqual(shown(zoom), [2, 5]);
    assert.equal(zoom.scale, HEIGHT / (2 * BAR));
    assert.deepEqual([zoom.range.low, zoom.range.high], [24, 83], "four octaves of notes, E2 to E5");
    zoom.show({ ...place, barTicks: 1920, lowest: 60, highest: 62 });
    assert.deepEqual([...shown(zoom), zoom.range.low], [2, 5, 36], "another place has its own in the middle");
});

test("more octaves only where the place's notes need them, and five again for the next place", () => {
    const zoom = opened();
    zoom.show({ ...place, lowest: 22, highest: 100 });
    assert.deepEqual(shown(zoom), [2, 7]);
    zoom.show(place);
    assert.deepEqual(shown(zoom), [2, 5]);
});

test("the musician's own scale stays for another place and another height; the octaves grow only as far as other notes need", () => {
    for (const change of [(zoom) => zoom.step("keysOut"), (zoom) => zoom.step("lower"), (zoom) => zoom.keysTo(6),
        (zoom) => zoom.keysTo(5, zoom.range, 7)]) {
        const zoom = opened();
        zoom.step("timeIn");
        change(zoom);
        const before = shown(zoom);
        const { range } = zoom;
        zoom.resize(700);
        zoom.show(null);
        zoom.show({ ...place, lowest: 60, highest: 70 });
        assert.deepEqual([shown(zoom), zoom.range], [before, range], String(change));
        zoom.show({ ...place, lowest: 22, highest: 100 });
        assert.deepEqual(shown(zoom), [1, 7], String(change));
        zoom.show(place);
        assert.deepEqual([shown(zoom), zoom.range], [before, range], String(change));
    }
});

test("the next opening does not remember the scale", () => {
    const zoom = opened();
    const { scale, range } = zoom;
    for (const step of ["timeOut", "keysOut", "lower"]) {
        zoom.step(step);
    }
    zoom.show(null);
    zoom.open();
    zoom.show(place);
    assert.deepEqual([zoom.scale, zoom.range], [scale, range]);
});

test("a step is one bar or one octave, and says when there are no more", () => {
    const zoom = opened();
    zoom.step("timeOut");
    zoom.step("keysOut");
    assert.deepEqual(shown(zoom), [3, 6]);
    zoom.step("keysIn");
    zoom.step("keysIn");
    zoom.step("keysIn");
    zoom.step("timeIn");
    assert.deepEqual(shown(zoom), [2, 4], "four octaves are the fewest these notes need");
    assert.equal(zoom.report().keysIn, false);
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
    zoom.scaleTo(HEIGHT / (3.4 * BAR));
    assert.ok(Math.abs(zoom.scale - HEIGHT / (3.4 * BAR)) < 1e-9);
    assert.equal(zoom.report().bars, 3, "said in whole ones meanwhile");
    zoom.settle();
    assert.equal(zoom.scale, HEIGHT / (3 * BAR));
});

test("with no place chosen it opens the same, and the steps end at sixteen bars however long the rest is", () => {
    const zoom = opened();
    zoom.show({ ...place, span: { start: 0, end: 72_000 }, whole: true });
    assert.deepEqual(shown(zoom), [2, 5]);
    for (let i = 0; i < 60; i++) {
        zoom.step("timeOut");
    }
    assert.deepEqual([zoom.report().bars, zoom.report().timeOut], [16, false]);
});

test("nothing to tell before there is a place and a height", () => {
    const zoom = new FallZoom();
    zoom.show(place);
    assert.equal(zoom.report(), null);
    zoom.step("timeIn");
    zoom.resize(HEIGHT);
    assert.deepEqual(shown(zoom), [2, 5]);
});
