// How the page writes a bar address (kit «Полка», «Такты числами»; Andrei, 22.12): Scripts/score/bar-numerals.ts, the
// page's copy of Swift's `barsSpan`, by the table of cases tests/contracts/bar-text.json that BarCaptionsTests.swift and
// music-core's BarTextTests.cs check too.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { barsSpan } from "../../src/shared/wwwroot/js/score/bar-numerals.js";

test("every span of the shared table is written as the app and music-core write it", () => {
    const table = JSON.parse(readFileSync(new URL("../contracts/bar-text.json", import.meta.url), "utf8"));
    for (const { first, last, pickupBeat, screen } of table.spans) {
        assert.equal(barsSpan(first, last, pickupBeat), screen);
    }
});

test("a bar is its number with a point, a stretch has none", () => {
    assert.equal(barsSpan(8, 8, null), "8.");
    assert.equal(barsSpan(5, 8, null), "5–8");
    assert.equal(barsSpan(5, 8, 3), "5–8", "the pickup's beat is written only from the pickup");
});

test("a stretch from the pickup starts at the beat the pickup starts on", () => {
    assert.equal(barsSpan(0, 4, 3), "0.3–4");
    assert.equal(barsSpan(0, 0, 3), "0.", "the pickup alone is its bar");
    assert.equal(barsSpan(0, 4, null), "0–4", "its beat not known");
});
