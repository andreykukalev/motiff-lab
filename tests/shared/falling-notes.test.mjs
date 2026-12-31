// The falling notes under the fingers (brief 4.4.9, 6.8.4 item 10; Scripts/roll/falling-notes.ts, fall-input.ts), run in Node on
// the compiled modules over a page that writes down what is drawn (roll-fake-dom.mjs):
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { fakePage } from "./roll-fake-dom.mjs";
import { packed } from "./roll-notes.mjs";

const page = fakePage({ width: 1194, height: 904 });
const { FallingNotes } = await import("../../src/shared/wwwroot/js/roll/falling-notes.js");

/** The line of the sound: the height less the keyboard. */
const LINE = 800;
/** Ticks a second at which «Авто» shows both bars of the place here, 5 seconds. */
const PACE = 768;
const NOTES = [
    { id: "a", name: "C", onset: 0, length: 480, pitch: 60, hand: 1 }, { id: "b", name: "E", onset: 480, length: 480, pitch: 64 },
    { id: "c", name: "G", onset: 960, length: 960, pitch: 67 }, { id: "d", name: "C", onset: 1920, length: 1920, pitch: 72 },
];

/** A view of two bars of 4/4 at their start, standing; what it told its host, and its surface to press. */
function opened({ playing = false, tick = 0, reduced = false } = {}) {
    globalThis.matchMedia = () => ({ matches: reduced });
    page.host.replaceChildren();
    const told = [];
    const view = new FallingNotes(page.host, {
        drag: (message) => told.push(["drag", message.phase, message.tick]),
        seek: (at) => told.push(["seek", at]),
        paper: () => told.push(["paper"]),
        key: (pitch, down) => told.push(["key", pitch, down]),
        zoom: (report) => told.push(["zoom", report]),
    });
    view.load(packed(NOTES));
    view.setPace(PACE);
    view.setPassage({ start: 0, end: 3840 });
    view.position({ tick, playing, at: 0 });
    page.frame();
    told.length = 0;
    const [ground, lanes, marks] = page.host.children;
    const send = (type) => (pointerId, clientX, clientY, pointerType = "touch") =>
        marks.dispatch(type, { pointerId, clientX, clientY, pointerType, isPrimary: pointerId === 1, timeStamp: page.now });
    /** The middle of the lanes over a pitch's key. */
    const over = (pitch) => view.layout.keys.centre(pitch);
    return { over, view, told, ground, lanes, marks, down: send("pointerdown"), move: send("pointermove"), up: send("pointerup") };
}

const dragged = (told) => told.filter(([kind]) => kind === "drag").map(([, phase, tick]) => [phase, tick]);

test("the lanes led down take the sound forward and up take it back, and stay where they are let go", () => {
    const fall = opened({ tick: 960 });
    const scale = fall.view.scale;
    fall.down(1, 600, 200);
    fall.move(1, 600, 209);
    assert.deepEqual(fall.told, [], "a finger's tremble is not yet a drag");
    fall.move(1, 600, 210);
    fall.move(1, 600, 210 + 500 * scale);
    page.frame();
    assert.deepEqual(dragged(fall.told), [["grab", undefined], ["move", 1460]]);
    fall.move(1, 600, 210 - 300 * scale);
    page.frame();
    fall.up(1, 600, 210 - 300 * scale);
    assert.deepEqual(dragged(fall.told).slice(2), [["move", 660], ["release", undefined]], "on no grid");
    page.frame();
    fall.told.length = 0;
    fall.lanes.log.length = 0;
    page.frame(50);
    assert.deepEqual([fall.told, fall.lanes.log], [[], []], "nothing springs back");
});

test("led past the place's ends the sound stays in it", () => {
    const fall = opened({ tick: 960 });
    fall.down(1, 600, 100);
    fall.move(1, 600, 110);
    fall.move(1, 600, 5000);
    page.frame();
    fall.move(1, 600, -5000);
    page.frame();
    fall.up(1, 600, -5000);
    assert.deepEqual(dragged(fall.told).filter(([phase]) => phase === "move"), [["move", 3839], ["move", 0]]);
});

test("a tap on a lane brings its note's start to the line, of the next lap too; a press taken away does nothing", () => {
    const fall = opened({ tick: 3360 });
    const y = (ticks) => LINE - ticks * fall.view.scale;
    fall.down(1, fall.over(72), y(240));
    fall.up(1, fall.over(72), y(240));
    fall.down(1, fall.over(64), y(480 + 490));
    fall.up(1, fall.over(64), y(480 + 490));
    assert.deepEqual(fall.told, [["seek", 1920], ["seek", 480]], "past the place's end is its start again");
    fall.told.length = 0;
    fall.down(1, 600, 100);
    fall.marks.dispatch("pointercancel", { pointerId: 1, clientX: 600, clientY: 100 });
    assert.deepEqual(fall.told, []);
});

test("on the way to a note of the next lap the place's own notes go on falling, not the piece's after it", () => {
    const fall = opened();
    fall.view.setPassage({ start: 0, end: 1920 });
    fall.view.position({ tick: 1680, playing: false, at: 0 });
    page.frame(200);
    const y = LINE - (240 + 490) * fall.view.scale;
    fall.down(1, fall.over(64), y);
    fall.up(1, fall.over(64), y);
    page.frame(100);
    assert.ok(fall.view.tickNow() > 1920, "past the place's end");
    const falls = fall.view.scene(fall.view.layout).lanes.map(({ note, start }) => [note.pitch, start]);
    assert.deepEqual(falls.slice(0, 3), [[60, 1920], [64, 2400], [67, 2880]]);
});

test("a short tap beside the lanes is the empty paper's, and moves no sound; the lanes keep a finger's slack round them", () => {
    const fall = opened({ tick: 0 });
    const tap = (x, y, held = 50, pointer = "touch") => {
        fall.told.length = 0;
        fall.down(1, x, y, pointer);
        page.frame(held);
        fall.up(1, x, y, pointer);
        return [...fall.told];
    };
    const y = LINE - 240 * fall.view.scale;
    const lane = fall.view.white * 0.64;
    assert.deepEqual(tap(fall.over(60), y), [["seek", 0]], "the lane that sounds first");
    assert.deepEqual(tap(fall.over(60) + lane / 2 + 13, y), [["seek", 0]], "a slip beside it");
    assert.deepEqual(tap(fall.over(60) + lane / 2 + 15, y), [["paper"]]);
    assert.deepEqual(tap(fall.over(72), y), [["paper"]], "over a key whose lane comes later");
    assert.deepEqual(tap(fall.over(72), y, 600), [], "a hold");
    assert.deepEqual(tap(fall.over(72), y, 50, "pen"), [["paper"]], "the stylus, as a finger");
});

test("a lane of the bar that sounds before the place does nothing: its note is not in the place", () => {
    const fall = opened();
    fall.view.setPassage({ start: 0, end: 3840 }, false, 1920);
    const tap = (pitch, tick) => {
        fall.told.length = 0;
        fall.down(1, fall.over(pitch), LINE - tick * fall.view.scale);
        fall.up(1, fall.over(pitch), LINE - tick * fall.view.scale);
        page.frame(2000);
        return [...fall.told];
    };
    assert.deepEqual(tap(60, 240), []);
    assert.equal(fall.view.tickNow(), 0, "the lanes stand");
    assert.deepEqual(tap(72, 2160), [["seek", 1920]], "the place's own first note");
});

test("a touch between two lanes is the nearer one's", () => {
    const fall = opened();
    fall.view.load(packed([{ onset: 0, length: 960, pitch: 60 }, { onset: 240, length: 960, pitch: 62 }]));
    ["keysOut", "keysOut", "keysOut"].forEach((step) => fall.view.step(step));
    const between = (fall.over(60) + fall.over(62)) / 2;
    for (const x of [between - 2, between + 2]) {
        fall.told.length = 0;
        fall.view.position({ tick: 0, playing: false, at: page.now });
        page.frame(2000);
        fall.down(1, x, LINE - 600 * fall.view.scale);
        fall.up(1, x, LINE - 600 * fall.view.scale);
        assert.deepEqual(fall.told.filter(([kind]) => kind !== "zoom"), [["seek", x < between ? 0 : 240]]);
    }
});

test("a key sounds while it is held, and a finger slid along the keyboard plays what it comes to", () => {
    const fall = opened();
    const white = fall.view.white;
    const x = (n) => (n + 0.5) * white;
    fall.down(1, x(0), LINE + 80);
    fall.move(1, x(0) + 2, LINE + 80);
    fall.move(1, x(1), LINE + 80);
    fall.down(2, x(1), LINE + 80);
    fall.up(1, x(1), LINE + 80);
    fall.up(2, x(1), LINE + 80);
    const low = fall.view.range.low;
    assert.deepEqual(fall.told, [["key", low, true], ["key", low, false], ["key", low + 2, true], ["key", low + 2, false]]);
});

test("two fingers spread along the time or the keys change the scale, and are neither a drag nor a tap", () => {
    const fall = opened();
    const { scale } = fall.view;
    fall.down(1, 500, 200);
    fall.down(2, 510, 300);
    fall.move(2, 510, 400);
    assert.ok(Math.abs(fall.view.scale - scale * 2) < 1e-9);
    fall.up(2, 510, 400);
    fall.up(1, 500, 200);
    assert.equal(fall.view.scale, scale * 2, "it stays as the musician left it");
    fall.view.step("keysOut");
    const { low, high } = fall.view.range;
    fall.down(1, 400, 200);
    fall.down(2, 600, 210);
    fall.move(2, 800, 210);
    assert.ok(fall.view.range.high - fall.view.range.low < high - low, "fewer keys");
    fall.up(1, 400, 200);
    fall.up(2, 800, 210);
    assert.deepEqual(fall.told.filter(([kind]) => kind !== "zoom"), []);
});

test("a key is lit whole while its lane touches it, the same for both hands, and only while the sound goes", () => {
    const lit = (fall) => fall.marks.log.filter((line) => line === 'fillStyle="#edc673"').length;
    assert.equal(lit(opened()), 0, "standing: no key lit");
    const fall = opened({ playing: true });
    assert.equal(lit(fall), 1, "the left hand's");
    fall.marks.log.length = 0;
    fall.view.position({ tick: 480, playing: true, at: 480 });
    page.frame();
    assert.equal(lit(fall), 1, "then the right hand's");
});

test("the keys lie from edge to edge under the line, ten points from it, five in half the screen", () => {
    const keys = ({ view, ground }) => {
        const [first] = ground.log.filter((line) => line.startsWith("roundRect")).map((line) => line.split(" ").slice(1).map(Number));
        return [view.layout.keys.left, view.layout.keys.right, first[1] - view.layout.line];
    };
    assert.deepEqual(keys(opened()), [0, 1194, 10]);
    page.resize(590, 904);
    assert.deepEqual(keys(opened()), [0, 590, 5]);
    page.resize(1194, 904);
});

test("the bars' numbers stand at both edges", () => {
    const fall = opened();
    const numbers = fall.lanes.log.filter((line) => /^fillText "1"/.test(line)).slice(-2).map((line) => Number(line.split(" ")[2]));
    assert.ok(numbers[0] < 20 && numbers[1] > 1174, String(numbers));
});

test("while the sound goes a frame draws the lanes alone, and standing nothing is drawn", () => {
    const fall = opened({ playing: true, tick: 960 });
    page.frame();
    for (const canvas of [fall.ground, fall.lanes, fall.marks]) {
        canvas.log.length = 0;
    }
    page.frame();
    assert.ok(fall.lanes.log.length > 0);
    assert.deepEqual([fall.ground.log.length, fall.marks.log.length], [0, 0]);
    fall.view.position({ tick: 1000, playing: false, at: 40 });
    page.frame();
    page.frame();
    fall.lanes.log.length = 0;
    page.frame();
    assert.equal(fall.lanes.log.length, 0);
});

test("a tap while the sound stands lets the notes glide there; under Reduce Motion they are there at once", () => {
    const { scale } = opened().view;
    for (const [reduced, frames] of [[false, 2], [true, 1]]) {
        const fall = opened({ reduced });
        fall.down(1, fall.over(67), LINE - 960 * scale);
        fall.up(1, fall.over(67), LINE - 960 * scale);
        fall.view.position({ tick: 960, playing: false, at: 0 });
        page.frame();
        fall.lanes.log.length = 0;
        page.frame(300);
        assert.equal(fall.lanes.log.length > 0, frames === 2, `reduced: ${reduced}`);
    }
});

test("led while the sound goes, the lanes go on with it from where they were let go", () => {
    const fall = opened({ playing: true, tick: 960 });
    fall.down(1, 600, 100);
    fall.move(1, 600, 110);
    fall.move(1, 600, 110 + 500 * fall.view.scale);
    page.frame();
    fall.up(1, 600, 110 + 500 * fall.view.scale);
    fall.view.position({ tick: 2880, playing: true, at: page.now });
    fall.told.length = 0;
    for (const pitch of [67, 72]) {
        fall.down(1, fall.over(pitch), LINE - 1);
        fall.up(1, fall.over(pitch), LINE - 1);
    }
    assert.deepEqual(fall.told, [["paper"], ["seek", 1920]], "the notes at the line are the player's, already past those it was let go at");
});

/** What the view last said is in view. */
const zoomed = (fall) => fall.told.filter(([kind]) => kind === "zoom").at(-1)?.[1];

test("with the sound outside a place that repeats its lanes go with the finger from there, and a touch outside the place does nothing", () => {
    const fall = opened({ tick: 480 });
    fall.view.setPassage({ start: 1920, end: 3840 });
    page.frame(200);
    fall.view.position({ tick: 480, playing: false, at: 0 });
    fall.told.length = 0;
    const y = LINE - 240 * fall.view.scale;
    fall.down(1, fall.over(64), y);
    fall.up(1, fall.over(64), y);
    assert.deepEqual(fall.told.filter(([kind]) => kind !== "zoom"), [], "E falls at the line, before the place");
    fall.down(1, 600, 200);
    fall.move(1, 600, 210);
    fall.move(1, 600, 210 + 100 * fall.view.scale);
    page.frame();
    assert.deepEqual(dragged(fall.told).filter(([phase]) => phase === "move"), [["move", 580]], "from the cursor, not from the place's start");
});

test("the keys are the whole piece's while the sound is outside the place, and the place's own in it (E-fall-19)", () => {
    const fall = opened({ tick: 3000 });
    fall.view.load(packed([{ id: "low", name: "C", onset: 0, length: 480, pitch: 36 }, ...NOTES]));
    fall.view.setPassage({ start: 1920, end: 3840 });
    const { low } = fall.view.range;
    fall.view.position({ tick: 0, playing: false, at: 0 });
    assert.equal(fall.view.range.low, low, "the player has not yet told where the sound stands");
    page.frame(200);
    fall.view.position({ tick: 0, playing: false, at: 0 });
    assert.ok(fall.view.range.low <= 36);
    fall.view.position({ tick: 1920, playing: false, at: 0 });
    assert.equal(fall.view.range.low, low);
});

test("the musician's own octaves are back as the sound comes into the place, however late its position is told (E-fall-19)", () => {
    const fall = opened({ tick: 0 });
    fall.view.load(packed([{ id: "low", name: "C", onset: 0, length: 480, pitch: 24 }, ...NOTES]));
    fall.view.setPassage({ start: 1920, end: 3840 });
    fall.view.position({ tick: 1920, playing: false, at: 0 });
    fall.view.step("keysOut");
    const own = { ...fall.view.range };
    fall.view.setPassage({ start: 1920, end: 3360 });
    fall.view.position({ tick: 0, playing: false, at: 0 });
    page.frame(300);
    fall.view.position({ tick: 0, playing: false, at: 0 });
    assert.ok(fall.view.range.low <= 24, "outside the place the piece's");
    fall.view.position({ tick: 1920, playing: false, at: 0 });
    assert.deepEqual({ ...fall.view.range }, own);
    assert.equal(zoomed(fall).auto, false);
});

test("with no place chosen the notes fall from the cursor to the end, and never come round", () => {
    const fall = opened({ tick: 1920 });
    fall.view.setPassage({ start: 0, end: 3840 }, true);
    page.frame();
    fall.told.length = 0;
    fall.view.position({ tick: 3840, playing: false, at: 10 });
    page.frame();
    fall.down(1, fall.over(60), 200);
    fall.up(1, fall.over(60), 200);
    assert.deepEqual(fall.told, [["paper"]], "over the end there is no lane to come to");
    fall.view.tellAgain();
    assert.deepEqual(fall.told.slice(1).map(([kind]) => kind), ["zoom"], "told again to who showed the rhythm meanwhile");
});

test("the bars stay after a turn of the iPad and fill the height; «Авто» fits them again", () => {
    const fall = opened();
    page.resize(834, 972);
    assert.equal(fall.view.scale, 868 / 3840);
    fall.view.step("timeIn");
    assert.deepEqual([zoomed(fall).bars, zoomed(fall).auto], [1, false]);
    page.resize(1194, 904);
    assert.equal(fall.view.scale, LINE / 1920);
    fall.view.step("auto");
    assert.deepEqual([zoomed(fall).bars, zoomed(fall).auto], [2, true]);
});

test("another tempo while the sound goes is fitted as the next bar begins, and the lanes come to it without a leap", () => {
    const fall = opened({ playing: true, tick: 960 });
    const { scale } = fall.view;
    fall.view.setPace(PACE / 2);
    fall.view.position({ tick: 1440, playing: true, at: 100 });
    page.frame();
    assert.equal(zoomed(fall), undefined, "not in the middle of a bar");
    assert.equal(fall.view.scale, scale);
    fall.view.position({ tick: 1930, playing: true, at: 200 });
    page.frame(1);
    assert.deepEqual([zoomed(fall).bars, zoomed(fall).auto], [1, true]);
    page.frame(50);
    assert.ok(fall.view.scale > scale && fall.view.scale < scale * 2, "on its way");
    page.frame(200);
    assert.equal(fall.view.scale, scale * 2);
});

test("the place coming round is a bar line too", () => {
    const fall = opened({ playing: true, tick: 2400 });
    fall.view.setPace(PACE / 2);
    fall.view.position({ tick: 3800, playing: true, at: 100 });
    page.frame();
    assert.equal(zoomed(fall), undefined);
    fall.view.position({ tick: 130, playing: true, at: 200 });
    page.frame();
    assert.equal(zoomed(fall).bars, 1);
});

test("another tempo while the sound stands is fitted at once, but not under the finger that leads the lanes", () => {
    const fall = opened({ tick: 960 });
    fall.down(1, 600, 200);
    fall.move(1, 600, 210);
    fall.view.setPace(PACE / 2);
    page.frame();
    assert.equal(zoomed(fall), undefined);
    fall.up(1, 600, 210);
    page.frame();
    assert.equal(zoomed(fall).bars, 1);
});

test("the musician's own scale does not follow the tempo", () => {
    const fall = opened();
    fall.view.step("timeOut");
    fall.view.setPace(PACE / 4);
    page.frame();
    page.frame(300);
    assert.deepEqual([zoomed(fall).bars, zoomed(fall).auto], [3, false]);
});

test("in a place of one bar a tempo that comes just after its start waits for the place to come round", () => {
    for (const since of [10, 60, 300]) {
        const fall = opened({ playing: true, tick: since });
        fall.view.setPassage({ start: 0, end: 1920 });
        fall.view.position({ tick: since, playing: true, at: page.now });
        page.frame();
        fall.told.length = 0;
        fall.view.setPace(PACE / 2);
        page.frame();
        fall.view.position({ tick: 1800, playing: true, at: page.now });
        page.frame();
        assert.equal(zoomed(fall), undefined, `${since}: not inside the bar`);
        fall.view.position({ tick: 5, playing: true, at: page.now });
        page.frame();
        assert.equal(zoomed(fall)?.bars, 1, `${since}: fitted as it comes round`);
    }
});

test("the notes' names are on the lanes until they are hidden, and no key has one", () => {
    const fall = opened();
    const written = (canvas) => canvas.log.filter((line) => /^fillText "[A-G]/.test(line)).map((line) => line.split('"')[1]);
    const drawn = (named) => {
        fall.lanes.log.length = 0;
        fall.view.showNames(named);
        page.frame();
        return written(fall.lanes).sort();
    };
    assert.deepEqual(drawn(true), ["C", "C", "E", "G"]);
    assert.deepEqual(drawn(false), []);
    fall.view.load(packed(NOTES));
    assert.deepEqual(written(fall.lanes), [], "hidden for another piece too");
    assert.deepEqual(written(fall.ground), []);
});
