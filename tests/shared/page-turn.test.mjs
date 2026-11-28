// Tests for «Вид страницы»'s turning rules (decision record 0036 section 3, the spec score-reading section 4), run in Node
// on the compiled modules:   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { edgeTurn, nearestView, pageViewOf, turnedTo, viewPages, viewStart, withinView } from "../../src/shared/wwwroot/js/score/page-turn.js";

test("the page reads only the views it knows; anything else is the continuous document at a page's size", () => {
    assert.deepEqual(pageViewOf({ turning: "pages", size: "two" }), { turning: "pages", size: "two" });
    assert.deepEqual(pageViewOf({ turning: "pages", size: "width" }), { turning: "pages", size: "width" });
    assert.deepEqual(pageViewOf({ turning: "book", size: "huge" }), { turning: "scroll", size: "page" });
    assert.deepEqual(pageViewOf(null), { turning: "scroll", size: "page" });
});

test("one page a view turns page by page and stops at the first and the last", () => {
    assert.equal(turnedTo(1, 1, 4, "page"), 2);
    assert.equal(turnedTo(4, 1, 4, "page"), 4);
    assert.equal(turnedTo(1, -1, 4, "page"), 1);
    assert.equal(turnedTo(3, -1, 4, "width"), 2);
    assert.deepEqual(viewPages(3, 4, "page"), { first: 3, last: 3 });
});

test("two side by side turn one page at a time, 1–2 → 2–3 → 3–4, and end on the last pair (answer 3а)", () => {
    assert.deepEqual(viewPages(turnedTo(1, 1, 4, "two"), 4, "two"), { first: 2, last: 3 });
    assert.deepEqual(viewPages(turnedTo(2, 1, 4, "two"), 4, "two"), { first: 3, last: 4 });
    assert.equal(turnedTo(3, 1, 4, "two"), 3, "no view after the last pair");
    assert.equal(viewStart(4, 4, "two"), 3, "the last page shows in the last pair");
    assert.deepEqual(viewPages(1, 1, "two"), { first: 1, last: 1 }, "a piece of one page shows it alone");
});

test("a tap turns only within the zone at either edge of the screen", () => {
    assert.equal(edgeTurn(10, 834, 44), -1);
    assert.equal(edgeTurn(43.9, 834, 44), -1);
    assert.equal(edgeTurn(44, 834, 44), 0, "a tap beyond the zone is a tap on the page");
    assert.equal(edgeTurn(417, 834, 44), 0);
    assert.equal(edgeTurn(800, 834, 44), 1);
});

test("a view taller than the room scrolls within itself by the room, then turns to the top of the next («По ширине»)", () => {
    assert.deepEqual(withinView(0, 700, 400, 1), { turn: 0, top: 400 }, "the rest of the page first, no further than its end");
    assert.deepEqual(withinView(400, 700, 400, 1), { turn: 1, top: 0 }, "after its end, the top of the next");
    assert.deepEqual(withinView(0, 300, 1000, 1), { turn: 0, top: 300 });
    assert.deepEqual(withinView(400, 700, 400, -1), { turn: 0, top: 0 });
    assert.deepEqual(withinView(0, 700, 400, -1), { turn: -1, top: 400 }, "back from its top, the end of the one before");
});

test("with the roll's drawer over the foot of a page, forward first shows what lies under the drawer, then turns", () => {
    // A page that fits the 1000 px view, the drawer 300 px high: the page scrolls up to 300, by the 700 px above the drawer.
    assert.deepEqual(withinView(0, 700, 300, 1), { turn: 0, top: 300 });
    assert.deepEqual(withinView(300, 700, 300, 1), { turn: 1, top: 0 });
    // A page 2000 px high with the drawer: by the room above the drawer, not by the view's whole height.
    assert.deepEqual(withinView(0, 700, 1300, 1), { turn: 0, top: 700 });
    assert.deepEqual(withinView(700, 700, 1300, 1), { turn: 0, top: 1300 });
});

test("a page that fits the room turns at once, and a turn by nothing keeps the view where it is", () => {
    assert.deepEqual(withinView(0, 700, 0, 1), { turn: 1, top: 0 });
    assert.deepEqual(withinView(0, 700, -20, -1), { turn: -1, top: 0 });
    assert.deepEqual(withinView(120, 700, 400, 0), { turn: 0, top: 120 });
});

test("back at the chosen size, the view nearest the middle of the room comes back", () => {
    assert.equal(nearestView([417, 1251, 2085], 417), 1);
    assert.equal(nearestView([-417, 417, 1251], 300), 2);
    assert.equal(nearestView([-900, -60, 800], 417), 3);
});
