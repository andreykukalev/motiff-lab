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
    const shared = ["pagesPerView", "viewStart", "turnedTo", "viewPages", "edgeTurn", "withinView"];
    assert.deepEqual([...new Set(table.cases.map((entry) => entry.fn))].sort(), [...shared].sort(), "each shared rule has its cases");
    for (const entry of table.cases) {
        assert.deepEqual(turns[entry.fn](...entry.args), entry.expect, `${entry.fn}(${entry.args.join(", ")})${entry.why ? `: ${entry.why}` : ""}`);
    }
});

test("the page reads only the views it knows; anything else is the continuous document at a page's size", () => {
    assert.deepEqual(turns.pageViewOf({ turning: "pages", size: "two" }), { turning: "pages", size: "two" });
    assert.deepEqual(turns.pageViewOf({ turning: "pages", size: "width" }), { turning: "pages", size: "width" });
    assert.deepEqual(turns.pageViewOf({ turning: "book", size: "huge" }), { turning: "scroll", size: "page" });
    assert.deepEqual(turns.pageViewOf(null), { turning: "scroll", size: "page" });
});

test("back at the chosen size, the view nearest the middle of the room comes back", () => {
    assert.equal(turns.nearestView([417, 1251, 2085], 417), 1);
    assert.equal(turns.nearestView([-417, 417, 1251], 300), 2);
    assert.equal(turns.nearestView([-900, -60, 800], 417), 3);
});
