// How far apart the systems stand for the signs by hand over them (canvas F-25; #1253): Scripts/score/sign-room.ts.
//   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { otherRooms, roomsFor } from "../../src/shared/wwwroot/js/score/sign-room.js";

const over = (system, left, top) => ({ system, box: { left, top, right: left + 50, bottom: top + 28 } });
/** A low note over the second system's start, and the staves of the first. */
const above = (system) => (system === 1 ? [{ left: 0, top: 100, right: 500, bottom: 180 }, { left: 110, top: 150, right: 120, bottom: 210 }] : []);

test("a system goes down by what a sign over it lacks, clear of what hangs there", () => {
    assert.deepEqual(roomsFor([over(1, 100, 190)], above, [], 2), [0, 210 + 2 - 190]);
    assert.deepEqual(roomsFor([over(1, 300, 190)], above, [], 2), [0, 0], "beside the low note there is room");
    assert.deepEqual(roomsFor([over(1, 300, 170), over(1, 100, 205)], above, [], 2), [0, 12], "for the one that lacks most");
    assert.deepEqual(roomsFor([over(0, 100, 10)], above, [], 2), [0], "nothing over the first system here");
});

test("the room is told from where the systems stand now, the same however often it is asked", () => {
    const stood = roomsFor([over(1, 100, 190)], above, [], 2);
    assert.deepEqual(roomsFor([over(1, 100, 190 + stood[1])], above, stood, 2), stood);
    assert.equal(otherRooms(stood, []), true);
    assert.equal(otherRooms([0, 22.3], stood), false, "rounding is no other room");
});

test("a system with no sign left stands as engraved again", () => {
    const none = roomsFor([], above, [0, 22], 2);
    assert.deepEqual(none, [0, 0]);
    assert.equal(otherRooms(none, [0, 22]), true);
});
