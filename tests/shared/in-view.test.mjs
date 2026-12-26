// What the page scrolls to as the sound goes on (Scripts/layout/in-view.ts): the system of «Ноты крупно» the cursor is in, and
// the row of the two hands' rhythm.
//   node --test tests/shared   (after a build: the module is the compiled wwwroot/js)

import assert from "node:assert/strict";
import { test } from "node:test";

import { Following, scrollToShow } from "../../src/shared/wwwroot/js/layout/in-view.js";

test("a part wholly seen leaves the scroll as the musician has it", () => {
    assert.equal(scrollToShow({ top: 100, bottom: 200 }, 0, 200), undefined);
    assert.equal(scrollToShow({ top: 100, bottom: 200 }, 100, 100), undefined, "to the pixel");
});

test("a part cut at the foot, or scrolled past, comes to the top", () => {
    assert.equal(scrollToShow({ top: 100, bottom: 201 }, 0, 200), 100);
    assert.equal(scrollToShow({ top: 100, bottom: 200 }, 101, 400), 100);
});

test("a part higher than the view shows its top", () => {
    assert.equal(scrollToShow({ top: 300, bottom: 900 }, 0, 200), 300);
});

test("following the sound the view moves once for a part, and again when it has another room", () => {
    const following = new Following();
    const system = { top: 200, bottom: 350 };
    assert.equal(following.to(system, 0, 400), undefined, "wholly seen");
    assert.equal(following.to(system, 0, 300), undefined, "the musician scrolls it away: it stays so");
    following.forget();
    assert.equal(following.to(system, 0, 300), 200, "the room became lower");
});
