// Tests for concert mode on the iPad's score page (decision record 0036 section 4, the spec score-reading section 5,
// v1.7 e-7): only the pages and the player's marks show. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

test("the page is told concert mode on and off", async () => {
    const attributes = new Set();
    globalThis.document = { body: { toggleAttribute: (name, on) => (on ? attributes.add(name) : attributes.delete(name)) } };
    const { concert } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-concert.js");
    concert({ on: true });
    assert.ok(attributes.has("data-concert"));
    concert({ on: false });
    assert.ok(!attributes.has("data-concert"));
    delete globalThis.document;
});
