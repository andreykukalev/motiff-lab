// The sheet of notes over «Падающие ноты» (Scripts/score/fall-sheet.ts; behavior.md, 4.4.9): which line is the upper of the two, and how wide
// the sheet is in what room. Run in Node on the compiled output:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import test from "node:test";

const { fallStops, shareIn, upperLine } = await import("../../src/shared/wwwroot/js/score/fall-sheet.js");

test("two lines are as wide as they fit, from the smallest sheet to the whole width, and one line is as wide as the screen", () => {
    const stops = fallStops({ line: 0.2, edge: 0.25, two: 0.4, highest: 0.45 }, 0.88);
    const share = (room) => Math.round(shareIn(room, stops) * 1000) / 1000;
    assert.equal(share(0.6), 1, "more room than two need");
    assert.equal(share(0.4), 1);
    assert.equal(share(0.376), 0.94);
    assert.equal(share(0.352), 0.88);
    assert.equal(share(0.3), 0.88, "a pair higher than the room is no larger for it");
    assert.equal(share(0.22), 0.88, "an edge of the second line is left");
    assert.equal(share(0.21), 0.94, "from there to one line it grows evenly");
    assert.equal(share(0.2), 1);
    assert.equal(share(0.1), 1);
    assert.equal(shareIn(0.1, fallStops({ line: 0.39, edge: 0.4, two: 0.4, highest: 0.4 }, 0.88)), 0.88, "a line as high as two: no way to one");
});

test("the upper line is the cursor's while it is whole in view, else the first whole one, else the nearest to the middle", () => {
    const lines = [0, 100, 200, 300].map((top) => ({ top, bottom: top + 80 }));
    assert.equal(upperLine(lines, 2, 50, 400, 2), 2);
    assert.equal(upperLine(lines, 0, 50, 400, 2), 1, "the cursor's is cut");
    assert.equal(upperLine(lines, -1, 101, 400, 2), 1, "cut by less than the slack");
    assert.equal(upperLine(lines, -1, 110, 190, 2), 1, "none whole");
});
