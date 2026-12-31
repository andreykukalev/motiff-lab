// The edges of the stretch of a recording beside the draft (kit «Полка»; canvas DR-12): Scripts/score/draft-stretch.ts.
import assert from "node:assert/strict";
import { test } from "node:test";

import { clock, moved, outrun, shareOf, STEP_MS } from "../../src/shared/wwwroot/js/score/draft-stretch.js";

const shown = { from: 1000, to: 9000 };
const stretch = { from: 2000, to: 8000 };

test("an edge stays within what the wave shows and a step from the other, which does not move", () => {
    assert.deepEqual(moved(stretch, "from", 3000.4, shown), { from: 3000, to: 8000 });
    assert.deepEqual(moved(stretch, "from", 0, shown), { from: 1000, to: 8000 });
    assert.deepEqual(moved(stretch, "from", 9000, shown), { from: 8000 - STEP_MS, to: 8000 });
    assert.deepEqual(moved(stretch, "to", 99999, shown), { from: 2000, to: 9000 });
    assert.deepEqual(moved(stretch, "to", 0, shown), { from: 2000, to: 2000 + STEP_MS });
});

test("a moment stands on the wave by its share of what is shown", () => {
    assert.equal(shareOf(5000, shown), 0.5);
    assert.equal(shareOf(0, shown), 0);
    assert.equal(shareOf(10000, shown), 1);
});

test("an edge says its time to a tenth", () => {
    assert.match(clock(12400), /^0:12[.,]4$/);
    assert.match(clock(61999), /^1:01[.,]9$/);
});

test("an answer to an earlier press does not take back the later one", () => {
    const [first, second] = [{ from: 1900, to: 8000 }, { from: 1800, to: 8000 }];
    assert.equal(outrun([first, second], { ...first }), true);
    assert.equal(outrun([first, second], { ...second }), false);
    // Not one of them: what music-core says is so.
    assert.equal(outrun([first, second], stretch), false);
    assert.equal(outrun([], null), false);
});
