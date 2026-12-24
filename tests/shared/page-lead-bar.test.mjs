// The bar before the place while «Такт до места» sounds it (kit «Курсор звука, место и что звучит», 17.12, C-04;
// ipad-page/page-lead-bar.ts): drawn over its bar on each system from what the app's session sends with the playheads,
// with its words under it, below its lowest notes, taken away with it, and never in focus. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

const MEASURES = { "--polka-space-sm": "8px", "--polka-space-2xs": "2px", "--polka-measure-place-ring": "20px" };

/** The system of the bar before: its low bass notes reach 12 under the bar's lower border. */
const system = {
    querySelectorAll: (selector) => selector.includes("g.note") ? [{ getBoundingClientRect: () => ({ left: 605, right: 690, top: 180, bottom: 222, width: 85, height: 42 }) }] : [],
};

/** Something drawn, by its box. */
const drawn = (left, top, right, bottom) => ({ getBoundingClientRect: () => ({ left, right, top, bottom, width: right - left, height: bottom - top }) });

/** The few parts of the DOM the module uses: the body's children, made and removed, the system's notes, the page and the musician's `signs`. */
function fakeBody() {
    const children = [];
    const signs = [];
    const element = () => {
        const made = { className: "", style: {}, textContent: "", offsetWidth: 80, offsetHeight: 20, setAttribute() {}, remove: () => children.splice(children.indexOf(made), 1) };
        return made;
    };
    return {
        children, signs,
        document: {
            createElement: element, fonts: { status: "loaded" },
            body: { append: (child) => children.push(child), toggleAttribute() {} },
            documentElement: {},
            querySelector: (selector) => selector.includes("bar-1") ? { closest: () => system } : null,
            querySelectorAll: (selector) => {
                if (selector.includes(".lead-bar")) {
                    return children.filter((child) => child.className === "lead-bar" || child.className === "lead-bar-label");
                }
                if (selector.includes(".label-sign, .head-mark")) {
                    return signs;
                }
                return selector.includes(".page[") ? [drawn(0, 0, 1000, 1400)] : [];
            },
        },
    };
}

/** Runs `check` on a page with the bar before the place at 600–700 and down to 210, or to 680 across where it ends sooner. */
async function onPage(check) {
    const { children, signs, document } = fakeBody();
    Object.assign(globalThis, {
        document, window: { scrollX: 0, scrollY: 0, webkit: { messageHandlers: { score: { postMessage() {} } } } }, CSS: { escape: (id) => id },
        getComputedStyle: () => ({ getPropertyValue: (name) => MEASURES[name] ?? "" }),
    });
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { drawLeadBar } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-lead-bar.js");
        const { phraseMarks } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-phrases.js");
        const asked = [];
        const before = { id: "bar-1", tick: 1440, end: 1920, left: 600, right: 700, system: 0, page: 1, staves: [{ top: 100, bottom: 200 }] };
        state.geometry = {
            bars: [before], notes: [], barAt: () => before,
            band: (start, end) => {
                asked.push([start, end]);
                return [{ left: 600, right: end === 1920 ? 700 : 680, top: 90, bottom: 210, system: 0 }];
            },
        };
        check({ state, asked, children, signs, drawLeadBar, phraseMarks, words: () => {
            const label = children.find((child) => child.className === "lead-bar-label");
            return label && [label.style.left, label.style.top];
        } });
    } finally {
        for (const name of ["document", "window", "CSS", "getComputedStyle"]) {
            delete globalThis[name];
        }
    }
}

const lead = { start: 1440, end: 1920, label: "такт до места" };

test("the bar before the place is drawn over each system it touches, its words under its start, and goes with it", () =>
    onPage(({ state, asked, children, drawLeadBar, words }) => {
        state.heads = { selection: { start: 1440, end: 3360 }, loop: true, lead };
        drawLeadBar();
        assert.deepEqual(asked, [[1440, 1920]], "the bar before, never the place");
        const bar = children.find((child) => child.className === "lead-bar");
        assert.deepEqual([bar.style.left, bar.style.top, bar.style.width, bar.style.height], ["600px", "90px", "100px", "120px"]);
        assert.equal(children.find((child) => child.className === "lead-bar-label").textContent, "такт до места");
        assert.deepEqual(words(), ["608px", "224px"], "under the bar's start and its lowest note");

        drawLeadBar();
        assert.equal(children.length, 2, "drawn again, not twice");

        state.focus = true;
        drawLeadBar();
        assert.equal(children.length, 0, "none in focus");
        state.focus = false;

        state.heads = { selection: { start: 1920, end: 3360 }, loop: true, lead: null };
        drawLeadBar();
        assert.equal(children.length, 0, "«Такт до места» off: it goes");
    }));

test("its words look for their spot again as the musician's signs are drawn and as the place's start moves inside its bar", () =>
    onPage(({ state, signs, drawLeadBar, phraseMarks, words }) => {
        state.heads = { selection: { start: 1920, end: 3360 }, loop: true, lead };
        drawLeadBar();
        assert.deepEqual(words(), ["608px", "224px"]);
        signs.push(drawn(600, 225, 700, 260));
        phraseMarks({ end: 5760, phrases: [] });
        assert.deepEqual(words(), ["608px", "262px"], "under the number of a phrase set meanwhile");
        signs.pop();
        phraseMarks({ end: 5760, phrases: [] });
        assert.deepEqual(words(), ["608px", "224px"]);

        state.heads = { ...state.heads, lead: { ...lead, end: 1800 } };
        drawLeadBar();
        assert.deepEqual(words(), ["608px", "232px"], "under the handle of the place, which starts inside the bar now");
        state.heads = null;
    }));
