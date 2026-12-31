// Where the sound is on the draft's sheet, which clef stands at its left, and how the sheet goes after the sound (kit
// «Полка», «Дорожки»; canvas DR-21…DR-23): Scripts/score/draft-rows.ts.
import assert from "node:assert/strict";
import { test } from "node:test";

import { Arrival, clefInForce, Following, roomAt, scrollFor, soundAt, turnAt } from "../../src/shared/wwwroot/js/score/draft-rows.js";

const anchors = [{ tick: 0, x: 100, line: 0 }, { tick: 240, x: 140, line: 0 }, { tick: 720, x: 60, line: 1 }];

test("the sound goes evenly from note to note, to a line's end and on from the next line's first note", () => {
    assert.deepEqual(soundAt(anchors, [200, 90], 0), { x: 100, line: 0 });
    assert.deepEqual(soundAt(anchors, [200, 90], 120), { x: 120, line: 0 });
    assert.deepEqual(soundAt(anchors, [200, 90], 480), { x: 170, line: 0 });
    assert.deepEqual(soundAt(anchors, [200, 90], 720), { x: 60, line: 1 });
    assert.deepEqual(soundAt(anchors, [200, 90], 9999), { x: 60, line: 1 });
    assert.equal(soundAt([], [], 0), null);
});

test("in turn, the sound's tick is a tick of the row whose turn it is", () => {
    const turns = [{ variant: "w", onset: 0, end: 720, at: 0 }, { variant: "t", onset: 0, end: 720, at: 720 }, { variant: "w", onset: 720, end: 1440, at: 1440 }];
    assert.deepEqual(turnAt(turns, 0), { variant: "w", tick: 0 });
    assert.deepEqual(turnAt(turns, 720), { variant: "t", tick: 0 });
    assert.deepEqual(turnAt(turns, 1500), { variant: "w", tick: 780 });
    assert.deepEqual(turnAt(turns, 5000), { variant: "w", tick: 1440 }, "past the last one, its end");
    assert.equal(turnAt([], 0), null);
});

test("the player's late words of where it was are not shown, a few at most", () => {
    const arrival = new Arrival();
    assert.ok(arrival.takes(5000), "nothing is expected");
    arrival.expect(900);
    assert.deepEqual([5000, 5016, 910, 5000].map((tick) => arrival.takes(tick)), [false, false, true, true]);
    arrival.expect(900);
    assert.deepEqual([1, 2, 3, 4, 5, 6].map(() => arrival.takes(5000)), [false, false, false, false, false, true], "it is not where it was led: shown all the same");
});

test("the clef that stands is the last one that went past the edge", () => {
    assert.equal(clefInForce([10, 300, 700], 40), 0);
    assert.equal(clefInForce([10, 300, 700], 301), 1);
    assert.equal(clefInForce([10, 300, 700], 5), 0);
    assert.equal(clefInForce([], 40), 0);
});

const room = { from: 100, to: 500 };

test("the sound past the right edge brings its bar to the clef; in view the sheet stays", () => {
    const following = new Following();
    assert.equal(following.target(300, 280, room, 0), null);
    assert.equal(following.target(501, 480, room, 0), 480);
    assert.equal(following.target(20, 10, room, 0), 10, "the round begins again");
});

test("moved by hand the sheet waits until the sound is in view again, or Play is pressed", () => {
    const following = new Following();
    following.byHand(1000);
    assert.equal(following.target(600, 580, room, 1100), null);
    assert.equal(following.target(600, 580, room, 9000), null, "however long it takes");
    assert.equal(following.target(300, 280, room, 9100), null, "in view: from here on it follows");
    assert.equal(following.target(501, 480, room, 9200), 480);
    following.byHand(10000);
    following.restart();
    assert.equal(following.target(501, 480, room, 10001), 480);
});

test("a flick still going is the hand's, with the sound in view too", () => {
    const following = new Following();
    following.byHand(0);
    for (const now of [150, 300, 450]) following.scrolled(now);
    assert.equal(following.target(300, 280, room, 500), null);
    assert.equal(following.target(600, 580, room, 600), null, "the sheet went away from the sound");
});

test("led after the sound, its bar begins right after the clef that stands, never under it", () => {
    const [notes, clef] = [32, 35];
    for (const bar of [215.4, 640, 1200.9]) {
        const scroll = scrollFor(bar, false, clef);
        assert.ok(notes + bar - scroll >= notes + clef, "on the screen it is past the clef");
        assert.equal(new Following().target(bar, bar, roomAt(scroll, 320, notes, clef), 0), null, "and stays there");
    }
    assert.equal(scrollFor(54, true, clef), 0, "the start of the row shows with its meter");
});
