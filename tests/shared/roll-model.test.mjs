// Tests for the notes and bars the falling notes read from music-core's packed answer, run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { HAND_LEFT, HAND_NONE, HAND_RIGHT, RollModel, isBlackKey } from "../../src/shared/wwwroot/js/roll/roll-model.js";
import { rollOf } from "./roll-notes.mjs";

test("notes unpack from the payload in time order with their hands, and bars with their numbers", () => {
    const roll = rollOf([
        { id: "b", onset: 480, length: 480, pitch: 64, hand: HAND_RIGHT },
        { id: "a", onset: 0, length: 960, pitch: 48, hand: HAND_LEFT },
        { id: "c", onset: 480, length: 240, pitch: 60, hand: HAND_NONE },
    ], [[0, 240, 0], [240, 1920, 1]]);
    assert.deepEqual(roll.notes.map((note) => note.id), ["a", "c", "b"]);
    assert.deepEqual(roll.notes[0], { id: "a", onset: 0, end: 960, pitch: 48, hand: HAND_LEFT });
    assert.deepEqual(roll.bars, [{ onset: 0, end: 240, beat: 480, number: 0 }, { onset: 240, end: 2160, beat: 480, number: 1 }]);
    assert.deepEqual(roll.onsets, [0, 480]);
});

test("the notes in a stretch are those that sound in it, also one begun long before", () => {
    const roll = rollOf([
        { id: "long", onset: 0, length: 3840, pitch: 36 },
        { id: "past", onset: 0, length: 960, pitch: 60 },
        { id: "in", onset: 1920, length: 240, pitch: 62 },
        { id: "next", onset: 2880, length: 240, pitch: 64 },
    ]);
    assert.deepEqual(roll.inRange(960, 2880).map((index) => roll.notes[index].id), ["long", "in"]);
    assert.deepEqual(RollModel.fromPayload({ ids: [], notes: [], bars: [] }).inRange(0, 960), []);
});

test("the black keys", () => {
    assert.deepEqual([60, 61, 62, 63, 64, 65, 66].map(isBlackKey), [false, true, false, true, false, false, true]);
});
