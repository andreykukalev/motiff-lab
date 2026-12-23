// The keyboard the notes fall on (brief 4.4.9; kit rules, «Полосы на клавиатуре: ноты падают сверху на клавиши»), run in Node
// on the compiled module:   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { KeyLayout, OPENING_WHITES, openingRange, rangeFor, rangeOf, shifted, whitesOf } from "../../src/shared/wwwroot/js/roll/fall-keys.js";
import { isBlackKey } from "../../src/shared/wwwroot/js/roll/roll-model.js";

const C2 = 36, E2 = 40, G5 = 79, E5 = 76;

test("the theme of Für Elise opens on the canvas's keys: twenty-six white ones from great C to g²", () => {
    assert.deepEqual(openingRange(E2, E5), { low: C2, high: G5 });
    assert.equal(whitesOf({ low: C2, high: G5 }), OPENING_WHITES);
});

test("an opening holds every note, ends on white keys and never leaves the piano", () => {
    for (const [lowest, highest] of [[21, 22], [107, 108], [21, 108], [61, 61], [30, 99], [46, 70]]) {
        const range = openingRange(lowest, highest);
        assert.ok(range.low <= lowest && range.high >= highest, `${lowest}…${highest} in ${JSON.stringify(range)}`);
        assert.ok(range.low >= 21 && range.high <= 108 && !isBlackKey(range.low) && !isBlackKey(range.high));
        assert.ok(whitesOf(range) >= OPENING_WHITES);
    }
});

test("another place keeps the keys while they hold its notes, else moves them the least that does", () => {
    const range = openingRange(E2, E5);
    assert.equal(rangeFor(range, 48, 72, false).low, range.low);
    const up = rangeFor(range, 60, 85, false);
    assert.equal(up.high, 86, "up to the white key over c♯³");
    assert.equal(whitesOf(up), OPENING_WHITES);
    assert.deepEqual(rangeFor(range, 21, 108, false), { low: 21, high: 108 }, "all the keys where so many are needed");
    assert.equal(whitesOf(rangeFor(rangeOf(range, 14), 21, 108, true)), 14, "the number the musician chose stays");
});

test("the musician's number of keys stays round the middle, and the keys stop at the piano's ends", () => {
    const two = rangeOf({ low: C2, high: G5 }, 14);
    assert.equal(whitesOf(two), 14);
    assert.ok(two.low > C2 && two.high < G5);
    assert.deepEqual(shifted({ low: C2, high: G5 }, -100).low, 21);
    assert.deepEqual(shifted({ low: C2, high: G5 }, 100).high, 108);
    assert.equal(whitesOf(rangeOf(two, 200)), 52);
    assert.equal(whitesOf(rangeOf(two, 1)), 8);
});

test("the keys fill the width in both orientations, a black one on the line between its neighbours", () => {
    for (const width of [1194, 834]) {
        const keys = new KeyLayout({ low: C2, high: G5 }, 32, width - 32);
        assert.equal(keys.boxes.length, G5 - C2 + 1);
        assert.ok(Math.abs(keys.boxes[0].left - 32) < 1e-9);
        assert.ok(Math.abs(keys.boxes.at(-1).left + keys.white - (width - 32)) < 1e-9);
        assert.ok(Math.abs(keys.centre(37) - keys.boxes[2].left) < 1e-9, "c♯ over the line from c to d");
        for (const pitch of [36, 52, 55, 79]) {
            assert.equal(keys.keyAt(keys.centre(pitch), false), pitch);
        }
        assert.equal(keys.keyAt(keys.centre(61), true), 61);
        assert.equal(keys.keyAt(keys.centre(61) - 1, false), 60, "under the black keys only white ones");
        assert.equal(keys.keyAt(10, false), undefined);
    }
});
