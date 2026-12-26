// The place left on the paper while the panels are away (kit rules, «Кнопка возврата (NE-06)»; canvas NE-08; ipad-page/page-way-back.ts):
// a corner at the foot of its start and one at the foot of its end, drawn again with the pages. How a touch of one goes to
// Swift: tests/pages/way-back.mjs. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

/** The few parts of the DOM the module uses: the body's corners, made and removed. */
function fakePage() {
    const children = [];
    const element = () => {
        const made = { style: {}, setAttribute: () => {}, remove: () => children.splice(children.indexOf(made), 1) };
        return made;
    };
    return { children, document: { createElement: element, body: { append: (...given) => children.push(...given) }, querySelectorAll: () => [...children] } };
}

test("the place left has a corner at the foot of its start and of its end, and they go with it", async () => {
    const { children, document } = fakePage();
    globalThis.document = document;
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { wayBack, drawWayBack } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-way-back.js");
        let lines = [{ left: 130, right: 700, top: 200, bottom: 300 }, { left: 100, right: 400, top: 500, bottom: 600 }];
        state.geometry = { band: (start, end) => (start === 1920 && end === 5760 ? lines : []) };

        assert.equal(wayBack({ start: 1920, end: 5760 }), true);
        const at = () => children.map(({ className, style }) => [className, style.left, style.top]);
        assert.deepEqual(at(), [["way-back start", "130px", "300px"], ["way-back end", "400px", "600px"]], "its first system's left, its last one's right");

        lines = [{ left: 50, right: 900, top: 200, bottom: 280 }];
        drawWayBack();
        assert.deepEqual(at(), [["way-back start", "50px", "280px"], ["way-back end", "900px", "280px"]], "laid out anew, drawn once");

        assert.equal(wayBack({ start: 9600, end: 9900 }), false, "not on the pages");
        assert.equal(children.length, 0);
        wayBack({ start: 1920, end: 5760 });
        assert.equal(wayBack(null), false);
        drawWayBack();
        assert.equal(children.length, 0, "nor drawn again");
        state.geometry = null;
        assert.equal(wayBack({ start: 1920, end: 5760 }), false, "no pages yet");
    } finally {
        delete globalThis.document;
    }
});
