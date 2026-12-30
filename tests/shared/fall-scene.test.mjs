// What falls onto the keyboard (brief 4.4.9; kit rules, «Полосы на клавиатуре: ноты падают сверху на клавиши»), run in Node on
// the compiled module:   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { KeyLayout } from "../../src/shared/wwwroot/js/roll/fall-keys.js";
import { fallScene, placeNames, placeNumbers } from "../../src/shared/wwwroot/js/roll/fall-scene.js";
import { RollModel } from "../../src/shared/wwwroot/js/roll/roll-model.js";
import { rollOf } from "./roll-notes.mjs";

const keys = new KeyLayout({ low: 36, high: 79 }, 32, 1162);
const view = (more) => ({ span: { start: 0, end: 3840 }, once: false, tick: 0, scale: 0.2, line: 400, keys, lane: { gap: 3, width: 0.62 }, ...more });
const lane = (scene, id) => scene.lanes.find((each) => each.note.id === id);

test("pitch goes across as the keys do, time comes down: a note's lower edge is at the line as it starts, its height its length", () => {
    const roll = rollOf([{ id: "low", onset: 0, length: 480, pitch: 40 }, { id: "high", onset: 960, length: 960, pitch: 73 }]);
    const scene = fallScene(roll, view());
    const low = lane(scene, "low"), high = lane(scene, "high");
    assert.equal(low.bottom, 400);
    assert.equal(low.top, 400 - 96 + 3, "a little short of its end, so that the next stroke shows");
    assert.equal(high.bottom, 400 - 192, "later is higher");
    assert.equal(high.bottom - high.top, 192 - 3);
    assert.ok(high.left > low.left, "a higher note is further right");
    for (const each of [low, high]) {
        assert.ok(Math.abs(each.left + each.width / 2 - keys.centre(each.note.pitch)) < 1e-9, "over the middle of its key");
        assert.ok(Math.abs(each.width - keys.white * 0.62) < 1e-9, "as wide over a black key as over a white one");
    }
});

test("a lane touches its key from the note's start to its end, and then is behind the keyboard", () => {
    const roll = rollOf([{ id: "a", onset: 480, length: 480, pitch: 60 }]);
    const touches = (tick) => lane(fallScene(roll, view({ tick })), "a")?.touches;
    assert.equal(touches(470), false);
    assert.equal(touches(480), true);
    assert.equal(touches(900), true);
    assert.equal(touches(960), undefined);
});

test("the place's start follows its end without a gap, and what is outside the place does not fall", () => {
    const roll = rollOf([
        { id: "before", onset: 0, length: 2400, pitch: 40 }, { id: "first", onset: 1920, length: 480, pitch: 60 },
        { id: "over", onset: 3360, length: 1920, pitch: 64 }, { id: "after", onset: 3840, length: 480, pitch: 67 },
    ]);
    const scene = fallScene(roll, view({ span: { start: 1920, end: 3840 }, tick: 3600 }));
    assert.equal(lane(scene, "before"), undefined, "begun before the place it does not sound");
    assert.equal(lane(scene, "after"), undefined);
    assert.equal(lane(scene, "over").top, 400 - 240 * 0.2 + 3, "held on past the place's end, it is cut there");
    assert.equal(lane(scene, "first").bottom, 400 - 240 * 0.2, "the first note again, right after the end");
    assert.deepEqual(scene.bars.map((bar) => [Math.round(bar.y), bar.number]), [[352, 2]]);
});

test("a short place comes again as often as the height holds", () => {
    const roll = rollOf([{ id: "a", onset: 0, length: 240, pitch: 60 }]);
    const scene = fallScene(roll, view({ span: { start: 0, end: 480 } }));
    assert.deepEqual(scene.lanes.map((each) => each.bottom), [400, 304, 208, 112, 16]);
});

test("the piece with no place chosen comes once: nothing after its end", () => {
    const roll = rollOf([{ id: "a", onset: 0, length: 240, pitch: 60 }]);
    const scene = fallScene(roll, view({ span: { start: 0, end: 480 }, once: true }));
    assert.deepEqual([scene.lanes.length, scene.bars.length], [1, 1]);
});

test("a place from the middle of a bar has a line at its start without a number", () => {
    const scene = fallScene(rollOf([]), view({ span: { start: 960, end: 2880 }, tick: 960 }));
    assert.deepEqual(scene.bars, [{ y: 400, number: null }, { y: 208, number: 2 }, { y: 16, number: null }]);
});

test("the beats have lines between the bars', a pickup's counted back from its end", () => {
    const roll = RollModel.fromPayload({ ids: [], notes: [], bars: [0, 360, 240, 0, 360, 720, 240, 1] });
    const { bars, beats } = fallScene(roll, view({ span: { start: 0, end: 1080 }, once: true }));
    assert.deepEqual(bars.map((bar) => [bar.y, bar.number]), [[400, 0], [328, 1]]);
    assert.deepEqual(beats, [376, 280, 232]);
});

test("a place shown whole ends at the view's top: its start again is not in view yet", () => {
    const scene = fallScene(rollOf([{ id: "a", onset: 0, length: 240, pitch: 60 }]), view({ scale: 400 / 3840 }));
    assert.deepEqual(scene.bars.map((bar) => bar.number), [1, 2]);
});

test("a reference note's name stands on its lane's right, on the left where that is taken, never over a lane", () => {
    const width = (text) => text.length * 8;
    const room = { left: 32, right: 1194, line: 400, gap: 6, height: 16, width };
    const roll = rollOf([{ id: "a", onset: 240, length: 240, pitch: 60 }, { id: "b", onset: 240, length: 240, pitch: 62 }, { id: "c", onset: 240, length: 240, pitch: 59 }]);
    const { lanes } = fallScene(roll, view());
    const of = (id) => lanes.find((each) => each.note.id === id);
    const [b] = placeNames(lanes, new Map([["b", "ре¹"]]), room);
    assert.deepEqual(b, { text: "ре¹", x: of("b").left + of("b").width + 6, y: of("b").bottom });
    const [c] = placeNames(lanes, new Map([["c", "си"]]), room);
    assert.equal(c.x, of("c").left - 6 - 16, "the next key's lane is on the right");
    assert.deepEqual(placeNames(lanes, new Map([["a", "до¹"]]), room), [], "lanes on both sides");
});

test("the bars' numbers stand over their lines and never on each other", () => {
    const room = { lift: 11, top: 30, apart: 18 };
    const numbers = (bars) => placeNumbers(bars.map(([number, y]) => ({ number, y })), room).map((each) => [each.number, each.y]);
    assert.deepEqual(numbers([[1, 400], [2, 200], [3, 5]]), [[1, 389], [2, 189], [3, 30]], "the highest is moved down into view");
    assert.deepEqual(numbers([[15, 60], [16, 32], [1, 4]]), [[15, 49], [16, 30]], "one that would meet the next is left out");
    assert.deepEqual(numbers([[8, 100], [9, 90], [10, 80], [11, 70], [12, 60], [13, 50]]), [[9, 79], [11, 59], [13, 39]], "close lines: every second bar");
    assert.deepEqual(numbers([[null, 400], [2, 300]]), [[2, 289]]);
});
