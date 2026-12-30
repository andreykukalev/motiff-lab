// «Аккорды по кругу» and the work trace on the iPad's score page (2.0 stage 3, brief 4.4.15 and 4.3.16;
// ipad-page/page-chords.ts, page-trace.ts): the round's marks stand over their bars, above the staves and the ink, on no
// sign written there (E-chords-14); the trace is one dotted line under each system a worked stretch touches. Both are
// drawn again where the bars are. Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

/** The few parts of the DOM the modules use: the body's children of one class, made and removed. */
function fakeBody() {
    const children = [];
    const element = () => {
        const made = { className: "", style: {}, dataset: {}, textContent: "", hidden: false, offsetWidth: 40, offsetHeight: 20, setAttribute() {}, remove: () => children.splice(children.indexOf(made), 1) };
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

test("a chord of the round stands at its bar's left, above the staves and ink that rises over them, and off the signs there", async () => {
    const { children, document } = fakeBody();
    const signs = [];
    const drawn = document.querySelectorAll;
    const { promise: ready, resolve: loaded } = Promise.withResolvers();
    Object.assign(globalThis, {
        document: { ...document, documentElement: {}, fonts: { status: "loading", ready }, querySelector: () => null, querySelectorAll: (selector) => selector.includes(".phrase-sign") ? signs : drawn(selector) },
        getComputedStyle: () => ({ getPropertyValue: (name) => ({ "--polka-space-xs": "4px", "--polka-space-2xs": "2px" })[name] ?? "" }),
        window: { scrollX: 0, scrollY: 0 }, CSS: { escape: (id) => id },
    });
    try {
        const { state } = await import(`${js}page-state.js`);
        const { chords, placeChordsAmongSigns } = await import(`${js}page-chords.js`);
        const bar = (tick, left, top, ink) => ({ id: `m${tick}`, tick, end: tick + 1920, left, right: left + 200, top, bottom: 200, ink: { top: ink }, staves: [], system: 0, page: 1 });
        const bars = [bar(0, 100, 50, 30), bar(1920, 300, 50, 70)];
        state.geometry = { bars, barAt: (tick) => bars.find((one) => one.tick <= tick && tick < one.end) };
        const marks = [
            { tick: 0, text: "Am", kind: "chord", now: true },
            { tick: 1920, text: "без имени", kind: "unnamed", now: false },
            { tick: 9999, text: "E", kind: "chord", now: false },
        ];
        assert.equal(chords({ marks }), 2, "a bar the pages do not hold has none");
        const places = () => children.map(({ textContent, style }) => [textContent, style.left, style.top]);
        assert.deepEqual(places(), [["Am", "100px", "6px"], ["без имени", "300px", "26px"]], "20 high, 4 over the ink or the staves");
        const [first, second] = children;
        assert.deepEqual([first.dataset.kind, "now" in first.dataset], ["chord", true], "the one sounding now is told apart");
        assert.deepEqual([second.dataset.kind, "now" in second.dataset], ["unnamed", false]);
        assert.equal(first.hidden, false);

        loaded();
        await ready;
        assert.notEqual(children[0], first, "measured and placed again once the names' font has loaded");
        assert.equal(children.length, 2);

        signs.push({ getBoundingClientRect: () => ({ left: 290, right: 306, top: 20, bottom: 40, width: 16, height: 20 }) });
        assert.equal(chords({ marks: marks.map((mark) => ({ ...mark, now: !mark.now })) }), 2);
        assert.equal(children[1].style.left, "300px", "as the sound goes on they stay where they are");
        placeChordsAmongSigns();
        assert.deepEqual(places(), [["Am", "100px", "6px"], ["без имени", "308px", "26px"]], "past a phrase's number; drawn again, not twice");

        signs.push({ getBoundingClientRect: () => ({ left: 0, right: 900, top: 0, bottom: 48, width: 900, height: 48 }) });
        placeChordsAmongSigns();
        assert.equal(children.length, 0, "with no room by its bar it is not over the notes; the panel has it");

        assert.equal(chords({}), 0, "none sent takes them away");
    } finally {
        for (const name of ["document", "getComputedStyle", "window", "CSS"]) {
            delete globalThis[name];
        }
    }
});

test("the places a question is about are filled over their staves, each its own band, and drawn again where their bars are", async () => {
    const { children, document } = fakeBody();
    globalThis.document = document;
    try {
        const { state } = await import(`${js}page-state.js`);
        const { asked, placeAsked } = await import(`${js}page-asked.js`);
        const run = (system, left, right, top, bottom) => ({ page: 0, system, left, right, top, bottom, first: true, last: true });
        const runs = { "0-1920": [run(0, 100, 300, 40, 200)], "960-3840": [run(0, 200, 520, 30, 190)], "7680-9600": [run(1, 100, 250, 400, 560)] };
        state.geometry = { band: (start, end) => runs[`${start}-${end}`] ?? [] };
        assert.equal(asked({ places: [{ start: 7680, end: 9600 }, { start: 0, end: 1920 }, { start: 960, end: 3840 }] }), 2, "two that overlap are filled once");
        const bands = () => children.map((band) => [band.className, band.style.left, band.style.top, band.style.width, band.style.height]);
        assert.deepEqual(bands(), [["asked-band", "100px", "30px", "420px", "170px"], ["asked-band", "100px", "400px", "150px", "160px"]]);
        runs["7680-9600"] = [run(2, 100, 250, 700, 860)];
        assert.equal(placeAsked(), 2);
        assert.equal(children[1].style.top, "700px", "laid out again: drawn there, not twice");
        assert.equal(asked({}), 0);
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

        assert.equal(trace({}), 0, "none sent takes the trace away");
        assert.equal(children.length, 0);
    } finally {
        delete globalThis.document;
    }
});
