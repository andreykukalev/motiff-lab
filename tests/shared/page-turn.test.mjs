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


test("the selection's menu goes while its selection is out of sight across the pages or under the half (E-score-26)", () => {
    const band = (left, top, width = 200, height = 60) => ({ left, right: left + width, top, bottom: top + height });
    const half = { left: 16, right: 818, top: 16, bottom: 500 };
    assert.equal(turns.outOfSight([band(100, 100)], 834, null), false, "in the view");
    assert.equal(turns.outOfSight([band(-734, 100)], 834, null), true, "on the page before, beside the view");
    assert.equal(turns.outOfSight([band(934, 100)], 834, null), true, "on the page after");
    assert.equal(turns.outOfSight([band(-734, 100), band(100, 100)], 834, null), false, "two side by side: its end shows");
    assert.equal(turns.outOfSight([band(100, 100)], 834, half), true, "under the next page's top half");
    assert.equal(turns.outOfSight([band(100, 700)], 834, half), false, "below the half, in the page's end");
    assert.equal(turns.outOfSight([band(100, 460)], 834, half), false, "across the half's line: partly in sight");
    assert.equal(turns.outOfSight([], 834, half), false, "no selection drawn: nothing to put away");
});
