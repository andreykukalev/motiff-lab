// «Счёт над нотами» (brief 4.4.14, canvas B-43; ipad-page/page-count.ts): the count music-core gives is laid over the
// top staff at each mark's tick, placed again with the pages, never in focus nor while notes are hidden, and taken away
// with nothing to show. Run in
// Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

/** The few parts of the DOM the module uses: the body's children, made and removed. */
function fakeBody() {
    const children = [];
    const element = () => {
        const made = { className: "", style: {}, dataset: {}, textContent: "", hidden: false, setAttribute() {}, remove: () => children.splice(children.indexOf(made), 1) };
        return made;
    };
    return {
        children,
        document: {
            createElement: element,
            body: { append: (child) => children.push(child) },
            querySelectorAll: (selector) => children.filter((child) => selector === `body > .${child.className}`),
        },
    };
}

test("the count's marks stand over the top staff at their ticks, drawn again not twice, none in focus", async () => {
    const { children, document } = fakeBody();
    globalThis.document = document;
    const measures = { "--polka-type-score-help": "700 15px/1 x", "--polka-measure-help-least": "13px", "--polka-measure-help-space": "8.75px", "--polka-measure-help-count-between": "14px" };
    globalThis.getComputedStyle = () => ({ getPropertyValue: (name) => measures[name] ?? "" });
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { count, placeCount, putCountAway } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-count.js");
        state.timeline = { onsetOf: () => undefined };
        // A tick past the pages has no place: its mark is left out.
        state.geometry = { playhead: (tick) => (tick < 1920 ? { x: 100 + tick / 10, top: 90, bottom: 210, bar: { staves: [{ space: 8.75 }] } } : undefined) };
        const marks = [{ at: 0, text: "1", kind: "beat" }, { at: 240, text: "и", kind: "half" }, { at: 480, text: "2", kind: "beat" }, { at: 4800, text: "3", kind: "beat" }];
        assert.equal(count({ marks }), 3);
        assert.deepEqual(children.map((mark) => [mark.textContent, mark.dataset.kind, mark.style.left, mark.style.top]),
            [["1", "beat", "100px", "90px"], ["и", "half", "124px", "90px"], ["2", "beat", "148px", "90px"]]);
        assert.deepEqual(children.map((mark) => mark.style.fontSize), ["15px", "14px", "15px"], "as large as the notes ask for");

        assert.equal(placeCount(), 3, "the pages laid out again");
        assert.equal(children.length, 3);

        state.focus = true;
        assert.equal(placeCount(), 0, "none in focus");
        assert.equal(children.length, 0);
        state.focus = false;

        putCountAway(true);
        assert.equal(children.length, 0, "notes hidden: the count goes with them (brief 4.9.1)");
        assert.equal(count({ marks }), 0, "and a count asked for while they are hidden waits");
        putCountAway(false);
        assert.equal(children.length, 3, "the notes show again: the count is back");

        assert.equal(count({}), 0, "«Счёт над нотами» off: the marks go");
        assert.equal(children.length, 0);
    } finally {
        delete globalThis.document;
        delete globalThis.getComputedStyle;
    }
});
