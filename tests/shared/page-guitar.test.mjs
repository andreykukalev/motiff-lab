// The guitar view on the iPad's score page (version 1.9, и-1, ADR 0038; ipad-page/page-guitar.ts, page-marks.ts `tint`):
// a tablature's note is the piece's note (`pieceNoteId`), the notes the player picked are tinted on the tablature too, and
// score.css hides the player's marks on the piano's notes and greys the chord names the engine found. Run in Node on the
// compiled modules and on Web/score.css:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const css = readFileSync(new URL("../../src/ipad/App/Web/score.css", import.meta.url), "utf8");

/** An element that keeps its classes. */
const element = () => {
    const names = new Set();
    return { names, classList: { add: (name) => names.add(name), remove: (name) => names.delete(name) } };
};

test("a note picked is tinted on the staff and on the tablature, not another one", async () => {
    // The page's modules build their layers as they load: a document that takes anything, iterates as empty and gives
    // nothing back, so `tint` can be loaded alone.
    const anything = new Proxy(function () {}, {
        get: (_, key) => (key === Symbol.iterator ? function* () {} : key === Symbol.toPrimitive ? () => 0 : anything),
        apply: () => anything,
        set: () => true,
    });
    globalThis.document ??= anything;
    globalThis.window ??= anything;
    globalThis.CSS ??= { escape: (id) => id };
    const { tint } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-marks.js");
    const engraved = { "#n_1": element(), "#tab-n_1": element(), "#tab-c_n_1": element(), "#n_2": element(), "#tab-n_2": element() };
    const root = { querySelectorAll: () => [], querySelector: (selector) => engraved[selector] ?? null };
    const timeline = { spans: Object.keys(engraved).map((selector) => ({ id: selector.slice(1) })) };
    tint(root, timeline, new Set(["n_1"]), "sel-picked");
    assert.deepEqual(Object.entries(engraved).filter(([, note]) => note.names.has("sel-picked")).map(([selector]) => selector), ["#n_1", "#tab-n_1"]);
});

test("a tablature's note is the piece's note, a group of the tablature none", async () => {
    const { pieceNoteId } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-guitar.js");
    assert.equal(pieceNoteId("tab-n_0003"), "n_0003");
    assert.equal(pieceNoteId("n_0003"), "n_0003");
    assert.equal(pieceNoteId("tab-c_n_0003"), null);
});

test("the guitar view hides the marks written on the piano's notes and greys the chord names the engine found", () => {
    const hidden = css.match(/body\[data-guitar\] :is\(([^)]*)\) \{ display: none; \}/)?.[1].split(",").map((selector) => selector.trim());
    assert.deepEqual(hidden, ["button.marker", "div.hl"], "the pen's strokes are hidden by the one rule for notes not written (page-ink inkHidden)");
    // Grey on the page, the paper's (E-marks-1).
    assert.match(css, /\.page g\.harm\.inferred[^{]*\{ fill: var\(--paper-ink-2\); color: var\(--paper-ink-2\); font-style: italic; \}/);
});

test("an engraved note stands for the piece's note: itself, a tied note's later piece, the tablature's, never a group (и-3)", async () => {
    const { standsFor } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-guitar.js");
    const ids = new Set(["n_1"]);
    assert.deepEqual(["n_1", "n_1-2", "tab-n_1", "tab-c_n_1", "n_2", "tab-n_2"].filter((id) => standsFor(id, ids)), ["n_1", "n_1-2", "tab-n_1"]);
});

test("a tap finds the tablature's note it landed on, a group's none, and the chord name by its place (и-3)", async () => {
    const { tabNoteAt, chordNameAt } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-guitar.js");
    /** A target whose nearest ancestor matching a selector is `found` for the selectors that name it. */
    const target = (found, selectorPart) => ({ closest: (selector) => (selector.includes(selectorPart) ? found : null) });
    const tabNote = { id: "tab-n_0003" };
    assert.deepEqual(tabNoteAt(target(tabNote, 'g.note[id^="tab-"]')), { id: "n_0003", element: tabNote });
    assert.equal(tabNoteAt(target({ id: "tab-c_n_0003" }, 'g.note[id^="tab-"]')), null, "a group of the tablature names no note");
    assert.equal(tabNoteAt(target(null, "g.note")), null, "a staff note or the white between: no tablature note");
    assert.equal(tabNoteAt(null), null);
    const name = { getAttribute: (key) => (key === "data-chord" ? "4" : null) };
    assert.deepEqual(chordNameAt(target(name, "g.harm[data-chord]")), { index: 4, element: name });
    assert.equal(chordNameAt(target(null, "g.harm")), null, "a name not counted (the pages do not hold every chord) is no tap");
});

test("a guitar fact's places ring the note on the staff and on the tablature, not a group (и-3)", async () => {
    // Engraved notes with no box on screen: the ring's class is what is looked at, not the boxes drawn round them.
    const engraved = () => ({ ...element(), closest: () => null, querySelector: () => null, getBoundingClientRect: () => ({ width: 0 }) });
    const elements = new Map(["n_1", "tab-n_1", "tab-c_n_1", "n_2"].map((id) => [id, engraved()]));
    const saved = globalThis.document;
    globalThis.document = {
        getElementById: (id) => elements.get(id) ?? null,
        querySelector: () => null,
        querySelectorAll: () => [],
    };
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { highlight } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-rings.js");
        state.timeline = { spans: [...elements.keys()].map((id) => ({ id, onset: 0, end: 240 })), rests: [] };
        assert.equal(highlight({ places: [{ onset: 0, end: 240, noteIds: ["n_1"] }], scroll: false }), 2);
        assert.deepEqual([...elements].filter(([, note]) => note.names.has("highlight")).map(([id]) => id), ["n_1", "tab-n_1"]);
    } finally {
        globalThis.document = saved;
    }
});

test("in a guitar draft the notes the player moved are plum on the staff and on the tablature, the rest not (и-4)", async () => {
    const { markMoved, MOVED } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-guitar.js");
    const note = (id) => {
        const names = new Set([MOVED]);
        return { id, names, classList: { toggle: (name, on) => (on ? names.add(name) : names.delete(name)) } };
    };
    const notes = [note("v_1.n_1"), note("tab-v_1.n_1"), note("tab-c_v_1.n_1"), note("v_1.n_2"), note("tab-v_1.n_2")];
    const root = { querySelectorAll: () => notes };
    markMoved(root, ["v_1.n_1"]);
    assert.deepEqual(notes.filter((each) => each.names.has(MOVED)).map((each) => each.id), ["v_1.n_1", "tab-v_1.n_1"]);
    markMoved(root, []);
    assert.deepEqual(notes.filter((each) => each.names.has(MOVED)), [], "none moved, none plum");
    assert.match(css, /g\.note\.guitar-moved\s*\{[^}]*var\(--paper-plum\)/);
});
