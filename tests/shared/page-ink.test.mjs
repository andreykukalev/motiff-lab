// The eraser on the iPad's score page (canvas ST-16; behavior.md, 4.11.9; Scripts/score/ipad-page/page-ink.ts): a mark under it
// fades and goes when it lifts, whole, and nothing but the marks is met. In Node on the compiled modules, over the stand-in for
// the page:   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { Element, module, page } from "./page-stand-in.mjs";

const { anchor, draw, rub, rubEnd } = await module("page-ink");
const { state } = await module("page-state");

/** The marks' layer: what `redraw` left in it, each mark's id with whether it fades. */
const layer = Object.assign(new Element(), { drawn: [], setAttribute() {}, replaceChildren() { this.drawn = []; }, append(path) { this.drawn.push(path); } });
page.getElementById = () => layer;
page.createElementNS = () => Object.assign(new Element(), { dataset: {}, setAttribute(name, value) { this[name] = value; }, append(path) { layer.drawn.push(path); } });
const shown = () => layer.drawn.map((path) => `${path.dataset.id}${path.class.includes("fading") ? " fades" : ""}`);

const frame = { tick: 0, page: 1, left: 0, right: 400, top: 50, bottom: 90, staffTop: 50, staffBottom: 90, space: 10, lineLeft: 0, lineRight: 400 };
state.frames = [frame];
state.byTick = new Map([[0, frame]]);
const line = (y) => Array.from({ length: 11 }, (_, i) => ({ x: 100 + i * 20, y, pressure: 0.5 }));

test("a mark under the eraser fades and goes whole when it lifts; the others stay", () => {
    const marks = [anchor({ points: line(70), tool: "pen", colour: "graphite" }), anchor({ points: line(200), tool: "highlighter", colour: "amber" })];
    const [near, far] = marks.map((mark) => mark.id);
    draw({ marks });
    assert.deepEqual(shown().sort(), [near, far].sort());
    assert.equal(rub({ points: [{ x: 200, y: 60 }, { x: 200, y: 80 }] }), 2, "both are still on the page");
    assert.deepEqual(shown().sort(), [`${near} fades`, far].sort());
    assert.deepEqual(rubEnd(), { removed: [marks[0]], added: [] });
    assert.deepEqual(shown(), [far], "gone as it lifts, before the answer");
    assert.deepEqual(rubEnd(), { removed: [], added: [] }, "a press over nothing");
});

test("with parts the eraser cuts at once and leaves the ends", () => {
    draw({ marks: [anchor({ points: line(70), tool: "pen", colour: "graphite" })] });
    assert.equal(rub({ points: [{ x: 200, y: 60 }, { x: 200, y: 80 }], part: true }), 2);
    assert.equal(shown().some((mark) => mark.endsWith("fades")), false);
    assert.equal(rubEnd().added.length, 2);
});

test("a stroke whose bar went to the page's edge is shown whole inside the page, rubbed where it is shown, and stays as it was saved (#1354)", () => {
    const own = page.querySelectorAll;
    // Written on a wide line; then the bar stands at the right of a page 220 wide, and the next page follows.
    const mark = anchor({ points: line(70), tool: "pen", colour: "graphite" });
    const saved = structuredClone(mark);
    const narrow = { ...frame, left: 150, right: 210, lineRight: 210 };
    page.querySelectorAll = (what) => what === "#pages > .page" ? [0, 240].map((left) => ({ getBoundingClientRect: () => ({ left, top: 0, right: left + 220, bottom: 800, width: 220, height: 800 }) })) : [];
    const lay = (bar) => {
        state.frames = [bar];
        state.byTick = new Map([[0, bar]]);
        draw({ marks: [mark] });
    };
    const reach = (drawn = 0) => {
        const across = layer.drawn[drawn].d.match(/-?[\d.]+ -?[\d.]+/g).map((pair) => Number(pair.split(" ")[0]));
        return [Math.min(...across), Math.max(...across)];
    };
    try {
        lay(frame);
        const written = reach();
        lay(narrow);
        const [left, right] = reach();
        assert.ok(right <= 232 && left >= 0, `inside the page: ${left} to ${right}`);
        assert.equal(rub({ points: [{ x: 60, y: 60 }, { x: 60, y: 80 }], part: true }), 2, "met where it is shown");
        const pieces = reach(0), other = reach(1);
        const { removed, added } = rubEnd();
        assert.deepEqual(removed, [saved]);
        assert.equal(added.length, 2);
        draw({ marks: added });
        assert.deepEqual([reach(0), reach(1)], [pieces, other], "its two ends stay where they were seen");
        assert.deepEqual(mark, saved, "what is saved is not moved");
        lay(frame);
        assert.deepEqual(reach(), written, "the former lines have it in its place again");
    } finally {
        page.querySelectorAll = own;
        lay(frame);
    }
});

test("a stroke on the clean foot of a short page stays on it when the pages are laid out again", () => {
    const own = page.querySelectorAll;
    page.querySelectorAll = () => [0, 240].map((left) => ({ getBoundingClientRect: () => ({ left, top: 0, right: left + 220, bottom: 800, width: 220, height: 800 }) }));
    const bars = [{ ...frame, right: 210, lineRight: 210, top: 650, bottom: 690, staffTop: 650 }, { ...frame, tick: 480, left: 250, right: 450, lineLeft: 250, lineRight: 450 }];
    const lay = () => {
        state.frames = [...bars];
        state.byTick = new Map(bars.map((bar) => [bar.tick, bar]));
    };
    try {
        lay();
        const mark = anchor({ points: Array.from({ length: 5 }, (_, i) => ({ x: 260 + i * 10, y: 670, pressure: 0.5 })), tool: "pen", colour: "graphite" });
        assert.equal(mark.bar, 480, "its own page's bar, though one of the page beside is nearer");
        draw({ marks: [mark] });
        const drawn = layer.drawn[0].d;
        lay();
        draw({ marks: [mark] });
        assert.equal(layer.drawn[0].d, drawn);
    } finally {
        page.querySelectorAll = own;
        state.frames = [frame];
        state.byTick = new Map([[0, frame]]);
    }
});

test("a stroke drawn over onto the page beside stays where it was drawn until the pages are laid out again", () => {
    const own = page.querySelectorAll;
    page.querySelectorAll = () => [0, 240].map((left) => ({ getBoundingClientRect: () => ({ left, top: 0, right: left + 220, bottom: 800, width: 220, height: 800 }) }));
    const first = () => layer.drawn[0].d;
    try {
        state.frames = [{ ...frame, right: 210, lineRight: 210 }];
        state.byTick = new Map([[0, state.frames[0]]]);
        const mark = anchor({ points: line(70), tool: "pen", colour: "graphite" });
        draw({ marks: [mark] });
        const drawn = first();
        draw({ marks: [mark] });
        assert.equal(first(), drawn, "it does not jump as the stylus lifts, nor when it is drawn again");
        state.frames = [...state.frames];
        draw({ marks: [mark] });
        assert.notEqual(first(), drawn, "laid out again, it is inside its page");
    } finally {
        page.querySelectorAll = own;
        state.frames = [frame];
        state.byTick = new Map([[0, frame]]);
    }
});
