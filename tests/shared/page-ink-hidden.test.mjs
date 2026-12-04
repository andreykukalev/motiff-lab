// The player's ink on notes that are not the written ones (v1.10, «Другая тональность»; ipad-page/page-ink-hidden.ts):
// on a guitar version and on the piece in another key the pen's strokes are hidden, not deleted. Run in Node on the
// compiled module and on Web/score.css:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

const css = readFileSync(new URL("../../src/ipad/App/Web/score.css", import.meta.url), "utf8");

test("notes not written hide the pen's strokes, and only them: the colouring and the margin notes stay on another key", () => {
    const hidden = css.match(/body\[data-ink-hidden\] :is\(([^)]*)\) \{ display: none; \}/)?.[1].split(",").map((selector) => selector.trim());
    assert.deepEqual(hidden, ["#ink", "#ahead .ink"]);
});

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
