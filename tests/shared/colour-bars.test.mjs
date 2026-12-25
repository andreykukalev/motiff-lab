// The pen's colour bars (v0.10, finding 31, Scripts/score/colour-bars.ts): a tap on a note colours the beats round it, as
// Select's tap takes them.
import assert from "node:assert/strict";
import { test } from "node:test";

import { noteUnit } from "../../src/shared/wwwroot/js/score/colour-bars.js";

const beats = [0, 480, 960, 1440, 1920, 2400];

test("a note colours the beats round it: from the line at or before its onset to the line at or after its end", () => {
    assert.deepEqual(noteUnit(600, 840, beats), { start: 480, end: 960 }, "an eighth inside beat 2");
    assert.deepEqual(noteUnit(480, 1440, beats), { start: 480, end: 1440 }, "a half note on its beats");
    assert.deepEqual(noteUnit(900, 1100, beats), { start: 480, end: 1440 }, "across a beat line, both beats");
    assert.equal(noteUnit(2500, 2600, beats), undefined, "no line after it");
});
