// A system with everything engraved on it (issue #1228; ipad-page/page-whole-line.ts): the high panel in portrait
// leaves exactly this above it, so its top beams and the left hand's low ones are never cut. Run in Node on the compiled
// module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

const MEASURES = { "--polka-measure-phrase-number-above": "50px", "--polka-space-sm": "8px" };

test("a system is as high as everything engraved on it, not as its staves and noteheads", async () => {
    // On the screen, scrolled by 100: the system's group with its beams.
    const engraved = { top: 40, bottom: 260 };
    const groups = { "bar-1": { closest: (selector) => (selector === "g.system" ? { getBoundingClientRect: () => engraved } : null) } };
    Object.assign(globalThis, {
        document: { getElementById: (id) => groups[id] ?? null, documentElement: {} },
        window: { scrollY: 100 },
        getComputedStyle: () => ({ getPropertyValue: (name) => MEASURES[name] ?? "" }),
    });
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { wholeLine } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-whole-line.js");
        assert.equal(wholeLine({ line: 0 }), null, "no pages yet");
        const bar = (id) => ({ id, ink: { top: 195, bottom: 330 }, staves: [{ top: 200 }], top: 200, bottom: 320 });
        state.geometry = { bars: [bar("bar-1"), bar("bar-2")], systems: [{ bars: [0] }, { bars: [1] }], lineInkBottom: () => 330 };

        assert.deepEqual(wholeLine({ line: 0 }), { top: 140, bottom: 368 }, "its beams above and under, in the document, and a little under them");
        engraved.top = 90;
        assert.equal(wholeLine({ line: 0 }).top, 150, "the phrases' numbers stand over a system with nothing higher");
        assert.deepEqual(wholeLine({ line: 1 }), { top: 150, bottom: 338 }, "a system the page has not drawn: by its bars");
        assert.equal(wholeLine({ line: 2 }), null, "no such system");
        state.geometry = null;
    } finally {
        delete globalThis.document;
        delete globalThis.window;
        delete globalThis.getComputedStyle;
    }
});
