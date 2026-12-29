// The keyboard the notes fall on (brief 4.4.9; kit rules, «Полосы на клавиатуре: ноты падают сверху на клавиши»), run in Node
// on the compiled module:   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { KeyLayout, MOST_OCTAVES, octaveAside, octaveRange, octavesFor, rangeFor, shifted, whitesOf } from "../../src/shared/wwwroot/js/roll/fall-keys.js";
import { isBlackKey } from "../../src/shared/wwwroot/js/roll/roll-model.js";

const C2 = 36, E2 = 40, G5 = 79, E5 = 76, B5 = 83;
const fewest = (lowest, highest) => octaveRange(octavesFor(lowest, highest), lowest, highest);

test("the theme of Für Elise needs the canvas's four octaves, from C to B", () => {
    assert.equal(octavesFor(E2, E5), 4);
    assert.deepEqual(fewest(E2, E5), { low: C2, high: B5 });
    assert.deepEqual(fewest(60, 71), { low: 60, high: 71 }, "one octave where the notes keep to it");
    assert.equal(octavesFor(59, 60), 2);
});

test("the octaves hold every note, whatever the number, and never leave the piano", () => {
    for (let lowest = 21; lowest <= 108; lowest++) {
        for (let highest = lowest; highest <= 108; highest++) {
            for (let octaves = octavesFor(lowest, highest); octaves <= 8; octaves++) {
                const range = octaveRange(octaves, lowest, highest);
                const said = `${lowest}…${highest} in ${octaves}: ${JSON.stringify(range)}`;
                assert.ok(range.low <= lowest && range.high >= highest, said);
                assert.ok(range.low >= 21 && range.high <= 108 && !isBlackKey(range.low) && !isBlackKey(range.high), said);
                assert.equal(whitesOf(range), Math.min(52, Math.round(octaves * 7)), said);
                assert.ok(range.low % 12 === 0 || range.low === 21 || range.high === 108, said);
            }
        }
    }
    assert.equal(octavesFor(21, 108), MOST_OCTAVES);
});

test("one octave more is on the side where the notes have less room", () => {
    assert.deepEqual(octaveRange(5, E2, E5), { low: 24, high: B5 }, "e in great C's octave is nearer the edge than e² is to b²");
    assert.deepEqual(octaveRange(2, 69, 71), { low: 60, high: B5 });
});

test("another place keeps the keys while they hold its notes, else shows as many octaves round them, or as many as they need", () => {
    const range = fewest(E2, E5);
    assert.deepEqual(rangeFor(range, 48, 72), range);
    assert.deepEqual(rangeFor(range, 60, 85), { low: 48, high: 95 });
    assert.deepEqual(rangeFor({ low: 60, high: 71 }, 36, 71), { low: 36, high: 71 });
});

test("the keys moved aside stop at the piano's ends", () => {
    assert.equal(shifted({ low: C2, high: B5 }, -100).low, 21);
    assert.equal(shifted({ low: C2, high: B5 }, 100).high, 108);
});

test("the keys moved aside are whole octaves from a C, but for the piano's ends", () => {
    const four = { low: C2, high: B5 };
    assert.deepEqual([1, 3, 4, 7, -4].map((by) => shifted(four, by).low), [36, 36, 48, 48, 24]);
    const walk = (range, higher) => {
        const lows = [];
        for (let next = octaveAside(range, higher); next.low !== range.low; next = octaveAside(range, higher)) {
            lows.push(next.low);
            range = next;
        }
        return lows;
    };
    assert.deepEqual(walk(four, true), [48, 60, 62], "the last ends on the highest C");
    assert.deepEqual(walk(shifted(four, 100), false), [60, 48, 36, 24, 21], "and back on every C");
    assert.deepEqual(walk({ low: 21, high: 67 }, true)[0], 24);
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
