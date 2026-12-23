// Tests for concert mode on the iPad's score page (decision record 0036 section 4, the spec score-reading section 5,
// v1.7 e-7): only the pages and the player's marks show. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

test("the page is told concert mode on and off", async () => {
    const attributes = new Set();
    const asked = [];
    globalThis.document = {
        body: { toggleAttribute: (name, on) => (on ? attributes.add(name) : attributes.delete(name)), hasAttribute: (name) => attributes.has(name) },
        querySelectorAll: (selector) => { asked.push(selector); return []; }, fonts: { status: "loaded" },
    };
    const { concert } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-concert.js");
    concert({ on: false });
    assert.deepEqual(asked, [], "told off while it is off, it draws nothing again");
    concert({ on: true });
    assert.ok(attributes.has("data-concert"));
    assert.deepEqual(asked, []);
    concert({ on: false });
    assert.ok(asked.some((selector) => selector.includes(".phrase-sign")), "the signs are placed again: hidden, they had no width to be placed by");
    assert.ok(!attributes.has("data-concert"));
    delete globalThis.document;
});

test("the pencil's boundary tool takes no tap in concert mode", async () => {
    const attributes = new Set();
    const posted = [];
    globalThis.document = {
        body: { toggleAttribute: (name, on) => (on ? attributes.add(name) : attributes.delete(name)), hasAttribute: (name) => attributes.has(name) },
        querySelectorAll: () => [],
        fonts: { status: "loaded" },
    };
    globalThis.window = { webkit: { messageHandlers: { score: { postMessage: (message) => posted.push(message) } } } };
    try {
        const { concert } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-concert.js");
        const { phraseMarks } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-phrases.js");
        const { phraseToolOn } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-phrase-state.js");
        const { phraseToolTap } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-phrase-tool.js");
        phraseMarks({ phrases: [], tool: true });
        assert.equal(phraseToolOn(), true);
        assert.equal(phraseToolTap({}, null, undefined), true, "the tool on: the tap is its own");
        concert({ on: true });
        assert.equal(phraseToolOn(), false, "the boundaries are not shown, so the place layer is not held back for them");
        assert.equal(phraseToolTap({}, null, undefined), false, "the tap is the page's: an edge tap still turns the page");
        concert({ on: false });
        assert.equal(phraseToolTap({}, null, undefined), true);
        assert.deepEqual(posted, [], "no boundary was asked for");
        phraseMarks({ phrases: [] });
    } finally {
        delete globalThis.document;
        delete globalThis.window;
    }
});
