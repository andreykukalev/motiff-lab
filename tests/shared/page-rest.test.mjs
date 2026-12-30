// The row of pages let go by a finger comes to rest on the view it was led to, however late the frames come (Scripts/score/
// ipad-page/page-row-rest.ts `settleSoon`, E-score-29). Seen as a chance failure of the page scenario score-page-drag: page 1
// came whole and went back to page 2. Run in Node on the compiled modules, over a stand-in for the page with two pages in a
// row, whose timers and frames the test runs itself:   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { Element, module, page, send } from "./page-stand-in.mjs";

const WIDTH = 400;
let timers = [];
let frames = [];
const asked = (list) => (callback) => list().push(callback);
Object.assign(window, {
    setTimeout: asked(() => timers), clearTimeout: (id) => delete timers[id - 1],
    requestAnimationFrame: asked(() => frames), cancelAnimationFrame: (id) => delete frames[id - 1],
    scrollTo: ({ left }) => (window.scrollX = left),
});
const run = (list) => list.forEach((callback) => callback());

/** The timers run out, with no frame meanwhile. */
function timersRunOut() {
    const due = timers;
    timers = [];
    run(due);
}

/** A frame: where the browser has the row by now, told as a scroll when it moved, then what waits for the frame. */
function frame(scrollX = window.scrollX) {
    const moved = scrollX !== window.scrollX;
    window.scrollX = scrollX;
    if (moved) {
        send(window, "scroll", {});
    }
    const due = frames;
    frames = [];
    run(due);
}

const pages = [0, 1].map((index) => Object.assign(new Element(), {
    dataset: { page: String(index + 1) },
    getBoundingClientRect: () => ({ left: index * WIDTH - window.scrollX, right: (index + 1) * WIDTH - window.scrollX, top: 0, bottom: 800, width: WIDTH, height: 800 }),
}));
page.querySelectorAll = (selector) => (selector === "#pages > .page" ? pages : []);

const { installSelection } = await module("page-selection");
const { listenTurning } = await module("page-row-rest");
const { pageView, turn, viewAtSize } = await module("page-turning");
installSelection();
listenTurning();
pageView({ turning: "pages", size: "page" });

const finger = (down) => send(window, down ? "touchstart" : "touchend", { touches: down ? [{}] : [] });

/** The view shown and where the row stands, once nothing is waited for any more. */
function rested() {
    for (let turn = 0; turn < 3; turn++) {
        timersRunOut();
        frame();
    }
    return [viewAtSize().first, window.scrollX];
}

test("the row led to the other page rests there, though the frames came later than its timer", () => {
    finger(true);
    finger(false);
    // The finger has led the row most of the way, but no frame has told the page of it yet.
    timersRunOut();
    frame(300);
    frame(WIDTH);
    assert.deepEqual(rested(), [2, WIDTH]);
});

test("a short drag comes back, and a scroll nobody made turns nothing", () => {
    assert.equal(viewAtSize().first, 2);
    finger(true);
    frame(330);
    finger(false);
    assert.deepEqual(rested(), [2, WIDTH], "nearest to page 2 still");
    frame(0);
    assert.deepEqual(rested(), [2, WIDTH], "the browser's own snapping, no finger since");
});

test("a key after the timer and before its frame turns from the page the finger led to (E-score-28)", () => {
    assert.equal(viewAtSize().first, 2);
    finger(true);
    frame(0);
    finger(false);
    timersRunOut();
    assert.equal(turn({ by: 1 }), true, "page 1 first, then on to page 2");
    assert.deepEqual(rested(), [2, WIDTH]);
});
