// How the page writes a bar address (kit «Полка», «Такты числами»; Andrei, 22.12): Scripts/score/bar-numerals.ts, the
// page's copy of Swift's `barsSpan` (tests/ipad/MotiffLabTests/BarCaptionsTests.swift holds the same cases).
import assert from "node:assert/strict";
import { test } from "node:test";

import { barsSpan } from "../../src/shared/wwwroot/js/score/bar-numerals.js";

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
