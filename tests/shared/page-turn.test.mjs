// Tests for «Вид страницы»'s turning rules (decision record 0036 section 3, the spec score-reading section 4), run in Node
// on the compiled modules:   dotnet build src/shared && node --test tests/shared
// The rules both copies keep (this module and the PDF's PdfTurn in Swift) are checked by one case table,
// tests/contracts/page-turn.json, which PdfPagingTests.swift runs against the Swift copy.

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import * as turns from "../../src/shared/wwwroot/js/score/page-turn.js";

const table = JSON.parse(readFileSync(new URL("../contracts/page-turn.json", import.meta.url), "utf8"));

test("every case of the shared table: the notes' rules answer as the PDF's do", () => {
    const shared = ["pagesPerView", "viewStart", "turnedTo", "viewPages", "edgeTurn", "withinView", "halfLine", "aheadCut", "aheadStep"];
    assert.deepEqual([...new Set(table.cases.map((entry) => entry.fn))].sort(), [...shared].sort(), "each shared rule has its cases");
    for (const entry of table.cases) {
        assert.deepEqual(turns[entry.fn](...entry.args), entry.expect, `${entry.fn}(${entry.args.join(", ")})${entry.why ? `: ${entry.why}` : ""}`);
    }
});

test("the page reads only the views it knows; anything else is the continuous document at a page's size", () => {
    assert.deepEqual(turns.pageViewOf({ turning: "pages", size: "two", ahead: true }), { turning: "pages", size: "two", ahead: true });
    assert.deepEqual(turns.pageViewOf({ turning: "pages", size: "width" }), { turning: "pages", size: "width", ahead: false });
    assert.deepEqual(turns.pageViewOf({ turning: "book", size: "huge", ahead: "yes" }), { turning: "scroll", size: "page", ahead: false });
    assert.deepEqual(turns.pageViewOf(null), { turning: "scroll", size: "page", ahead: false });
});

test("back at the chosen size, the view nearest the middle of the room comes back", () => {
    assert.equal(turns.nearestView([417, 1251, 2085], 417), 1);
    assert.equal(turns.nearestView([-417, 417, 1251], 300), 2);
    assert.equal(turns.nearestView([-900, -60, 800], 417), 3);
});

test("the row rests on another view only when the player moved it; a scroll nobody made keeps the view shown", () => {
    assert.equal(turns.restingView(3, 2, true), 3, "a finger or a wheel moved the row: the nearest view");
    assert.equal(turns.restingView(1, 2, false), 2, "the browser snapped the row after a turn of the iPad: the view shown");
    assert.equal(turns.restingView(2, 2, false), 2);
});

// The notes' page only: the PDF does not play, so the rule has no Swift copy (spec §4.1, «При игре приложение листает само»).
test("playing, one page shows the next one's top half in its lower half, then the next page whole", () => {
    const one = { first: 2, half: false };
    assert.deepEqual(turns.followed(one, 2, false, 4, "page", true), { first: 2, half: false }, "the upper half: the page whole");
    assert.deepEqual(turns.followed(one, 2, true, 4, "page", true), { first: 2, half: true }, "the lower half: the next page's top over the top");
    assert.deepEqual(turns.followed({ first: 2, half: true }, 3, false, 4, "page", true), { first: 3, half: false }, "on the next page: it whole");
    assert.deepEqual(turns.followed(one, 2, true, 4, "page", false), { first: 2, half: false }, "no half where it may not show (off, a loop that comes back)");
    assert.deepEqual(turns.followed({ first: 4, half: false }, 4, true, 4, "page", true), { first: 4, half: false }, "the last page has no next");
    assert.deepEqual(turns.followed({ first: 1, half: false }, 1, true, 1, "page", true), { first: 1, half: false }, "a piece of one page");
});

// The notes' page only: the PDF's view, which no screen of 2.0 shows, keeps its half with a page whole (PdfTurn).
test("the half page ahead parts what shows: the page whole in the room, or the room on the last screen of a page across the width", () => {
    const page = [{ top: 100, bottom: 300 }, { top: 340, bottom: 540 }, { top: 580, bottom: 780 }, { top: 820, bottom: 1020 }, { top: 1060, bottom: 1260 }];
    assert.deepEqual(turns.aheadHalves(page, page, 0, 1360, 0), { line: 560, cut: 560 }, "whole in the room: the gap nearest the page's middle, as before");
    // «По ширине», the page scrolled to its last screen: a room 700 high shows 660 to 1360 of it.
    assert.deepEqual(turns.aheadHalves(page, page, 660, 1360, 660), { line: 1040, cut: 980 },
        "the gap nearest the room's middle (1010), not the page's (680); the next page's first system, 660 lower where it shows, ends above it, its second would be cut");
    assert.deepEqual(turns.aheadHalves(page, [{ top: 100, bottom: 500 }], 660, 1360, 660), null, "the next page's first system would be cut by the line: the page turns whole");
    assert.deepEqual(turns.aheadHalves(page, page, 1100, 1360, 1100), null, "one system in the room: nothing parts there, though the page has gaps above");
    assert.deepEqual(turns.aheadHalves(page, page, 700, 1000, 700), { line: 800, cut: 800 }, "two systems the room's edges cut still part; the next page's paper above its first system shows down to the line");
});

test("playing, two side by side shift by one page once the music is on the right one", () => {
    assert.deepEqual(turns.followed({ first: 1, half: false }, 1, true, 4, "two", true), { first: 1, half: false }, "the left page: the pair stays");
    assert.deepEqual(turns.followed({ first: 1, half: false }, 2, false, 4, "two", true), { first: 2, half: false }, "the right page: 1–2 → 2–3 (answer 3а)");
    assert.deepEqual(turns.followed({ first: 3, half: false }, 4, false, 4, "two", true), { first: 3, half: false }, "the last pair stays");
});

test("a jump in the music (a repeat, a loop, a da capo) shows the page it lands on whole", () => {
    assert.deepEqual(turns.followed({ first: 3, half: true }, 1, false, 4, "page", true), { first: 1, half: false }, "back to page 1");
    assert.deepEqual(turns.followed({ first: 3, half: false }, 1, true, 4, "page", true), { first: 1, half: true }, "into page 1's lower half: as it would have been reached");
    assert.deepEqual(turns.followed({ first: 3, half: false }, 1, false, 4, "two", true), { first: 1, half: false });
    assert.deepEqual(turns.followed({ first: 1, half: false }, 3, false, 4, "width", false), { first: 3, half: false }, "«По ширине» turns to the page too");
});

test("a place is out of sight beside the view across the row or under the half: the playhead's chip, the selection's menu (E-score-21, 26)", () => {
    // Page 2 in view, from 834 px across the row; page 2's half shows down to 500 px.
    const none = () => false;
    const half = (page, top) => page === 2 && top < 500;
    const at = (x, page, top = 100) => ({ x, page, top });
    assert.equal(turns.outOfSight([at(1000, 2)], 834, 834, none), false, "in the view");
    assert.equal(turns.outOfSight([at(834, 2), at(1668, 2)], 834, 834, none), false, "on the view's edges");
    assert.equal(turns.outOfSight([at(300, 1)], 834, 834, none), true, "on the page before, beside the view");
    assert.equal(turns.outOfSight([at(1900, 3)], 834, 834, none), true, "on the page after");
    assert.equal(turns.outOfSight([at(300, 1), at(1000, 2)], 834, 834, none), false, "across two pages: its end shows");
    assert.equal(turns.outOfSight([at(1000, 2)], 834, 834, half), true, "under the next page's top half");
    assert.equal(turns.outOfSight([at(1000, 2, 700)], 834, 834, half), false, "below the half, in the page's end");
    assert.equal(turns.outOfSight([at(1000, 2), at(1000, 2, 700)], 834, 834, half), false, "one system under the half, one below: in sight");
    assert.equal(turns.outOfSight([], 834, 834, half), false, "nothing to put away");
});
