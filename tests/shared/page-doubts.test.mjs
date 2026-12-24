// The bars a PDF's reading is unsure of and the pages not read on the iPad's score page (canvas PD-18;
// ipad-page/page-doubts.ts, page-unread.ts): a frame round each bar with its number, a button only where the PDF can open,
// clear of what is printed; a touch names the bar, or the page of the button. Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { afterEach, beforeEach, test } from "node:test";
import { body, module, page, posted } from "./page-stand-in.mjs";

const { state } = await module("page-state");
const { tapOnDoubt } = await module("page-doubts");
const { checks } = await module("page-checks");
const { setUnread, tapOnUnread } = await module("page-unread");

globalThis.CSS = { escape: (id) => id };
/** What is printed on the system, as its elements' boxes. */
let printed = [];
/** What stands on the page's body of one class. */
const drawn = (name) => body.children.filter((child) => child.className === name);
const plate = { width: 30, height: 26 };

function bar(tick, left) {
    const box = { left, right: left + 200, top: 100, bottom: 200 };
    return { id: `m${tick}`, tick, end: tick + 960, number: 1 + tick / 960, system: 0, page: 0, ...box, staves: [], ink: { ...box, top: 90, bottom: 230 }, element: { querySelectorAll: () => [] } };
}

beforeEach(() => {
    const made = page.createElement;
    Object.assign(page, {
        createElement: (name) => {
            const element = made(name);
            const kept = { name, attributes: {}, offsetWidth: plate.width, offsetHeight: plate.height };
            return Object.assign(element, kept, {
                setAttribute: (key, value) => { element.attributes[key] = value; },
                remove: () => { body.children.splice(body.children.indexOf(element), 1); },
            });
        },
        querySelectorAll: (selector) => selector.includes("check-") ? body.children.filter(({ className }) => selector.includes(`.${className}`)) : [],
        querySelector: () => ({ closest: () => ({ querySelectorAll: (selector) => selector.startsWith("g.tempo") ? [] : printed.map((box) => ({ getBoundingClientRect: () => box })) }) }),
        was: made,
    });
    const bars = [bar(0, 100), bar(960, 300)];
    state.geometry = { bars, notes: [], systems: [], barAt: (tick) => bars.find((one) => one.tick <= tick && tick < one.end) };
});

afterEach(() => {
    checks({});
    Object.assign(page, { createElement: page.was, querySelectorAll: () => [], querySelector: () => null });
    printed = [];
    state.geometry = null;
    posted.length = 0;
});

test("each bar in doubt has its frame, over its ink too, and its number; a button only with a PDF to open", () => {
    assert.equal(checks({ doubtful: [{ tick: 0, bar: 1, label: "такт 1 под вопросом" }, { tick: 960, bar: 2 }, { tick: 9600, bar: 11 }], unread: [] }), 2);
    assert.equal(drawn("check-frame").length, 2, "the bar the pages do not hold has none");
    const [first, second] = drawn("check-flag");
    assert.deepEqual([first.name, first.textContent, first.dataset.bar, first.attributes["aria-label"]], ["button", "1.", "1", "такт 1 под вопросом"]);
    assert.deepEqual([second.name, second.textContent, second.dataset.bar], ["span", "2.", undefined]);
    assert.equal(first.style.left, "100px");
    checks({ doubtful: [{ tick: 0, bar: 1 }], unread: [] });
    assert.equal(drawn("check-frame").length, 1, "drawn again, not twice");
});

test("a number whose corner has something printed goes to the other corner, clear of it", () => {
    printed = [{ left: 95, right: 140, top: 40, bottom: 88, width: 45, height: 48 }];
    checks({ doubtful: [{ tick: 0, bar: 1 }] });
    const [number] = drawn("check-flag"), left = Number.parseFloat(number.style.left), top = Number.parseFloat(number.style.top);
    const over = left < 140 && left + plate.width > 95 && top < 88 && top + plate.height > 40;
    assert.equal(over, false, `at ${left}, ${top}`);
    assert.ok(left >= 100 && left + plate.width <= 300, "over its own bar");
});

test("the numbers of two short bars side by side do not lie on each other", () => {
    plate.width = 230;
    try {
        checks({ doubtful: [{ tick: 0, bar: 1 }, { tick: 960, bar: 2 }] });
        const [first, second] = drawn("check-flag").map(({ style }) => ({ left: Number.parseFloat(style.left), top: Number.parseFloat(style.top) }));
        assert.ok(first.left + plate.width <= second.left || second.top + plate.height <= first.top, JSON.stringify([first, second]));
    } finally {
        plate.width = 30;
    }
});

test("none stand in focus, and all go with the doubts", () => {
    state.focus = true;
    try {
        assert.equal(checks({ doubtful: [{ tick: 0, bar: 1 }] }), 0);
    } finally {
        state.focus = false;
    }
    checks({ doubtful: [{ tick: 0, bar: 1 }] });
    assert.equal(checks({}), 0);
    assert.equal(drawn("check-flag").length, 0);
});

test("a picture of a page not read that comes later changes nothing but itself", () => {
    const place = { page: 2, tick: 0, after: false, title: "Страница 2 не прочитана", text: "", open: "Открыть в PDF" };
    assert.equal(setUnread([place]), true);
    assert.equal(setUnread([{ picture: "data:2", ...place }]), false, "no new layout");
    assert.equal(setUnread([{ ...place, page: 3 }]), true);
    assert.equal(setUnread([]), true);
});

test("a touch of the number names its bar, of a button in the pages not read its page, of anything else nothing", () => {
    const of = (dataset) => ({ closest: () => ({ dataset }) });
    assert.equal(tapOnDoubt(of({ bar: "7" })), true);
    assert.equal(tapOnUnread(of({ page: "2" })), true);
    assert.equal(tapOnDoubt({ closest: () => null }), false);
    assert.equal(tapOnUnread(null), false);
    assert.deepEqual(posted, [{ checkFlag: 7 }, { unreadPage: 2 }]);
});
