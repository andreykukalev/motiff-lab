// Piano fingering on the iPad's score page (ADR 0039 with its note of 22 Dec 2026, 2.0 stage 3;
// ipad-page/page-fingering.ts, page-head-marks.ts, page-marks.ts `layers`): the digits are a layer over the notes, the
// musician's own and a suggestion's apart, and a notehead names its note, from half a touch target round it, only while
// Swift asks for them. Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";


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

/** The score's geometry with the noteheads `notes`, each 10 wide and 8 high at its left top corner, in one bar of one staff. */
const geometryOf = (notes) => {
    const heads = notes.map(([id, left, top]) => ({ id, bar: 0, staff: 1, left, top, right: left + 10, bottom: top + 8, cx: left + 5, cy: top + 4, room: 100 }));
    const bar = { id: "bar-1", system: 0, page: 1, left: 0, right: 800, top: 100, bottom: 140, staves: [{ n: 1, top: 100, bottom: 140, space: 10 }] };
    return { notes: heads, bars: [bar], note: (id) => heads.find((head) => head.id === id) };
};

/** A document that keeps the marks appended to its body, and finds an engraved element by its id. */
const pageWith = (touch = "44px") => {
    const marks = [];
    const own = (mark) => mark.className === "head-mark own";
    // The marks as the page asks for them: its musician's digits, the app's, both, and the ring; nothing else is on it.
    const found = (selector) => marks.filter((mark) => (mark.className === "head-pick" ? selector.includes(".head-pick")
        : selector.includes(":is(.own, .suggested)") ? true : selector.includes(".head-mark:not(.own)") ? !own(mark) : selector.includes(".head-mark.own") && own(mark)));
    const element = () => {
        const own = { style: { setProperty: (name, value) => (own.style[name] = value) }, dataset: {}, attributes: new Set(), setAttribute: () => {}, toggleAttribute: (name, on) => on && own.attributes.add(name), getBoundingClientRect: () => ({ left: 0, right: 10, top: 0, bottom: 20, width: 10, height: 20 }), getClientRects: () => [0], remove: () => marks.splice(marks.indexOf(own), 1) };
        return own;
    };
    globalThis.document = {
        createElement: element,
        body: { append: (mark) => marks.push(mark) },
        documentElement: {},
        querySelector: (selector) => found(selector)[0] ?? null,
        querySelectorAll: found,
        fonts: { status: "loaded" },
        getElementById: (id) => ({ id }),
    };
    const tokens = { "--h-touch": touch, "--polka-measure-hand-digit-beside": "14px", "--polka-measure-hand-digit-room": "24px", "--polka-measure-hand-digit-clear": "6px" };
    globalThis.getComputedStyle = () => ({ getPropertyValue: (name) => tokens[name] ?? "" });
    return marks;
};

test("a notehead names its note only while Swift asks for them, a tied note's later piece the note, never a tablature's", async () => {
    const { fingerNoteAt, fingering } = await page();
    const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
    pageWith();
    state.timeline = { spans: [{ id: "n_0004", onset: 0, end: 480 }, { id: "draft-3", onset: 480, end: 960 }], rests: [] };
    state.geometry = geometryOf([["n_0004", 100, 100], ["n_0004-2", 300, 100], ["draft-3", 500, 100], ["tab-n_0004", 700, 100]]);
    fingering({ notes: false });
    assert.equal(fingerNoteAt(105, 104), null, "no tool on, no fingers' panel: a tap on a note is a tap on the music");
    fingering({ notes: true });
    assert.deepEqual(fingerNoteAt(105, 104), { id: "n_0004", element: { id: "n_0004" } });
    assert.equal(fingerNoteAt(305, 104)?.id, "n_0004");
    assert.equal(fingerNoteAt(505, 104)?.id, "draft-3", "a draft's note is itself, not «draft»");
    assert.equal(fingerNoteAt(705, 104), null);
    fingering({ notes: false });
    state.timeline = null;
    state.geometry = null;
});

test("a tap beside a notehead means it from half a touch target away, the nearest of two, and no farther", async () => {
    const { fingerNoteAt, fingering } = await page();
    const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
    pageWith("44px");
    state.geometry = geometryOf([["n_1", 100, 100], ["n_2", 130, 100]]);
    fingering({ notes: true });
    assert.equal(fingerNoteAt(105, 84)?.id, "n_1", "20 px above the head's middle");
    assert.equal(fingerNoteAt(122, 104)?.id, "n_2", "between two heads: the nearer");
    assert.equal(fingerNoteAt(105, 130), null, "26 px away: the music");
    fingering({ notes: false });
    state.geometry = null;
});

test("with the fingers' panel open a digit that takes a tap names its note, a notehead nearer than it stays the music's", async () => {
    const { fingerNoteAt, fingering } = await page();
    const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
    const marks = pageWith("44px");
    state.timeline = { spans: [{ id: "n_1", onset: 0, end: 480 }, { id: "n_2", onset: 480, end: 960 }], rests: [] };
    state.geometry = geometryOf([["n_1", 100, 110], ["n_2", 200, 120]]);
    fingering({ notes: false, digits: ["n_1"], suggested: [{ id: "n_1", text: "1" }, { id: "n_2", text: "3" }] });
    // Where the digits lie: over their notes.
    marks.forEach((mark, index) => (mark.getBoundingClientRect = () => ({ left: 100 + (100 * index), right: 110 + (100 * index), top: 70, bottom: 84, width: 10, height: 14 })));
    assert.deepEqual(fingerNoteAt(105, 60), { id: "n_1", element: { id: "n_1" } }, "17 px over the digit's middle");
    assert.equal(fingerNoteAt(105, 108), null, "nearer the notehead: the music's");
    assert.equal(fingerNoteAt(205, 77), null, "a digit that takes none");
    assert.equal(fingerNoteAt(150, 77), null, "far from every digit");
    fingering({ notes: false });
    assert.equal(fingerNoteAt(105, 77), null, "the panel closed");
    state.timeline = null;
    state.geometry = null;
});

test("the digits are drawn over the notes: the musician's own and the suggested apart, the picked head ringed", async () => {
    const { fingering } = await page();
    const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
    const marks = pageWith();
    state.timeline = { spans: [{ id: "n_1", onset: 0, end: 480 }, { id: "n_2", onset: 480, end: 960 }], rests: [] };
    state.geometry = geometryOf([["n_1", 100, 110], ["n_2", 200, 120]]);
    fingering({ notes: true, own: [{ id: "n_1", text: "1" }], suggested: [{ id: "n_2", text: "3" }, { id: "n_9", text: "5" }], picked: "n_2" });
    const digits = marks.filter((mark) => mark.className.startsWith("head-mark"));
    assert.deepEqual(digits.map((mark) => [mark.className, mark.textContent, mark.dataset.note]),
        [["head-mark own", "1", "n_1"], ["head-mark suggested", "3", "n_2"]], "a note not engraved now has no digit");
    assert.deepEqual([digits[0].style.left, digits[0].style.top], ["124px", "104px"], "the kit's 14 right of its notehead, level with it");
    assert.deepEqual([digits[1].style.left, digits[1].style.top], ["200px", "70px"], "the app's over its notehead, a staff space clear of the staff");
    const ring = marks.find((mark) => mark.className === "head-pick");
    assert.deepEqual([ring.style.left, ring.style.top, ring.style.width, ring.style.height], ["200px", "120px", "10px", "8px"]);
    fingering({ notes: false });
    assert.deepEqual(marks, [], "nothing told, nothing drawn");
    state.timeline = null;
    state.geometry = null;
});

test("the layer «Аппликатура» is one of the page's layers", async () => {
    globalThis.document = anything;
    const { layers } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-marks.js");
    const toggled = [];
    globalThis.document = {
        body: { classList: { toggle: (name, on) => toggled.push([name, on]), contains: () => false } },
        documentElement: { toggleAttribute: () => {}, setAttribute: () => {} },
        querySelector: () => null, querySelectorAll: () => [], fonts: { status: "loaded" },
    };
    assert.deepEqual(layers({ hidden: ["fingering"] }), ["fingering"]);
    assert.deepEqual(toggled.find(([name]) => name === "hide-fingering"), ["hide-fingering", true]);
});
