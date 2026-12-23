// The rules every way of selecting on the score shares (#511 sections 2 and 6.3): Scripts/selection/selection-gesture.ts.
// Run in Node on the compiled output:   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { editedRange, handlesShown, nextGestureId, snapEdge, staleGesture } from "../../src/shared/wwwroot/js/selection/selection-gesture.js";

const selection = { start: 1920, end: 5760 };
const bars = [0, 1920, 3840, 5760, 7680, 9600];

test("an edge moves as far as the pointer, to the nearest barline, never onto or past the other edge", () => {
    assert.deepEqual(editedRange(selection, "end", 5000, 7000, bars), { start: 1920, end: 7680 });
    assert.deepEqual(editedRange(selection, "start", 2000, 9000, bars), { start: 3840, end: 5760 });
});

test("every gesture has its own name, so the owner keeps each as one step", () => {
    assert.notEqual(nextGestureId(), nextGestureId());
});

test("an edge snaps by the share of the bar it covers: under half back, half or more on (#521 3)", () => {
    // Bars of 1920 ticks: the end edge 40 % into the next bar goes back, 60 % goes on, exactly 50 % goes on.
    assert.equal(snapEdge(bars, "end", 5760 + 768), 5760);
    assert.equal(snapEdge(bars, "end", 5760 + 1152), 7680);
    assert.equal(snapEdge(bars, "end", 5760 + 960), 7680, "at exactly half the end takes the bar");
    // The start edge covers a bar from its end: 40 % of it covered stays out, 60 % takes it, exactly half takes it.
    assert.equal(snapEdge(bars, "start", 1920 - 768), 1920);
    assert.equal(snapEdge(bars, "start", 1920 - 1152), 0);
    assert.equal(snapEdge(bars, "start", 1920 - 960), 0, "at exactly half the start takes the bar");
    assert.equal(snapEdge([], "end", 100), undefined);
    assert.deepEqual(editedRange(selection, "end", 5000, 5000 + 960, bars), { start: 1920, end: 7680 }, "the score's edges follow the same rule");
    assert.deepEqual(editedRange(selection, "start", 2000, 2000 - 960, bars), { start: 0, end: 5760 });
});

test("under the modes only Select shows the selection's handles; before them they always show (#543 4.2)", () => {
    assert.equal(handlesShown("select"), true);
    for (const mode of ["navigate", "edit", "pen"]) {
        assert.equal(handlesShown(mode), false, mode);
    }
    assert.equal(handlesShown(null), true);
    assert.equal(handlesShown(undefined), true);
});

test("a primary press of the same pointer type ends a gesture whose end was lost; another kind of pointer does not (#543 9)", () => {
    assert.equal(staleGesture({ pointerType: "pen" }, { pointerType: "pen", isPrimary: true }), true, "one pen: its new press means the old one lifted");
    assert.equal(staleGesture({ pointerType: "touch" }, { pointerType: "touch", isPrimary: true }), true, "a first finger with none down");
    assert.equal(staleGesture({ pointerType: "touch" }, { pointerType: "touch", isPrimary: false }), false, "a second finger beside the first");
    assert.equal(staleGesture({ pointerType: "pen" }, { pointerType: "touch", isPrimary: true }), false, "a finger beside the pen");
    assert.equal(staleGesture({ pointerType: "mouse" }, { pointerType: "mouse", isPrimary: true }), true);
});
