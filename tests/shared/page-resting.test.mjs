// Where the notes come to rest for a place gone to or played (Scripts/score/page-turn.ts `restingTop`, `placeSeen`; the
// scrolls: ipad-page/page-turning.ts `showPlace`, page-navigation.ts `reveal`): under the reading line, and in a room too low for that, as the raised
// panel in portrait leaves it, the system whole; before, playing scrolled its low notes under the panel (issue #1228).
// Run in Node on the compiled modules:   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { placeSeen } from "../../src/shared/wwwroot/js/score/page-turn.js";
import { Element, module, page } from "./page-stand-in.mjs";

// A page 1460 high with one system: its staves from 160 to 280, all that belongs to it from 110 to 314.
const sheet = Object.assign(new Element(), {
    dataset: { page: "1" },
    getBoundingClientRect: () => ({ left: 0, right: 400, top: -window.scrollY, bottom: 1460 - window.scrollY, width: 400, height: 1460 }),
});
page.querySelectorAll = (selector) => (selector === "#pages > .page" ? [sheet] : []);
page.documentElement.scrollHeight = 1460;
window.scrollTo = ({ top }) => (window.scrollY = top);

const { installSelection } = await module("page-selection");
const { pageView, showPlace } = await module("page-turning");
const { reveal, showStep } = await module("page-navigation");
const { state } = await module("page-state");
installSelection();
const empty = page.getElementById;
const engraved = () => ({ closest: () => ({ getBoundingClientRect: () => ({ top: 110 - window.scrollY, bottom: 314 - window.scrollY }) }) });
const bar = { id: "bar-1", left: 0, right: 200, ink: { top: 150, bottom: 300 }, staves: [{ top: 160 }], top: 160, bottom: 280 };
const geometry = { bars: [bar], systems: [{ page: 1, bars: [0], top: 160, bottom: 280 }], lineInkBottom: () => 300, barAt: () => bar };

/** The system engraved, on the page as it stands: the pages are laid out before it, since the stand-in draws no notes. */
function engrave() {
    page.getElementById = engraved;
    state.geometry = geometry;
}

/** Where the notes stand, «Лентой», once the bar was gone to from a view at `top`, in a room `room` high. */
function goneTo(top, room) {
    window.innerHeight = room;
    window.scrollY = top;
    reveal({ start: 0 });
    return window.scrollY;
}

/** Where the notes stand once the staves were played from a view at `top`, in a room `room` high. */
function played(top, room) {
    window.innerHeight = room;
    window.scrollY = top;
    showPlace(1, 160, 280, 1 / 3);
    return window.scrollY;
}

// First, before the pages turn: the page starts as «Лентой».
test("«Лентой» a place gone to shows its whole system, not its staves alone", () => {
    engrave();
    assert.equal(goneTo(80, 204), 110, "its low notes were under the panel");
    assert.equal(goneTo(10, 300), 60, "a third of the way down");
    assert.equal(goneTo(55, 300), 55, "whole already, so nothing moves");
});

test("a step the stylus takes back moves the sheet only where its bar's staves are out of view", () => {
    engrave();
    const steps = (top) => {
        window.innerHeight = 300;
        window.scrollY = top;
        return [showStep({ start: 0 }), window.scrollY];
    };
    assert.deepEqual(steps(150), [false, 150], "its staves are in view, though not where a place gone to comes to rest");
    assert.deepEqual(steps(400), [true, 60], "gone to first");
    window.visualViewport = { scale: 2, pageLeft: 0, pageTop: 100, width: 200, height: 150 };
    assert.equal(showStep({ start: 0 }), false, "zoomed in on it");
    window.visualViewport.pageTop = 400;
    assert.deepEqual(showStep({ start: 0 }), { x: 100, y: 220 }, "zoomed in elsewhere: Swift moves the sheet");
    delete window.visualViewport;
});

test("«По страницам» in a room as high as the system it stays whole while it plays", () => {
    page.getElementById = empty;
    state.geometry = null;
    pageView({ turning: "pages", size: "width" });
    engrave();
    assert.equal(played(110, 204), 110, "as the raised panel left it");
    assert.equal(played(0, 204), 110, "and comes there from the page's top, where its low notes were cut");
    assert.equal(played(100, 230), 100, "whole already, so nothing moves");
});

test("in a room with more than the system its staves rest under the reading line, as before", () => {
    assert.equal(played(110, 292), 88, "half the screen: 72 under the view's top, the system whole");
    assert.equal(played(600, 900), 88);
    assert.equal(played(60, 900), 60, "seen in the top third: nothing moves");
});

test("staves in the top third are not seen well enough while the system's low notes are under the panel", () => {
    const seen = (foot) => placeSeen({ top: 160, bottom: 280 }, { top: 110, bottom: foot }, { top: 65, room: 292, reading: 72 }, 1 / 3);
    assert.equal(seen(375), false, "18 of it cut");
    assert.equal(seen(350), true);
});

test("a system higher than the room shows from its top", () => {
    assert.equal(played(0, 150), 110);
});
