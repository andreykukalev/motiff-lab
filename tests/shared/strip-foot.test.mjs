// The open whole-piece strip never covers the line with the cursor (Andrei's answer 5 of 23.12; canvas F-11; the rule:
// src/shared/Scripts/score/strip-foot.ts): the notes go up by a system. Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";
import { clearOfFoot } from "../../src/shared/wwwroot/js/score/strip-foot.js";

/** Five systems of 120 with 40 between them, from 60 down the page. */
const lines = [0, 1, 2, 3, 4].map((index) => ({ top: 60 + index * 160, bottom: 180 + index * 160 }));
/** A view of 834 with the strip open over 140 of its foot: what is above it ends at 694. */
const view = (top = 0, covered = 140, height = 834) => ({ top, height, covered });

test("a line the strip covers goes above it, a system starting at the view's top", () => {
    // The last line ends at 820; 126 is the least the notes go up, and the second system starts where the first ends.
    assert.equal(clearOfFoot(lines, 4, view()), 180);
    assert.ok(lines[4].bottom - 180 <= 694, "wholly above the strip");
});

test("a line that is clear of the strip, or not in view at all, leaves the notes where they are", () => {
    assert.equal(clearOfFoot(lines, 3, view()), null, "it ends at 660");
    assert.equal(clearOfFoot(lines, 4, view(0, 0)), null, "the strip is thin");
    assert.equal(clearOfFoot(lines, 4, view(-200)), null, "below the view: the notes are not taken to it");
    assert.equal(clearOfFoot(lines, 0, view(400)), null, "above it");
    assert.equal(clearOfFoot(lines, 9, view()), null, "no such line");
});

test("the notes go up again from where they stand, and never past the cursor's own line", () => {
    assert.equal(clearOfFoot(lines, 4, view(0, 300)), 340, "a higher strip, another system up");
    assert.equal(clearOfFoot(lines, 4, view(0, 760)), 660, "with no room for the line, its own start is at the top");
    assert.equal(clearOfFoot(lines, 0, { top: 0, height: 200, covered: 100 }), 60, "the first line from its own top");
});

test("systems that overlap start where the next begins, so its notes above the staves are not cut", () => {
    const tight = [{ top: 0, bottom: 210 }, { top: 190, bottom: 400 }, { top: 380, bottom: 600 }];
    assert.equal(clearOfFoot(tight, 2, { top: 0, height: 600, covered: 150 }), 190);
});
