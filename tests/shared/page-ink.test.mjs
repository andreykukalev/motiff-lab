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
