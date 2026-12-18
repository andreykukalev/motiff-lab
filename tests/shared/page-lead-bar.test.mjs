// The bar before the place while «Такт до места» sounds it (kit «Курсор звука, место и что звучит», 17.12, C-04;
// ipad-page/page-lead-bar.ts): drawn over its bar on each system from what the app's session sends with the playheads,
// with its words under it, taken away with it, and never in focus. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

/** The few parts of the DOM the module uses: the body's children, made and removed. */
function fakeBody() {
    const children = [];
    const element = () => {
        const made = { className: "", style: {}, textContent: "", setAttribute() {}, remove: () => children.splice(children.indexOf(made), 1) };
        return made;
    };
    return {
        children,
        document: {
            createElement: element,
            body: { append: (child) => children.push(child) },
            querySelectorAll: () => children.filter((child) => child.className === "lead-bar" || child.className === "lead-bar-label"),
        },
    };
}

test("the bar before the place is drawn over each system it touches, its words under its start, and goes with it", async () => {
    const { children, document } = fakeBody();
    globalThis.document = document;
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { drawLeadBar } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-lead-bar.js");
        const asked = [];
        state.geometry = {
            band: (start, end) => {
                asked.push([start, end]);
                return [{ left: 600, right: 700, top: 90, bottom: 210, system: 0 }];
            },
        };
        state.heads = { selection: { start: 1440, end: 3360 }, loop: true, lead: { start: 1440, end: 1920, label: "такт до места" } };
        drawLeadBar();
        assert.deepEqual(asked, [[1440, 1920]], "the bar before, never the place");
        const bar = children.find((child) => child.className === "lead-bar");
        assert.deepEqual([bar.style.left, bar.style.top, bar.style.width, bar.style.height], ["600px", "90px", "100px", "120px"]);
        const label = children.find((child) => child.className === "lead-bar-label");
        assert.equal(label.textContent, "такт до места");
        assert.deepEqual([label.style.left, label.style.top], ["600px", "210px"], "under the bar's start");

        drawLeadBar();
        assert.equal(children.length, 2, "drawn again, not twice");

        state.focus = true;
        drawLeadBar();
        assert.equal(children.length, 0, "none in focus");
        state.focus = false;

        state.heads = { selection: { start: 1920, end: 3360 }, loop: true, lead: null };
        drawLeadBar();
        assert.equal(children.length, 0, "«Такт до места» off: it goes");
    } finally {
        delete globalThis.document;
    }
});
