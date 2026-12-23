// How the page writes a bar address (kit «Полка», «Такты числами»; Andrei, 22.12 and 23.12): Scripts/score/bar-numerals.ts,
// the page's copy of Swift's `BarSpan`, by the table of cases tests/contracts/bar-text.json that BarCaptionsTests.swift and
// music-core's BarTextTests.cs check too.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { stretchSpan } from "../../src/shared/wwwroot/js/score/bar-numerals.js";

const table = JSON.parse(readFileSync(new URL("../contracts/bar-text.json", import.meta.url), "utf8"));

/** The bars of a piece as the app tells them (`PhraseSignsModel.numberedBars`). */
function barsOf({ meter: [count, unit], pickupTicks, end }) {
    const beat = 1920 / unit;
    const bars = pickupTicks > 0 ? [{ at: 0, bar: 0, beat, lead: count * beat - pickupTicks }] : [];
    for (let at = pickupTicks, bar = 1; at < end; at += count * beat, bar++) {
        bars.push({ at, bar, beat, lead: 0 });
    }
    return bars;
}

test("every stretch of the shared table is written as the app and music-core write it", () => {
    for (const piece of table.places) {
        for (const { onset, end, screen } of piece.stretches) {
            assert.equal(stretchSpan(barsOf(piece), onset, end, piece.end), screen, `${piece.why}: ${onset}–${end}`);
        }
    }
});

test("a pickup between two beats is written with its fraction", () => {
    for (const { meter, pickupTicks, fromPickupToBar4, why } of table.pickups) {
        const bar = (meter[0] * 1920) / meter[1];
        const piece = { meter, pickupTicks, end: pickupTicks + 8 * bar };
        assert.equal(stretchSpan(barsOf(piece), 0, pickupTicks + 4 * bar, piece.end), fromPickupToBar4, why);
    }
});

test("every fraction of the shared table is written by its sign", () => {
    const bars = [{ at: 0, bar: 1, beat: 480, lead: 0 }, { at: 1920, bar: 2, beat: 480, lead: 0 }];
    for (const { of: [part, count], sign } of table.fractions) {
        assert.equal(stretchSpan(bars, (480 * part) / count, 3840, 3840), `1.1${sign}–2`);
    }
});

test("a stretch the bars do not hold is not written", () => {
    assert.equal(stretchSpan([], 0, 1920, 1920), "");
});
