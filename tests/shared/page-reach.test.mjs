// A page of the iPad's row longer than the others, as one with a PDF's page not read among its systems is (page-unread.ts,
// canvas PD-18): each view ends at its own foot, so a key or a pedal turns past it (VIEW-12 of docs/ux-baseline.md).
import assert from "node:assert/strict";
import { beforeEach, test } from "node:test";
import { Element, module, page } from "./page-stand-in.mjs";

const { lowestTop, pagesOfView, pageView, showView, turn, viewReach } = await module("page-turning");
const { state } = await module("page-state");
(await module("page-selection")).installSelection();

const ROOM = { width: 400, height: 800 };

/** A row of pages `heights` high, `across` of them in the room, `margins` over and under them, scrolled as the window is. */
function row(heights, across, margins = 0) {
    const width = ROOM.width / across;
    const pages = heights.map((height, index) => Object.assign(new Element(), {
        dataset: { page: String(index + 1) },
        getBoundingClientRect: () => {
            const left = index * width - window.scrollX, top = -window.scrollY;
            return { left, right: left + width, top, bottom: top + height, width, height };
        },
    }));
    page.querySelectorAll = (selector) => (selector === "#pages > .page" ? pages : []);
    page.documentElement.scrollHeight = Math.max(ROOM.height, ...heights.map((height) => height + margins));
}

beforeEach(() => {
    window.scrollX = 0;
    window.scrollY = 0;
    window.scrollTo = ({ left = window.scrollX, top = window.scrollY }) => {
        window.scrollX = left;
        window.scrollY = Math.min(top, page.documentElement.scrollHeight - ROOM.height);
    };
    state.geometry = null;
});

function shown(size) {
    pageView({ turning: "pages", size });
    showView(1);
}

test("one whole page at a time turns past a longer page, which scrolls to its own end first", () => {
    row([800, 1000, 800, 800], 1);
    shown("page");
    const seen = [];
    for (let press = 0; press < 5; press += 1) {
        seen.push([turn({ by: 1 }), pagesOfView().first, window.scrollY]);
    }
    assert.deepEqual(seen, [[true, 2, 0], [true, 2, 200], [true, 3, 0], [true, 4, 0], [false, 4, 0]]);
});

test("back from a page goes to the end of the longer one before it, and to the top of one that fits", () => {
    row([800, 1000, 800], 1);
    shown("page");
    showView(3);
    const seen = [];
    for (let press = 0; press < 3; press += 1) {
        seen.push([turn({ by: -1 }), pagesOfView().first, window.scrollY]);
    }
    assert.deepEqual(seen, [[true, 2, 200], [true, 2, 0], [true, 1, 0]]);
});

test("two side by side turn past the view with a longer page", () => {
    row([1000, 800, 800, 800], 2);
    shown("two");
    assert.deepEqual([turn({ by: 1 }), window.scrollY], [true, 200]);
    assert.deepEqual([turn({ by: 1 }), pagesOfView().first, window.scrollY], [true, 2, 0]);
    assert.deepEqual([turn({ by: 1 }), pagesOfView().first], [true, 3]);
});

test("across the width a page scrolls to its own foot, not to the longest page's", () => {
    row([1200, 1500, 1200], 1);
    shown("width");
    assert.deepEqual([1, 2, 3].map((from) => lowestTop(from)), [400, 700, 400]);
    showView(1, 700);
    assert.equal(window.scrollY, 400, "no blank paper under it");
});

test("a page that fits needs no room held under it, whatever the longest page is", () => {
    row([700, 780, 1000], 1);
    shown("page");
    assert.deepEqual([1, 2, 3].map((from) => viewReach(from)), [800, 800, 1000]);
});

test("a page whole in the room turns at once, though the margins round it reach below", () => {
    row([790, 790, 790], 1, 32);
    shown("width");
    const seen = [];
    for (const by of [1, 1, 1, -1]) {
        seen.push([turn({ by }), pagesOfView().first, window.scrollY]);
    }
    assert.deepEqual(seen, [[true, 2, 0], [true, 3, 0], [false, 3, 0], [true, 2, 0]]);
});
