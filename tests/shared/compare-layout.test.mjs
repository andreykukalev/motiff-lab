// Where two places compared stand (Scripts/score/compare-layout.ts; canvas F-07, F-21): whole where they fit, else their same bars
// folded, and the words of the differences on no other words and off the second row's name.
//   node --test tests/shared   (after `dotnet build src/shared`)

import assert from "node:assert/strict";
import { test } from "node:test";
import { layOut, stacked } from "../../src/shared/wwwroot/js/score/compare-layout.js";

/** Ten bars of a hundred pixels after a clef of fifty; the first four and the bars 6–8 may be folded. */
const COLUMNS = Array.from({ length: 10 }, (_, bar) => ({ left: 50 + bar * 100, right: 150 + bar * 100 }));
const FOLDS = [{ from: 0, to: 3, opening: 40 }, { from: 6, to: 8, opening: 40 }];
const limits = (room) => ({ room, tile: 100, gap: 10, least: 0.8, most: 1.25 });

test("places that fit stand whole, no larger and no smaller than the notes may be", () => {
    const wide = layOut(COLUMNS, FOLDS, new Set(), limits(2000));
    assert.equal(wide.scale, 1.25);
    assert.deepEqual(wide.bars, COLUMNS.map((column) => column.left * 1.25));
    assert.deepEqual(wide.tiles, [null, null]);
    assert.equal(layOut(COLUMNS, FOLDS, new Set(), limits(840)).scale, 0.8, "just fits");
});

test("where they do not fit, the same bars fold and the rest goes on after its clef", () => {
    const layout = layOut(COLUMNS, FOLDS, new Set(), limits(720));
    // Two tiles with their gaps leave 480 for three bars and two openings: 380 of the engraving.
    assert.equal(layout.scale, 1.25);
    assert.deepEqual(layout.tiles, [0, 110 + 50 + 250 + 10]);
    assert.deepEqual(layout.bars, [null, null, null, null, 160, 285, null, null, null, 580]);
    assert.ok(layout.width <= 720);
});

test("a tile touched unfolds alone, and what does not fit then goes on to the side", () => {
    const layout = layOut(COLUMNS, FOLDS, new Set([0]), limits(600));
    assert.deepEqual(layout.tiles.map((tile) => tile === null), [true, false]);
    assert.equal(layout.bars[0], 40, "after its own clef");
    assert.equal(layout.scale, 0.8);
    assert.ok(layout.width > 600);
});

test("words stand at the middle of their frame, higher where they would cover others or the row's name", () => {
    const words = [{ middle: 60, width: 80 }, { middle: 300, width: 100 }, { middle: 380, width: 100 }, { middle: 990, width: 100 }];
    assert.deepEqual(stacked(words, 120, 1000, 8), [{ left: 20, level: 1 }, { left: 250, level: 0 }, { left: 330, level: 1 }, { left: 900, level: 0 }]);
    assert.deepEqual(stacked([], 120, 1000, 8), []);
});
