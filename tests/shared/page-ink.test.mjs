// The eraser on the iPad's score page (canvas ST-16; #1398; Scripts/score/ipad-page/page-ink.ts): what is under it goes as it
// moves, and nothing but the marks is met. In Node on the compiled modules, over the stand-in for
// the page:   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { Element, module, page } from "./page-stand-in.mjs";

const { anchor, draw, pagesInk, rub, rubEnd, strokeShown } = await module("page-ink");
const { state } = await module("page-state");

/** A drawn element with what it holds: the marks' layer, the highlighter's group in it and the marks' paths. */
class Drawn extends Element {
    constructor(name) {
        super();
        Object.assign(this, { name, held: [], within: null });
    }
    setAttribute(name, value) {
        this[name] = value;
    }
    append(...added) {
        added.forEach((one) => one.remove());
        added.forEach((one) => { one.within = this; });
        this.held.push(...added);
    }
    replaceChildren(...added) {
        [...this.held].forEach((one) => one.remove());
        this.append(...added);
    }
    remove() {
        if (this.within !== null) {
            this.within.held = this.within.held.filter((one) => one !== this);
            this.within = null;
        }
    }
    get isConnected() {
        return this === layer || (this.within?.isConnected ?? false);
    }
    querySelector() {
        return this.held.find((one) => one.name === "g") ?? null;
    }
    querySelectorAll() {
        return this.held.flatMap((one) => (one.name === "path" ? [one] : one.querySelectorAll()));
    }
}
const layer = new Drawn("svg");
page.getElementById = () => layer;
page.createElementNS = (_, name) => new Drawn(name);
const paths = () => layer.querySelectorAll();
const shown = () => paths().map((path) => path.dataset.id);

const frame = { tick: 0, page: 1, left: 0, right: 400, top: 50, bottom: 90, staffTop: 50, staffBottom: 90, space: 10, lineLeft: 0, lineRight: 400 };
state.frames = [frame];
state.byTick = new Map([[0, frame]]);
const line = (y) => Array.from({ length: 11 }, (_, i) => ({ x: 100 + i * 20, y, pressure: 0.5 }));

test("the eraser takes what is under it as it moves and leaves the rest, drawn as it was; a press is one step", () => {
    const marks = [anchor({ points: line(70), tool: "pen", colour: "graphite" }), anchor({ points: line(200), tool: "highlighter", colour: "amber" })];
    const [near, far] = marks.map((mark) => mark.id);
    draw({ marks });
    assert.deepEqual(shown().sort(), [near, far].sort());
    const kept = paths().find((path) => path.dataset.id === far);
    assert.equal(rub({ points: [{ x: 200, y: 60 }, { x: 200, y: 80 }], reach: 11 }), 3, "its two ends, at once");
    assert.equal(shown().includes(near), false);
    assert.equal(paths().length, 3);
    assert.equal(rub({ points: [{ x: 200, y: 100 }], reach: 11 }), 3, "nothing more under it on the way");
    assert.ok(paths().includes(kept), "a mark it did not meet is not drawn again");
    assert.equal(rub({ points: [{ x: 200, y: 210 }], reach: 11 }), 4, "the marker's too");
    assert.equal(layer.querySelector().held.length, 2, "in the marker's own layer");
    const seen = shown();
    const { removed, added } = rubEnd();
    assert.deepEqual(removed, marks, "whole, for «назад»");
    assert.equal(added.length, 4);
    assert.deepEqual(shown(), seen, "as it lifts nothing changes");
    draw({ marks: added });
    assert.deepEqual(shown().sort(), seen.sort(), "nor with music-core's answer");
    assert.deepEqual(rubEnd(), { removed: [], added: [] }, "a press over nothing");
});

test("the eraser held still, or trembling, takes nothing more, and what is left of the line does not slide", () => {
    // A bar whose width no thousandth of it falls on a point.
    const odd = { ...frame, right: 331.7, lineRight: 331.7 };
    state.frames = [odd];
    state.byTick = new Map([[0, odd]]);
    draw({ marks: [anchor({ points: line(70), tool: "pen", colour: "graphite" })] });
    const at = (tremor) => ({ points: [{ x: 187.3 + tremor, y: 70 }], reach: 11 });
    assert.equal(rub(at(0)), 2);
    const left = paths();
    for (let i = 0; i < 40; i++) {
        rub(at(0));
    }
    assert.deepEqual(paths(), left, "held still it cuts once");
    const end = (path) => Math.max(...path.d.match(/-?[\d.]+/g).map(Number));
    const far = Math.max(...left.map(end));
    for (let i = 0; i < 40; i++) {
        rub(at(i % 2 === 0 ? 0.3 : -0.3));
    }
    assert.equal(Math.max(...paths().map(end)), far, "its far end stands");
    rubEnd();
    state.frames = [frame];
    state.byTick = new Map([[0, frame]]);
});

test("the eraser takes as much as its ring shows, near and far", () => {
    const gap = (reach) => {
        draw({ marks: [anchor({ points: line(70), tool: "pen", colour: "graphite" })] });
        rub({ points: [{ x: 200, y: 40 }, { x: 200, y: 100 }], reach });
        const [left, right] = rubEnd().added.map((mark) => mark.points.length === 0 ? null : mark);
        return (right.u - left.u) * 400 - left.points.at(-3) * frame.space;
    };
    assert.ok(Math.abs(gap(11) - 23.6) < 0.5, `22 and the line's own round ends: ${gap(11)}`);
    assert.ok(Math.abs(gap(5.5) - 12.6) < 0.5, `the page twice as large: ${gap(5.5)}`);
});

test("the marks of a page are those at its bars, and no other page's (#1135)", () => {
    const next = { ...frame, tick: 1920, top: 250, bottom: 290, staffTop: 250, staffBottom: 290 };
    const own = { frames: state.frames, byTick: state.byTick, geometry: state.geometry };
    state.geometry = { bars: [{ tick: 0, page: 1 }, { tick: 1920, page: 2 }] };
    state.frames = [frame, next];
    state.byTick = new Map([[0, frame], [1920, next]]);
    try {
        const marks = [anchor({ points: line(70), tool: "pen", colour: "graphite" }), anchor({ points: line(270), tool: "highlighter", colour: "amber" })];
        assert.deepEqual(marks.map((mark) => mark.bar), [0, 1920]);
        draw({ marks });
        const on = (first, last) => pagesInk({ first, last }).marks.map((mark) => mark.id);
        assert.deepEqual(on(1, 1), [marks[0].id]);
        assert.deepEqual(on(2, 2), [marks[1].id]);
        assert.deepEqual(on(1, 2), marks.map((mark) => mark.id), "two pages side by side");
        assert.deepEqual(on(3, 3), []);
    } finally {
        Object.assign(state, own);
        draw({ marks: [] });
    }
});

test("a stroke kept is told to be seen once it is in the page's picture, or a moment later where there is none", async () => {
    const mark = anchor({ points: line(70), tool: "pen", colour: "graphite" });
    draw({ marks: [mark] });
    let told = null;
    const looks = globalThis.getComputedStyle, own = page.querySelectorAll;
    page.querySelectorAll = paths;
    globalThis.getComputedStyle = () => ({ visibility: "visible" });
    try {
        const answer = strokeShown({ id: mark.id }).then((shows) => { told = shows; });
        await Promise.resolve();
        assert.equal(told, null, "not before");
        await answer;
        assert.equal(told, true);
        assert.equal(await strokeShown({ id: "gone" }), false);
    } finally {
        globalThis.getComputedStyle = looks;
        page.querySelectorAll = own;
    }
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
        const across = paths()[drawn].d.match(/-?[\d.]+ -?[\d.]+/g).map((pair) => Number(pair.split(" ")[0]));
        return [Math.min(...across), Math.max(...across)];
    };
    try {
        lay(frame);
        const written = reach();
        lay(narrow);
        const [left, right] = reach();
        assert.ok(right <= 232 && left >= 0, `inside the page: ${left} to ${right}`);
        assert.equal(rub({ points: [{ x: 60, y: 60 }, { x: 60, y: 80 }], reach: 11 }), 2, "met where it is shown");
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
        const drawn = paths()[0].d;
        lay();
        draw({ marks: [mark] });
        assert.equal(paths()[0].d, drawn);
    } finally {
        page.querySelectorAll = own;
        state.frames = [frame];
        state.byTick = new Map([[0, frame]]);
    }
});

test("a stroke drawn over onto the page beside stays where it was drawn until the pages are laid out again", () => {
    const own = page.querySelectorAll;
    page.querySelectorAll = () => [0, 240].map((left) => ({ getBoundingClientRect: () => ({ left, top: 0, right: left + 220, bottom: 800, width: 220, height: 800 }) }));
    const first = () => paths()[0].d;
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
