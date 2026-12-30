// «Счёт над нотами» (brief 4.4.14, canvas B-43; ipad-page/page-count.ts): the count music-core gives is laid over the
// top staff at each mark's tick, placed again with the pages, never while notes are hidden, and taken away
// with nothing to show; for «Начало страницы», at the page's first system and from each change to the end of its system. Run in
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

test("the count's marks stand over the top staff at their ticks, drawn again not twice", async () => {
    const { children, document } = fakeBody();
    globalThis.document = document;
    const measures = { "--polka-type-score-help": "700 15px/1 x", "--polka-measure-help-least": "13px", "--polka-measure-help-space": "8.75px", "--polka-measure-help-count-between": "14px" };
    globalThis.getComputedStyle = () => ({ getPropertyValue: (name) => measures[name] ?? "" });
    try {
        const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
        const { count, placeCount } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-count.js");
        state.timeline = { onsetOf: () => undefined };
        // A tick past the pages has no place: its mark is left out.
        state.geometry = { bars: [{ tick: 0, end: 9600, system: 0 }], playhead: (tick) => (tick < 1920 ? { x: 100 + tick / 10, top: 90, bottom: 210, bar: { system: 0, staves: [{ space: 8.75 }] } } : undefined) };
        const marks = [{ at: 0, text: "1", kind: "beat" }, { at: 240, text: "и", kind: "half" }, { at: 480, text: "2", kind: "beat" }, { at: 4800, text: "3", kind: "beat" }];
        assert.equal(count({ marks }), 3);
        assert.deepEqual(children.map((mark) => [mark.textContent, mark.dataset.kind, mark.style.left, mark.style.top]),
            [["1", "beat", "100px", "90px"], ["и", "half", "124px", "90px"], ["2", "beat", "148px", "90px"]]);
        assert.deepEqual(children.map((mark) => mark.style.fontSize), ["15px", "14px", "15px"], "as large as the notes ask for");

        assert.equal(placeCount(), 3, "the pages laid out again");
        assert.equal(children.length, 3);

        const { closing } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-closed-state.js");
        closing.now = { ids: new Set(["n_1"]), start: 0, end: 480 };
        placeCount();
        assert.deepEqual(children.map((mark) => mark.textContent), ["2"], "notes hidden: their count goes with them (brief 4.9.1)");
        assert.equal(count({ marks }), 1, "and stays away from them as it is asked for again");
        closing.now = null;
        placeCount();
        assert.equal(children.length, 3, "the notes show again: the count is back");

        assert.equal(count({}), 0, "«Счёт над нотами» off: the marks go");
        assert.equal(children.length, 0);
    } finally {
        delete globalThis.document;
        delete globalThis.getComputedStyle;
    }
});

/** Two pages of two systems, a bar of 480 ticks to a system, 300 px from one to the next. */
function twoPages() {
    const systems = [0, 1, 2, 3].map((index) => ({ page: index < 2 ? 1 : 2, bars: [index], left: 0, right: 500, top: 100 + index * 300, bottom: 200 + index * 300 }));
    const bars = systems.map((system, index) => ({ system: index, tick: index * 480, end: (index + 1) * 480, staves: [{ space: 8.75 }] }));
    return { systems, bars, playhead: (tick) => ({ x: tick, top: 0, bar: bars[Math.floor(tick / 480)] }) };
}

test("«Начало страницы» counts each page's first system and every change to the end of its own; in «Лентой» the top one on the screen", async () => {
    const { children, document } = fakeBody();
    const kept = { document: globalThis.document, window: globalThis.window, style: globalThis.getComputedStyle };
    globalThis.document = document;
    globalThis.window = { scrollY: 0, innerHeight: 800 };
    globalThis.getComputedStyle = () => ({ getPropertyValue: (name) => (name === "--polka-type-score-help" ? "700 15px/1 x" : name === "--polka-measure-help-space" ? "8.75px" : "13px") });
    const { state } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-state.js");
    const { count, showTopSystem } = await import("../../src/shared/wwwroot/js/score/ipad-page/page-count.js");
    state.timeline = { onsetOf: () => undefined };
    state.geometry = twoPages();
    const marks = [0, 240, 480, 720, 960, 1200, 1440, 1680].map((at) => ({ at, text: String(at), kind: "beat" }));
    const seen = () => children.filter((mark) => mark.dataset.waiting === undefined).map((mark) => Number(mark.textContent));
    try {
        count({ marks, changes: [720], top: true });
        assert.deepEqual(seen(), [0, 240, 720], "the strip's top system, and the change to the end of its system");
        globalThis.window.scrollY = 80;
        showTopSystem();
        assert.deepEqual(seen(), [480, 720], "the first system's count is over the screen's top: the next one's shows");
        globalThis.window.scrollY = 600;
        showTopSystem();
        assert.deepEqual(seen(), [720, 960, 1200]);
        assert.equal(children.length, 8, "all are laid: what is written at the notes keeps clear of them and stays");
        // The second page beside the first, its lines higher: each page's own top line.
        Object.assign(state.geometry.systems[2], { left: 600, right: 1100, top: 40, bottom: 140 });
        Object.assign(state.geometry.systems[3], { left: 600, right: 1100, top: 340, bottom: 440 });
        globalThis.window.scrollY = 150;
        showTopSystem();
        assert.deepEqual(seen(), [480, 720, 1440, 1680], "two pages side by side");
        globalThis.window.scrollY = 10;
        showTopSystem();
        assert.deepEqual(seen(), [0, 240, 720, 960, 1200]);
        count({ marks, changes: [720] });
        assert.deepEqual(seen(), marks.map((mark) => mark.at), "«Вся пьеса»: every mark");
    } finally {
        count({});
        globalThis.document = kept.document;
        globalThis.window = kept.window;
        globalThis.getComputedStyle = kept.style;
    }
});
