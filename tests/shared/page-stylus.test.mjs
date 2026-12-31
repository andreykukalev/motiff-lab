// The stylus where it writes on the iPad's score page (canvas ST-01; behavior.md, 4.11.9): which sign a press of it is on
// (Scripts/score/ipad-page/page-stylus.ts) and how long the page stands after it (page-sounding.ts `writing`). In Node on the
// compiled modules, over the stand-in for the page:   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { Element, module, page, posted } from "./page-stand-in.mjs";

const { barAt, freeSpot, pressSign } = await module("page-stylus");
const { playing, writing } = await module("page-sounding");
const { state } = await module("page-state");

/** A sign or a button at a box, under `mark` as the page finds it. */
function sign(selector, [left, top, width, height], dataset = {}, mark = undefined) {
    const element = Object.assign(new Element(), { dataset, matches: (asked) => asked === selector,
        getBoundingClientRect: () => ({ left, top, width, height, right: left + width, bottom: top + height }) });
    element.closest = (asked) => (asked === (mark ?? selector) ? element : null);
    return element;
}

const number = sign(".phrase-sign", [100, 50, 10, 14]);
const target = sign(".phrase-mark", [83, 35, 44, 44], { phrase: "3" });
const name = sign(".phrase-sign", [200, 50, 60, 22]);
const nameTarget = sign(".place-mark", [200, 39, 60, 44], { onset: "480", end: "1920" });
const note = sign(".marker", [300, 60, 24, 24], { note: "n7" });
const label = sign(".label-sign", [400, 90, 50, 16]);
const labelTarget = sign(".label-mark", [390, 76, 70, 44], { onset: "480", end: "960" });
const hidden = sign(".marker", [0, 0, 0, 0], { note: "away" });
page.querySelectorAll = (asked) => {
    if (asked.includes("button.")) {
        return asked.includes(".phrase-mark") ? [target, nameTarget] : [labelTarget];
    }
    return [[".marker", hidden], [".phrase-sign", number], [".phrase-sign", name], [".label-sign", label], [".marker", note]]
        .filter(([kind]) => asked.includes(kind)).map(([, shown]) => shown);
};

function press(x, y) {
    posted.length = 0;
    return [pressSign({ x, y }), ...posted];
}

test("the stylus lifted on a phrase's number or a margin note's sign presses it, within 24 by 24 round the sign", () => {
    assert.deepEqual(press(105, 57), [true, { phraseMark: 3 }]);
    assert.deepEqual(press(116, 68), [true, { phraseMark: 3 }], "12 beside a number 10 by 14, and 11 under its middle");
    assert.deepEqual(press(312, 72), [true, { noteMarker: "n7" }]);
});

test("the stylus lifted on a place's name names its place, as a finger does (#1433)", () => {
    assert.deepEqual(press(230, 60), [true, { placeMark: { onset: 480, end: 1920 } }]);
});

test("the stylus lifted on a label's words opens its menu beside the sign, as a finger does", () => {
    const [pressed, message] = press(425, 98);
    assert.equal(pressed, true);
    assert.deepEqual([message.labelMark.onset, message.labelMark.end], [480, 960]);
    assert.deepEqual(press(425, 118), [false], "under the words, in a finger's target only");
});

test("elsewhere, in a finger's larger target too, nothing is pressed and the dot stays", () => {
    assert.deepEqual(press(119, 57), [false], "14 beside the number, in its 44 target");
    assert.deepEqual(press(105, 71), [false]);
    assert.deepEqual(press(2, 2), [false], "a sign hidden with its layer has no place");
});

test("while «Пальцы» asks for notes the stylus lifted on one, within 24 by 24, picks it as a finger does; elsewhere it writes", async () => {
    const { fingering } = await module("page-fingering");
    const { geometry } = state;
    const head = { id: "n_1", bar: 0, staff: 1, left: 600, top: 300, right: 612, bottom: 310, cx: 606, cy: 305 };
    state.geometry = { notes: [head], bars: [], note: () => head };
    fingering({ notes: ["n_1"] });
    const [pressed, message] = press(606, 316);
    assert.deepEqual([pressed, message?.finger], [true, "n_1"]);
    assert.deepEqual(press(606, 320), [false], "15 from its middle: a dot");
    fingering({ notes: [] });
    assert.deepEqual(press(606, 305), [false], "nothing asks for a note");
    state.geometry = geometry;
});

test("the page stands while the stylus is on the screen and two seconds after, then goes to the cursor though the same note sounds", (context) => {
    let now = 10_000;
    context.mock.method(performance, "now", () => now);
    globalThis.CSS = { escape: (id) => id };
    const scrolled = [];
    window.scrollTo = (to) => scrolled.push(to.top);
    const system = Object.assign(new Element(), { getBoundingClientRect: () => ({ top: 2000, bottom: 2100, left: 0, right: 400, width: 400, height: 100 }) });
    page.querySelector = () => Object.assign(new Element(), { closest: () => system });
    let sounds = "a";
    state.timeline = { soundingAt: () => (sounds === null ? [] : [sounds]) };
    state.heads = null;
    const goes = (auto = true) => {
        scrolled.length = 0;
        playing({ tick: 10, playing: true, auto });
        return scrolled.length > 0;
    };

    writing({ on: true });
    now += 60_000;
    assert.equal(goes(), false, "a long word");
    writing({ on: false });
    sounds = "b";
    now += 1_900;
    assert.equal(goes(), false, "the stylus lifted less than two seconds ago");
    now += 100;
    assert.equal(goes(), true, "the same note sounds on, and the page catches up");
    assert.equal(goes(), false, "once");

    writing({ on: true });
    sounds = "c";
    assert.equal(goes(false), false, "Swift says no following either while a stroke is written");
    writing({ on: false });
    now += 2_000;
    assert.equal(goes(), true, "and the page still catches up at the same note");

    writing({ on: true });
    sounds = "d";
    goes(false);
    writing({ on: false });
    now += 2_000;
    sounds = null;
    assert.equal(goes(), false, "a rest has no note to go to");
    sounds = "d";
    assert.equal(goes(), true, "the next note has");
    playing({ tick: 10, playing: false });
});

test("«назад» takes the first of the places on the margin that stands over no margin note's sign (ST-02)", () => {
    const spot = (top) => ({ left: 296, right: 340, top, bottom: top + 44 });
    page.querySelectorAll = (asked) => (asked.includes(".marker") ? [hidden, note] : []);
    assert.equal(freeSpot({ spots: [spot(200), spot(20)] }), 0);
    assert.equal(freeSpot({ spots: [spot(50), spot(20), spot(90)] }), 2, "over the note's sign, over its top edge, then clear under it");
    assert.equal(freeSpot({ spots: [spot(50), spot(40)] }), 0, "a sign at each: where it always stands");
});

test("the bar under the tip is the nearest one; none with no notes or an end not known", () => {
    const { geometry } = state;
    state.geometry = { barNear: (x) => (x < 100 ? { tick: 0, end: 240 } : x < 200 ? { tick: 240, end: Infinity } : undefined) };
    assert.deepEqual(barAt({ x: 5, y: 5 }), { start: 0, end: 240 });
    assert.equal(barAt({ x: 150, y: 5 }), null);
    assert.equal(barAt({ x: 300, y: 5 }), null);
    state.geometry = null;
    assert.equal(barAt({ x: 5, y: 5 }), null);
    state.geometry = geometry;
});
