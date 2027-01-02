// A boundary of the musician's phrases led by the pencil's tool on the iPad's score page (canvas B-17; ipad-page/page-phrase-tool.ts). Where it
// may stand and what its words are is phrase-signs.test.mjs. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

const WIDTH = 720;

class FakeElement {
    constructor() {
        Object.assign(this, { className: "", style: {}, dataset: {}, textContent: "", offsetWidth: 120, offsetHeight: 44 });
    }
    setAttribute() {}
    remove() {
        document.children.splice(document.children.indexOf(this), 1);
    }
    closest(selector) {
        return selector.endsWith(this.className) ? this : null;
    }
}

const bars = [0, 1, 2].map((index) => ({
    id: String(index), page: 1, tick: index * 1920, end: (index + 1) * 1920, system: 0, left: 100 + index * 200, right: 300 + index * 200, top: 100, bottom: 170, staves: [{ top: 100, bottom: 170 }],
}));
const geometry = {
    bars, notes: [], onsets: (bar) => [bar.tick], playhead: (tick) => ({ x: 100 + tick / 9.6 }), barAt: (tick) => bars.find((bar) => bar.tick <= tick && tick < bar.end),
    barNear: (x) => bars.find((bar) => x >= bar.left && x <= bar.right),
};

test("the line with its ring follows the finger, the words stand beside it, and let go where it may not stand the line goes back", async () => {
    const kit = { "--polka-measure-phrase-comma-above": "20px", "--polka-measure-phrase-boundary-ring": "24px", "--h-touch": "44px" };
    const posted = [], heard = {};
    const listen = { addEventListener: (kind, hears) => { heard[kind] = hears; } };
    const children = [], view = { offsetLeft: 0, width: WIDTH }, shift = { left: 0, top: 0 };
    Object.assign(globalThis, {
        Element: FakeElement, getComputedStyle: () => ({ getPropertyValue: (name) => kit[name] ?? "" }),
        window: { ...listen, visualViewport: view, scrollX: 0, scrollY: 0, webkit: { messageHandlers: { score: { postMessage: (message) => posted.push(message) } } } },
        document: {
            children, createElement: () => new FakeElement(), documentElement: { scrollWidth: 3 * WIDTH, clientWidth: WIDTH },
            querySelector: (selector) => children.find((child) => selector.replace(/\[.*/, "").endsWith(`.${child.className}`)) ?? null, querySelectorAll: () => [],
            body: { ...listen, scrollLeft: 0, scrollTop: 0, append: (child) => children.push(child), hasAttribute: () => false, getBoundingClientRect: () => shift },
        },
    });
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { shown } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-phrase-state.js");
        const { drawBoundaries, listenPhraseTool } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-phrase-tool.js");
        const { sizes } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-phrase-places.js");
        state.geometry = geometry;
        Object.assign(shown, { tool: true, pieceEnd: 5760, phrases: [{ number: 1, tick: 0, end: 1920 }, { number: 2, tick: 1920, end: 5760 }] });
        shown.bars = bars.map((bar, index) => ({ number: String(index + 1), tick: bar.tick, end: bar.end, beats: [] }));
        drawBoundaries(geometry, sizes());
        listenPhraseTool();
        const [grip] = children;
        const caption = () => children.find((child) => child.className === "phrase-caption");
        const at = (x) => ({ target: grip, pointerId: 1, clientX: x, clientY: 180 });
        assert.deepEqual([grip.style.left, grip.style.top, grip.style.height], ["278px", "80px", "114px"]);

        heard.pointerdown(at(300));
        heard.pointermove(at(490));
        assert.equal(grip.style.left, "478px", "the line itself goes to the next barline");
        assert.deepEqual([caption().style.left, caption().style.top], ["512px", "158px"], "to the right of the finger");
        heard.pointermove(at(620));
        assert.equal(caption().style.left, "478px", "and to its left where the screen ends, though the pages go on in a row");
        Object.assign(view, { offsetLeft: 100, width: 500 });
        heard.pointermove(at(490));
        assert.equal(caption().style.left, "348px", "the screen's edge is what the zoom shows");
        Object.assign(view, { offsetLeft: 0, width: WIDTH });
        shift.left = -200;
        heard.pointermove(at(560));
        assert.equal(caption().style.left, "782px", "on a page further along the row");
        heard.pointermove(at(620));
        assert.equal(caption().style.left, "678px", "its own edge of the screen counts");
        shift.left = 0;

        children.splice(0);
        drawBoundaries(geometry, sizes());
        heard.pointermove(at(490));
        assert.equal(children[0].style.left, "478px", "the line drawn again while it is led goes on");

        heard.pointermove(at(490));
        heard.pointerup(at(490));
        assert.deepEqual(posted, [{ phraseMoved: { from: 1920, to: 3840 } }]);
        assert.equal(caption(), undefined);
        assert.equal(children[0].style.left, "478px", "where it was let go, until the phrases are told");

        heard.pointerdown(at(490));
        heard.pointermove(at(620));
        heard.pointercancel(at(620));
        assert.equal(children[0].style.left, "278px");
        assert.equal(posted.length, 1);
    } finally {
        for (const name of ["Element", "document", "window", "getComputedStyle"]) {
            delete globalThis[name];
        }
    }
});
