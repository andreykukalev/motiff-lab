// The tries that stand in the piece on the iPad's score page (canvas B-38…B-40; #1148; ipad-page/page-tries.ts): the dashed line goes round
// the try's bars line of notes by line, closed only at its first and last. How the plates lie among the other signs is
// tests/pages/tries.mjs, in a browser. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

function fakeDocument() {
    const children = [];
    const element = () => {
        const classes = new Set();
        const made = {
            style: {}, dataset: {}, hidden: true, setAttribute() {}, append() {}, remove: () => children.splice(children.indexOf(made), 1),
            set className(name) { classes.add(name); }, get className() { return [...classes].join(" "); },
            classList: { add: (name) => classes.add(name), toggle: (name, on) => (on ? classes.add(name) : classes.delete(name)), contains: (name) => classes.has(name) },
        };
        return made;
    };
    const named = (selector) => children.filter((child) => child.classList.contains(selector.split(".").at(-1)));
    return { children, createElement: element, querySelector: () => null, fonts: { status: "loaded" }, documentElement: {}, body: { append: (child) => children.push(child) }, querySelectorAll: named };
}

test("the dashed line is closed only where the try starts and ends, and goes with the try", async () => {
    const document = fakeDocument();
    Object.assign(globalThis, { document, window: {}, getComputedStyle: () => ({ getPropertyValue: () => "" }) });
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { tries, placeTries } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-tries.js");
        state.geometry = null;
        assert.equal(tries({ tries: [{ onset: 0, end: 3840, word: "проба", name: "1", open: "", back: "" }] }), 0, "nothing is engraved yet");
        assert.equal(document.children.length, 0);
        const runs = [{ left: 100, right: 500, top: 80, bottom: 200 }, { left: 40, right: 500, top: 300, bottom: 420 }, { left: 40, right: 260, top: 520, bottom: 640 }];
        state.geometry = { bars: [], band: (onset, end) => (onset === 0 && end === 3840 ? runs : []) };
        placeTries();
        assert.deepEqual(document.children.map(({ style, classList }) => [style.left, style.width, style.height, classList.contains("begins"), classList.contains("ends")]), [
            ["100px", "400px", "120px", true, false], ["40px", "460px", "120px", false, false], ["40px", "220px", "120px", false, true],
        ]);
        state.geometry = null;
        placeTries();
        assert.equal(document.children.length, 0, "drawn anew, never over the ones before");
    } finally {
        for (const name of ["document", "window", "getComputedStyle"]) {
            delete globalThis[name];
        }
    }
});
