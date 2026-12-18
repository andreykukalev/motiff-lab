// Tests for the playback model's place held to the selection (v0.6.3, #608 item 3), which the roll draws as its blue
// playhead; the score draws one cursor only since 17.12 (playheads.test.mjs). Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { next, viewOf } from "../../src/shared/wwwroot/js/playback/playback-model.js";

test("stopped, a new selection moves the blue playhead with no position coming: the view has it on the selection (#608 3)", () => {
    // The page drew the playheads only when Swift sent a position; stopped, a selection made elsewhere sends none (the
    // position stays, T9–T10), so the blue playhead stayed in the old selection, outside the new band, until Play.
    const stopped = { selection: { start: 960, end: 1920 }, loop: true, tick: 1200, transport: "stopped" };
    assert.equal(viewOf(stopped).blue, 1200);
    const moved = next(stopped, { type: "select", selection: { start: 4800, end: 5760 } });
    assert.equal(moved.state.tick, 1200, "the position does not move");
    assert.ok(moved.steps.every((step) => step.type !== "seek"), "and the engine is not moved: no position report follows");
    assert.equal(viewOf(moved.state).blue, 4800, "yet the blue playhead waits at the new selection's start");
    const cleared = next(moved.state, { type: "select", selection: null });
    assert.equal(viewOf(cleared.state).blue, null, "and goes with the selection");
    const off = next(stopped, { type: "cycle" });
    assert.equal(viewOf({ ...off.state, tick: 2400 }).blue, 1920, "Цикл off, after the selection: at its end");
});
