// Piano fingering on the iPad's score page (version 1.10, ADR 0039; ipad-page/page-fingering.ts, page-taps.ts, page-marks.ts
// `layers`): a digit tapped names its note, a notehead only while Swift asks for them, the digits where the suggestion's
// ways differ are marked, and Web/score.css draws the player's digits graphite and a suggestion's plum, the layer hiding
// only the player's. Run in Node on the compiled modules and on Web/score.css:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const css = readFileSync(new URL("../../src/ipad/App/Web/score.css", import.meta.url), "utf8");

/** The page's modules build their layers as they load: a document that takes anything and gives nothing back. */
const anything = new Proxy(function () {}, {
    get: (_, key) => (key === Symbol.iterator ? function* () {} : key === Symbol.toPrimitive ? () => 0 : anything),
    apply: () => anything,
    set: () => true,
});
globalThis.document ??= anything;
globalThis.window ??= anything;
globalThis.CSS ??= { escape: (id) => id };

const page = () => import("../../src/shared/wwwroot/js/score/ipad-page/page-fingering.js");

/** A target whose nearest ancestor matching a selector is `found` for the selectors that name `part`. */
const target = (found, part) => ({ closest: (selector) => (selector.includes(part) ? found : null) });

/** An engraved element with an id that keeps its classes. */
const engraved = (id) => {
    const names = new Set();
    return { id, names, classList: { toggle: (name, on) => (on ? names.add(name) : names.delete(name)) } };
};

test("a tap on a digit names the note it fingers, by the digit's id", async () => {
    const { fingerAt } = await page();
    const digit = { id: "fing-n_0003" };
    assert.deepEqual(fingerAt(target(digit, "g.fing")), { id: "n_0003", element: digit });
    assert.equal(fingerAt(target(null, "g.fing")), null);
    assert.equal(fingerAt(null), null);
});

test("a guitar version's digit names no note: the app's left-hand fingers take no pad (E-fingering-16)", async () => {
    const { fingerAt } = await page();
    const digit = { id: "fing-tab-n_0004" };
    const onGuitar = { closest: (selector) => (selector === "body[data-guitar]" ? {} : selector.includes("g.fing") ? digit : null) };
    assert.equal(fingerAt(onGuitar), null, "a tap there is a tap on the music");
    assert.deepEqual(fingerAt(target(digit, "g.fing")), { id: "tab-n_0004", element: digit }, "off the guitar view the digit is a mark");
});

test("a notehead names its note only while Swift asks for them, a tied note's later piece the note, never a tablature's", async () => {
    const { fingerNoteAt, fingering } = await page();
    const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
    const head = { id: "n_0004" };
    globalThis.document = { querySelectorAll: () => [] };
    state.timeline = { spans: [{ id: "n_0004", onset: 0, end: 480 }, { id: "draft-3", onset: 480, end: 960 }], rests: [] };
    fingering({ notes: false });
    assert.equal(fingerNoteAt(target(head, "g.note")), null, "no suggestion open, no Pen: a tap on a note is a tap on the music");
    fingering({ notes: true });
    assert.deepEqual(fingerNoteAt(target(head, "g.note")), { id: "n_0004", element: head });
    assert.equal(fingerNoteAt(target({ id: "n_0004-2" }, "g.note"))?.id, "n_0004");
    assert.equal(fingerNoteAt(target({ id: "draft-3" }, "g.note"))?.id, "draft-3", "a draft's note is itself, not «draft»");
    assert.equal(fingerNoteAt(target({ id: "tab-n_0004" }, "g.note")), null);
    fingering({ notes: false });
    state.timeline = null;
});

test("the digits of the notes the ways finger differently are marked, every other loses the mark", async () => {
    const { markDiffer, DIFFER } = await page();
    const digits = [engraved("fing-n_1"), engraved("fing-n_2")];
    digits[1].names.add(DIFFER);
    markDiffer({ querySelectorAll: (selector) => (selector === "#pages g.fing" ? digits : []) }, ["n_1"]);
    assert.deepEqual(digits.map((digit) => digit.names.has(DIFFER)), [true, false]);
});

test("the player's digits are graphite and a suggestion's plum; the layer hides the player's alone", () => {
    assert.match(css, /\.page g\.fing \{ fill: var\(--ink-graphite\); color: var\(--ink-graphite\); \}/);
    // Plum on the page, the paper's (E-marks-1).
    assert.match(css, /\.page g\.fing\.suggested \{ fill: var\(--paper-plum\); color: var\(--paper-plum\); \}/);
    assert.match(css, /body\.hide-fingering \.page g\.fing:not\(\.suggested\)[^{]*\{ display: none; \}/);
});

test("the layer «Аппликатура» is one of the page's layers", async () => {
    globalThis.document = anything;
    const { layers } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-marks.js");
    const toggled = [];
    globalThis.document = {
        body: { classList: { toggle: (name, on) => toggled.push([name, on]) } },
        documentElement: { toggleAttribute: () => {}, setAttribute: () => {} },
        querySelectorAll: () => [],
    };
    assert.deepEqual(layers({ hidden: ["fingering"] }), ["fingering"]);
    assert.deepEqual(toggled.find(([name]) => name === "hide-fingering"), ["hide-fingering", true]);
});
