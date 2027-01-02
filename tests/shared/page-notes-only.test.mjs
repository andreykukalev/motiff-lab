// Tests for the eye of the top bar on the iPad's score page (canvas NT-10…NT-12; #1445): closed, only the notes, the handwriting and the
// musician's own digits show, by style alone. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { afterEach, beforeEach, test } from "node:test";

let attributes;
let asked;
let posted;

beforeEach(() => {
    [attributes, asked, posted] = [new Set(), [], []];
    globalThis.document = {
        body: { toggleAttribute: (name, on) => (on ? attributes.add(name) : attributes.delete(name)), hasAttribute: (name) => attributes.has(name) },
        querySelectorAll: (selector) => { asked.push(selector); return []; }, fonts: { status: "loaded" },
    };
    globalThis.window = { webkit: { messageHandlers: { score: { postMessage: (message) => posted.push(message) } } } };
});

afterEach(() => {
    delete globalThis.document;
    delete globalThis.window;
});

const module = () => import("../../src/shared/wwwroot/js/score/ipad-page/page-notes-only.js");

test("the eye closes by a mark on the body, and its signs are placed again as it opens", async () => {
    const { eyeClosed, notesOnly } = await module();
    notesOnly({ on: true });
    assert.ok(eyeClosed());
    assert.deepEqual([...attributes], ["data-notes-only"]);
    assert.deepEqual(asked, [], "nothing is drawn or laid out");
    notesOnly({ on: false });
    assert.ok(!eyeClosed());
    assert.ok(asked.some((selector) => selector.includes(".phrase-sign")), "hidden, they had no width to be placed by");
});

test("a gesture that chooses a place opens the eye, and says so once", async () => {
    const { eyeClosed, notesOnly, openEyeForGesture } = await module();
    openEyeForGesture();
    assert.deepEqual(posted, [], "it is open");
    notesOnly({ on: true });
    openEyeForGesture();
    openEyeForGesture();
    assert.ok(!eyeClosed());
    assert.deepEqual(posted, [{ eyeOpened: true }]);
});

test("the handwriting, the shading, the musician's digits and hidden notes stay as they are", () => {
    const css = readFileSync(new URL("../../src/ipad/App/Web/score.css", import.meta.url), "utf8");
    const hidden = css.match(/body:is\(\[data-concert\], \[data-notes-only\]\) :is\(([^)]*)\) \{ display: none; \}/)[1].split(", ");
    for (const mark of [".sel-band", ".asked-band", ".ph-black", ".phrase-sign", "button.phrase-boundary", ".label-sign", ".head-mark.suggested", ".head-mark.name", ".work-trace", ".ring"]) {
        assert.ok(hidden.includes(mark), mark);
    }
    for (const own of [".ink", ".hl", ".head-mark", ".head-mark.own"]) {
        assert.ok(!hidden.includes(own), own);
    }
    assert.doesNotMatch(css, /\[data-notes-only\] \.hl/, "the musician's shading stays (NT-10)");
});
