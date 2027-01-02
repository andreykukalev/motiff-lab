// What falls onto the keyboard (brief 4.4.9; kit rules, «Полосы на клавиатуре: ноты падают сверху на клавиши»), run in Node on
// the compiled module:   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { KeyLayout } from "../../src/shared/wwwroot/js/roll/fall-keys.js";
import { courseOf, fallScene, placeNames, placeNumbers } from "../../src/shared/wwwroot/js/roll/fall-scene.js";
import { RollModel } from "../../src/shared/wwwroot/js/roll/roll-model.js";
import { rollOf } from "./roll-notes.mjs";

const keys = new KeyLayout({ low: 36, high: 79 }, 32, 1162);
const view = (more) => ({ span: { start: 0, end: 3840 }, from: more?.span?.start ?? 0, once: false, tick: 0, scale: 0.2, line: 400, keys, lane: { gap: 3, width: 0.62 }, ...more });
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

test("the sound on its way to a place has the piece's notes fall before it, then the place round and round", () => {
    const roll = rollOf([
        { id: "way", onset: 1440, length: 480, pitch: 60 }, { id: "in", onset: 1920, length: 480, pitch: 64 }, { id: "after", onset: 2400, length: 480, pitch: 67 },
    ]);
    const place = { start: 1920, end: 2400 }, piece = { start: 0, end: 3840 };
    const falls = (tick) => fallScene(roll, view({ ...courseOf(place, tick, piece), tick })).lanes.map((each) => [each.note.id, each.start]);
    assert.deepEqual(falls(1440), [["way", 1440], ["in", 1920], ["in", 2400], ["in", 2880], ["in", 3360]]);
    assert.deepEqual(falls(1920)[0], ["in", 1920]);
    const far = { start: 9600, end: 11520 };
    const before = fallScene(roll, view({ ...courseOf(far, 1440, { start: 0, end: 11520 }), tick: 1440 })).lanes.map((each) => each.note.id);
    assert.deepEqual(before, ["way", "in", "after"], "a place farther than the view reaches");
    assert.deepEqual(falls(2400), [["after", 2400]], "past the place the piece goes on, and the repeat waits");
});

test("a place that falls once stands at its end with nothing after it, and past it the piece goes on", () => {
    const roll = rollOf([{ id: "in", onset: 1920, length: 480, pitch: 64 }, { id: "after", onset: 2400, length: 480, pitch: 67 }]);
    const place = { start: 1920, end: 2400 }, piece = { start: 0, end: 3840 };
    const falls = (tick) => fallScene(roll, view({ ...courseOf(place, tick, piece, true), tick })).lanes.map((each) => [each.note.id, each.start]);
    assert.deepEqual(falls(1920), [["in", 1920]], "no second round");
    assert.equal(courseOf(place, 2400, piece, true).span, place, "at its end it stands on");
    assert.ok(!falls(2400).some(([id]) => id === "after"));
    assert.deepEqual(falls(2401), [["after", 2400]]);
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

test("the bars alone have lines, until the notes are changed by a step: a pickup's are counted back from its end", () => {
    const roll = RollModel.fromPayload({ ids: [], notes: [], names: [], bars: [0, 360, 240, 0, 360, 720, 240, 1] });
    const shown = (step) => fallScene(roll, view({ span: { start: 0, end: 1080 }, once: true, step }));
    assert.deepEqual(shown().bars.map((bar) => [bar.y, bar.number]), [[400, 0], [328, 1]]);
    assert.deepEqual([shown().eighths, shown().steps], [[], []]);
    assert.deepEqual(shown(240).eighths, [376, 280, 232]);
});

test("a place shown whole ends at the view's top: its start again is not in view yet", () => {
    const scene = fallScene(rollOf([{ id: "a", onset: 0, length: 240, pitch: 60 }]), view({ scale: 400 / 3840 }));
    assert.deepEqual(scene.bars.map((bar) => bar.number), [1, 2]);
});

test("a note's name stands inside its lane, on the right of one too narrow or too low, never over another lane or name", () => {
    const of = (roll, room = {}) => placeNames(fallScene(roll, view()).lanes, {
        right: 1194, line: 400, gap: 5, height: 16, inside: (text) => text.length * 8, beside: (text) => text.length * 8, ...room,
    }).map((name) => [name.text, name.inside]);
    const lanes = (...notes) => rollOf(notes.map(([name, onset, length, pitch]) => ({ name, onset, length, pitch })));
    const long = lanes(["C", 240, 480, 60]);
    assert.deepEqual(of(long), [["C", true]]);
    const [lane] = fallScene(long, view()).lanes;
    const [name] = placeNames([lane], { right: 1194, line: 400, gap: 5, height: 16, inside: () => 8, beside: () => 8 });
    assert.deepEqual([name.x + 4, name.y], [lane.left + lane.width / 2, (lane.top + lane.bottom) / 2 + 5.5], "in its middle");
    assert.deepEqual(of(long, { inside: () => 100 }), [["C", false]], "too narrow");
    const low = lanes(["C", 240, 90, 60]);
    assert.deepEqual(of(low), [["C", false]], "too low");
    const [short] = fallScene(low, view()).lanes;
    const [beside] = placeNames([short], { right: 1194, line: 400, gap: 5, height: 16, inside: () => 8, beside: () => 8 });
    assert.deepEqual([beside.x, beside.y], [short.left + short.width + 5, short.bottom - 4.5]);
    assert.deepEqual(of(low, { right: beside.x + 7 }), [], "past the view's edge");
    assert.deepEqual(of(lanes(["C", 240, 90, 60], ["D", 240, 90, 62]), { beside: () => 20 }), [["D", false]], "another lane is there");
    assert.deepEqual(of(lanes(["", 240, 480, 60])), []);
});

test("a lane sounding keeps its name in what is seen of it, until too little is left", () => {
    const names = (tick) => {
        const { lanes } = fallScene(rollOf([{ name: "C", onset: 0, length: 480, pitch: 60 }]), view({ tick }));
        return placeNames(lanes, { right: 1194, line: 400, gap: 5, height: 16, inside: () => 8, beside: () => 8 }).map(({ y, inside }) => [y < 400, inside]);
    };
    assert.deepEqual(names(240), [[true, true]]);
    assert.deepEqual(names(400), [[true, false]]);
});

test("the bars' numbers stand over their lines and never on each other", () => {
    const room = { lift: 11, top: 30, apart: 18 };
    const numbers = (bars) => placeNumbers(bars.map(([number, y]) => ({ number, y })), room).map((each) => [each.number, each.y]);
    assert.deepEqual(numbers([[1, 400], [2, 200], [3, 5]]), [[1, 389], [2, 189], [3, 30]], "the highest is moved down into view");
    assert.deepEqual(numbers([[15, 60], [16, 32], [1, 4]]), [[15, 49], [16, 30]], "one that would meet the next is left out");
    assert.deepEqual(numbers([[8, 100], [9, 90], [10, 80], [11, 70], [12, 60], [13, 50]]), [[9, 79], [11, 59], [13, 39]], "close lines: every second bar");
    assert.deepEqual(numbers([[null, 400], [2, 300]]), [[2, 289]]);
});
