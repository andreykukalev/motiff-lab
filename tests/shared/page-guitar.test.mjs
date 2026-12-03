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
    assert.deepEqual(hidden, ["#ink", "#ahead .ink", "button.marker", "div.hl"]);
    assert.match(css, /\.page g\.harm\.inferred[^{]*\{ fill: var\(--ink-2\); color: var\(--ink-2\); font-style: italic; \}/);
});
