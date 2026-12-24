// The bar before the place while «Такт до места» sounds it (kit «Курсор звука, место и что звучит», 17.12, C-04;
// ipad-page/page-lead-bar.ts): drawn over its bar on each system from what the app's session sends with the playheads,
// with its words under it, below its lowest notes, taken away with it, and never in focus. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

const MEASURES = { "--polka-space-sm": "8px", "--polka-space-2xs": "2px" };

/** The system of the bar before: its low bass notes reach 12 under the bar's lower border. */
const system = {
    querySelectorAll: (selector) => selector.includes("g.note") ? [{ getBoundingClientRect: () => ({ left: 605, right: 690, top: 180, bottom: 222, width: 85, height: 42 }) }] : [],
};

/** The few parts of the DOM the module uses: the body's children, made and removed, and the system's notes. */
function fakeBody() {
    const children = [];
    const element = () => {
        const made = { className: "", style: {}, textContent: "", offsetWidth: 80, offsetHeight: 20, setAttribute() {}, remove: () => children.splice(children.indexOf(made), 1) };
        return made;
    };
    return {
        children,
        document: {
            createElement: element,
            body: { append: (child) => children.push(child) },
            documentElement: {},
            querySelector: (selector) => selector.includes("bar-1") ? { closest: () => system } : null,
            querySelectorAll: (selector) => selector.includes(".lead-bar") ? children.filter((child) => child.className === "lead-bar" || child.className === "lead-bar-label") : [],
        },
    };
}

test("the bar before the place is drawn over each system it touches, its words under its start, and goes with it", async () => {
    const { children, document } = fakeBody();
    Object.assign(globalThis, {
        document, window: { scrollX: 0, scrollY: 0 }, CSS: { escape: (id) => id },
        getComputedStyle: () => ({ getPropertyValue: (name) => MEASURES[name] ?? "" }),
    });
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { drawLeadBar } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-lead-bar.js");
        const asked = [];
        const before = { id: "bar-1", tick: 1440, end: 1920, left: 600, right: 700, system: 0, staves: [{ top: 100, bottom: 200 }] };
        state.geometry = {
            bars: [before], notes: [], barAt: () => before,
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
        assert.deepEqual([label.style.left, label.style.top], ["608px", "224px"], "under the bar's start and its lowest note");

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
        for (const name of ["document", "window", "CSS", "getComputedStyle"]) {
            delete globalThis[name];
        }
    }
});
