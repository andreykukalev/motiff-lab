// Bars engraved on their own, and the frame round those whose notes differ (canvas F-07, B-21; brief 4.3.18, 4.6.8):
// Scripts/score/excerpt.ts.
import assert from "node:assert/strict";
import { test } from "node:test";

import { framedBars, frames } from "../../src/shared/wwwroot/js/score/excerpt.js";

const bars = [0, 100, 200, 300].map((x) => ({ x, y: 20, width: 100, height: 60 }));
const system = { x: 0, y: 10, width: 400, height: 80 };

test("the bars to frame are those the excerpt has, each once, in order", () => {
    assert.deepEqual(framedBars("3,1,3", 4), [1, 3]);
    assert.deepEqual(framedBars("4,7", 4), []);
    assert.deepEqual(framedBars("", 4), []);
    assert.deepEqual(framedBars(undefined, 4), []);
    assert.deepEqual(framedBars("x,-1,2", 4), [2]);
});

test("a bar's frame is as wide as the bar and as high as its system, with the pad over and under", () => {
    assert.deepEqual(frames([2], bars, () => system, 4), [{ x: 200, y: 6, width: 100, height: 88 }]);
});

test("neighbours on a system share one frame; bars apart have their own", () => {
    assert.deepEqual(frames([1, 2], bars, () => system, 0), [{ x: 100, y: 10, width: 200, height: 80 }]);
    assert.deepEqual(frames([0, 2], bars, () => system, 0), [{ x: 0, y: 10, width: 100, height: 80 }, { x: 200, y: 10, width: 100, height: 80 }]);
});

test("neighbours on two systems are framed on each", () => {
    const second = { x: 0, y: 200, width: 400, height: 80 };
    const broken = [bars[0], bars[1], { x: 0, y: 210, width: 150, height: 60 }, { x: 150, y: 210, width: 150, height: 60 }];
    assert.deepEqual(frames([1, 2], broken, (index) => (index < 2 ? system : second), 0), [
        { x: 100, y: 10, width: 100, height: 80 },
        { x: 0, y: 200, width: 150, height: 80 },
    ]);
});
