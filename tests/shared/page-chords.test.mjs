// «Аккорды по кругу» and the work trace on the iPad's score page (2.0 stage 3, brief 4.4.15 and 4.3.16;
// ipad-page/page-chords.ts, page-trace.ts): the round's marks stand over their bars, above the staves and the ink; the
// trace is one dotted line under each system a worked stretch touches. Both are drawn again where the bars are and never
// in focus. Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

/** The few parts of the DOM the modules use: the body's children of one class, made and removed. */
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
            querySelectorAll: (selector) => children.filter((child) => selector.endsWith(`.${child.className}`)),
        },
    };
}

const js = "../../src/shared/wwwroot/js/score/ipad-page/";

test("a chord of the round stands at its bar's left, above the staves and above ink that rises over them", async () => {
    const { children, document } = fakeBody();
    globalThis.document = document;
    try {
        const { state } = await import(`${js}page-state.js`);
        const { chords, placeChords } = await import(`${js}page-chords.js`);
        const bars = [
            { tick: 0, end: 1920, left: 100, top: 50, ink: { top: 30 } },
            { tick: 1920, end: 3840, left: 300, top: 50, ink: { top: 70 } },
        ];
        state.geometry = { barAt: (tick) => bars.find((bar) => bar.tick <= tick && tick < bar.end) };
        const marks = [
            { tick: 0, text: "Am", kind: "chord", now: true },
            { tick: 1920, text: "без имени", kind: "unnamed", now: false },
            { tick: 9999, text: "E", kind: "chord", now: false },
        ];
        assert.equal(chords({ marks }), 2, "a bar the pages do not hold has none");
        const [first, second] = children;
        assert.deepEqual([first.style.left, first.style.top, first.textContent], ["100px", "30px", "Am"]);
        assert.deepEqual([second.style.left, second.style.top, second.textContent], ["300px", "50px", "без имени"]);
        assert.deepEqual([first.dataset.kind, "now" in first.dataset], ["chord", true], "the one sounding now is told apart");
        assert.deepEqual([second.dataset.kind, "now" in second.dataset], ["unnamed", false]);
        assert.equal(first.hidden, false);

        assert.equal(placeChords(), 2);
        assert.equal(children.length, 2, "laid out again: placed again, not twice");

        state.focus = true;
        assert.equal(placeChords(), 0, "none in focus");
        state.focus = false;

        assert.equal(chords({}), 0, "none sent takes them away");
        assert.equal(children.length, 0);
    } finally {
        delete globalThis.document;
    }
});

test("the trace is one dotted line under each system: places that meet on a system join, others stay apart", async () => {
    const { children, document } = fakeBody();
    globalThis.document = document;
    try {
        const { state } = await import(`${js}page-state.js`);
        const { trace, placeTrace } = await import(`${js}page-trace.js`);
        const run = (page, system, left, right, bottom) => ({ page, system, left, right, top: 0, bottom, first: true, last: true });
        const runs = {
            "0-1920": [run(0, 0, 100, 300, 200)],
            "1920-3840": [run(0, 0, 300, 520, 230)],
            "7680-9600": [run(0, 0, 700, 900, 200), run(0, 1, 100, 250, 480)],
        };
        const asked = [];
        state.geometry = { band: (start, end, padding) => { asked.push(padding); return runs[`${start}-${end}`] ?? []; } };
        const places = [{ start: 7680, end: 9600 }, { start: 0, end: 1920 }, { start: 1920, end: 3840 }, { start: 50000, end: 51000 }];
        assert.equal(trace({ places }), 3, "two that meet are one line; one over a system break is two; one off the pages none");
        assert.deepEqual(children.map((line) => [line.style.left, line.style.top, line.style.width]), [
            ["100px", "230px", "420px"],
            ["700px", "200px", "200px"],
            ["100px", "480px", "150px"],
        ], "under the lower of the joined runs, in the order of the pages");
        assert.ok(asked.every((padding) => padding === 0), "the line is as long as the bars, with no padding");

        assert.equal(placeTrace(), 3);
        assert.equal(children.length, 3, "laid out again: drawn again, not twice");

        state.focus = true;
        assert.equal(placeTrace(), 0, "none in focus");
        state.focus = false;

        assert.equal(trace({}), 0, "none sent takes the trace away");
        assert.equal(children.length, 0);
    } finally {
        delete globalThis.document;
    }
});
