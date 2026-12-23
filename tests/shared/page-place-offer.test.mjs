// The system «Место не выбрано» offers to choose (Andrei's answer 6 of 23.12; canvas PS-07; ipad-page/page-place-offer.ts):
// its two edges as dashed brackets open toward each other, drawn again with the pages and taken away with the offer. Run
// in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

const MEASURES = { "--polka-measure-place-offer-arm": "8px", "--polka-measure-place-offer-left": "12px", "--polka-measure-place-offer-above": "24px" };

/** The few parts of the DOM the module uses: the body's drawings, made and removed, and the kit's measures. */
function fakePage() {
    const children = [];
    const element = () => {
        const made = { attributes: {}, style: {}, children: [], setAttribute: (name, value) => { made.attributes[name] = value; }, append: (child) => made.children.push(child), remove: () => children.splice(children.indexOf(made), 1) };
        return made;
    };
    return {
        children,
        document: { createElementNS: (_, name) => Object.assign(element(), { name }), documentElement: {}, body: { append: (child) => children.push(child) }, querySelectorAll: () => [...children] },
        getComputedStyle: () => ({ getPropertyValue: (name) => MEASURES[name] ?? "" }),
    };
}

test("the system offered stands between two brackets, from over its top staff to its foot, and they go with the offer", async () => {
    const { children, document, getComputedStyle } = fakePage();
    Object.assign(globalThis, { document, getComputedStyle });
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { placeOffer, drawPlaceOffer } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-place-offer.js");
        const staves = [{ top: 200, bottom: 230 }, { top: 270, bottom: 300 }];
        const bars = [{ tick: 1920, end: 3840, left: 130, right: 400, system: 0, staves }, { tick: 3840, end: 5760, left: 400, right: 700, system: 0, staves }];
        state.geometry = { bars, systems: [{ left: 100, bars: [0, 1] }], notes: [], barAt: (tick) => bars.findLast((bar) => bar.tick <= tick) };

        assert.equal(placeOffer({ start: 1920, end: 5760 }), true);
        assert.equal(children.length, 2);
        const [left, right] = children;
        assert.deepEqual([left.style.left, left.style.top, left.attributes.height], ["88px", "176px", "124"], "12 left of the system, brace and all");
        assert.equal(left.children[0].attributes.d, "M8 0H0V124H8", "open to the right");
        assert.deepEqual([right.style.left, right.style.top], ["692px", "176px"], "its line at the system's right edge");
        assert.equal(right.children[0].attributes.d, "M0 0H8V124H0", "open to the left");
        assert.equal(left.attributes["aria-hidden"], "true", "VoiceOver has the button's words");

        drawPlaceOffer();
        assert.equal(children.length, 2, "drawn again with the pages, not twice");
        placeOffer({ start: 3840, end: 5760 });
        assert.equal(children[0].style.left, "388px", "bars from the cursor's, inside a longer system");
        assert.equal(placeOffer(null), false);
        assert.equal(children.length, 0);
        drawPlaceOffer();
        assert.equal(children.length, 0, "nor drawn again");
        state.geometry = null;
        assert.equal(placeOffer({ start: 1920, end: 5760 }), false, "no pages yet");
    } finally {
        delete globalThis.document;
        delete globalThis.getComputedStyle;
    }
});
