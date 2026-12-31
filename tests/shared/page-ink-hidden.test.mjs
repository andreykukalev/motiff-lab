// The player's ink on notes that are not the written ones (v1.10, «Другая тональность»; ipad-page/page-ink-hidden.ts):
// on a guitar version and on the piece in another key the pen's strokes are hidden, not deleted. Run in Node on the
// compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";

test("the page is told the ink hidden and shown again", async () => {
    const attributes = new Set();
    globalThis.document = { body: { toggleAttribute: (name, on) => (on ? attributes.add(name) : attributes.delete(name)) } };
    const { inkHidden } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-ink-hidden.js");
    inkHidden({ on: true });
    assert.ok(attributes.has("data-ink-hidden"));
    inkHidden({ on: false });
    assert.ok(!attributes.has("data-ink-hidden"));
    delete globalThis.document;
});

test("what goes with it: the strokes, the shaded bars, the margin notes' signs and the open one's frame (KEY-05)", async () => {
    const css = await readFile(new URL("../../src/ipad/App/Web/score.css", import.meta.url), "utf8");
    const hidden = css.split("\n").filter((rule) => /^body:is\([^)]*\[data-ink-hidden\]/.test(rule) && rule.includes("display: none")).join("\n");
    for (const sign of ["#ink", ".ink", ".hl", "button.marker", ".note-frame"]) assert.ok(hidden.includes(sign), sign);
});
