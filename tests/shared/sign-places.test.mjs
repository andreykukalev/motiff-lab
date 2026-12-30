// «Знаки» (canvas IN-31; Scripts/score/sign-places.ts): what of the notes a sign's picture shows, and which sign a tap means.
// Run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { cutRound, signUnder } from "../../src/shared/wwwroot/js/score/sign-places.js";

const box = (left, right, top, bottom) => ({ left, right, top, bottom });
const MOST = { width: 92, height: 72 };

test("a picture shows the notes round a sign, larger than they are, never beyond its place", () => {
    const small = cutRound(box(100, 108, 50, 62), 8, MOST);
    assert.deepEqual([small.left, small.top, small.zoom], [88, 38, 1.6]);
    assert.ok(small.width * small.zoom <= MOST.width && small.height * small.zoom <= MOST.height);
    const slur = cutRound(box(100, 700, 50, 70), 8, MOST);
    assert.deepEqual([slur.left, slur.zoom, slur.width], [88, 0.5, 184], "a long one shows its start, no smaller than half");
});

test("a tap means the sign it is on or beside, half a touch target away at most, a small one before a long one", () => {
    const never = () => false;
    const signs = [{ sign: "sharp", box: box(100, 108, 50, 62) }, { sign: "crescendo", box: box(60, 300, 52, 66) }];
    assert.equal(signUnder(signs, 105, 60, 22, never).sign, "sharp");
    assert.equal(signUnder(signs, 200, 60, 22, never).sign, "crescendo", "a long flat one by its box");
    assert.equal(signUnder(signs, 400, 60, 22, never), null);
});

test("a sign both wide and tall, a slur, has other notes in its box: only a tap by its ink means it", () => {
    const slur = [{ sign: "slur", box: box(0, 300, 0, 100) }];
    const ink = (_, x, y) => Math.abs(y - 10) < 1 && x < 300;
    assert.equal(signUnder(slur, 150, 25, 22, ink)?.sign, "slur");
    assert.equal(signUnder(slur, 150, 80, 22, ink), null);
});
