// Where the notes come to rest for a place gone to or played (Scripts/score/page-turn.ts `restingTop`, `placeSeen`; the
// scroll: ipad-page/page-turning.ts `showPlace`): under the reading line, and in a room too low for that, as the raised
// panel in portrait leaves it, the system whole; before, playing scrolled its low notes under the panel (issue #1228).
// Run in Node on the compiled modules:   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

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
const { state } = await module("page-state");
installSelection();
pageView({ turning: "pages", size: "width" });
page.getElementById = () => ({ closest: () => ({ getBoundingClientRect: () => ({ top: 110 - window.scrollY, bottom: 314 - window.scrollY }) }) });
const bar = { id: "bar-1", ink: { top: 150, bottom: 300 }, staves: [{ top: 160 }], top: 160, bottom: 280 };
state.geometry = { bars: [bar], systems: [{ page: 1, bars: [0], top: 160, bottom: 280 }], lineInkBottom: () => 300 };

/** Where the notes stand once the staves were played from a view at `top`, in a room `room` high. */
function played(top, room) {
    window.innerHeight = room;
    window.scrollY = top;
    showPlace(1, 160, 280, 1 / 3);
    return window.scrollY;
}

test("in a room as high as the system it stays whole while it plays", () => {
    assert.equal(played(110, 204), 110, "as the raised panel left it");
    assert.equal(played(0, 204), 110, "and comes there from the page's top, where its low notes were cut");
    assert.equal(played(100, 230), 100, "whole already, so nothing moves");
});

test("in a room with more than the system its staves rest under the reading line, as before", () => {
    assert.equal(played(110, 292), 88, "half the screen: 72 under the view's top, the system whole");
    assert.equal(played(600, 900), 88);
    assert.equal(played(60, 900), 60, "seen in the top third: nothing moves");
});

test("a system higher than the room shows from its top", () => {
    assert.equal(played(0, 150), 110);
});
