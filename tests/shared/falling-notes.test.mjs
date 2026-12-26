// The falling notes under the fingers (brief 4.4.9, 6.8.4 item 10; Scripts/roll/falling-notes.ts, fall-input.ts), run in Node on
// the compiled modules over a page that writes down what is drawn (roll-fake-dom.mjs):
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { fakePage } from "./roll-fake-dom.mjs";
import { packed } from "./roll-notes.mjs";

const page = fakePage({ width: 1194, height: 492 });
const { FallingNotes } = await import("../../src/shared/wwwroot/js/roll/falling-notes.js");

/** The line of the sound: the height less the keyboard. */
const LINE = 400;
const NOTES = [
    { id: "a", onset: 0, length: 480, pitch: 60, hand: 1 }, { id: "b", onset: 480, length: 480, pitch: 64 },
    { id: "c", onset: 960, length: 960, pitch: 67 }, { id: "d", onset: 1920, length: 1920, pitch: 72 },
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
    view.load(packed(NOTES), ["до", "ми", "соль", "до"], "до");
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

test("the lanes led down take the sound forward and up take it back, on a note where they are let go", () => {
    const fall = opened({ tick: 960 });
    const scale = fall.view.scale;
    fall.down(1, 600, 200);
    fall.move(1, 600, 203);
    assert.deepEqual(fall.told, [], "a finger's tremble is not yet a drag");
    fall.move(1, 600, 210);
    fall.move(1, 600, 210 + 500 * scale);
    page.frame();
    assert.deepEqual(dragged(fall.told), [["grab", undefined], ["move", 1460]]);
    fall.move(1, 600, 210 - 300 * scale);
    page.frame();
    fall.up(1, 600, 210 - 300 * scale);
    assert.deepEqual(dragged(fall.told).slice(2), [["move", 660], ["move", 720], ["release", undefined]], "let go on the grid");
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

test("a tap puts the sound where it is, on the next lap's start too; a press taken away does nothing", () => {
    const fall = opened({ tick: 3360 });
    const y = (ticks) => LINE - ticks * fall.view.scale;
    fall.down(1, fall.over(72), y(240));
    fall.up(1, fall.over(72), y(240));
    fall.down(1, fall.over(64), y(480 + 490));
    fall.up(1, fall.over(64), y(480 + 490));
    assert.deepEqual(fall.told, [["seek", 3600], ["seek", 480]], "past the place's end is its start again");
    fall.told.length = 0;
    fall.down(1, 600, 100);
    fall.marks.dispatch("pointercancel", { pointerId: 1, clientX: 600, clientY: 100 });
    assert.deepEqual(fall.told, []);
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
    const lane = fall.view.white * 0.62;
    assert.deepEqual(tap(fall.over(60), y), [["seek", 240]], "the lane that sounds first");
    assert.deepEqual(tap(fall.over(60) + lane / 2 + 21, y)[0][0], "seek", "a finger's width beside it");
    assert.deepEqual(tap(fall.over(60) + lane / 2 + 23, y), [["paper"]]);
    assert.deepEqual(tap(fall.over(72), y), [["paper"]], "over a key whose lane comes later");
    assert.deepEqual([tap(8, y), tap(1190, y)], [[["paper"]], [["paper"]]], "the margins beside the keys");
    assert.deepEqual(tap(fall.over(72), y, 600), [], "a hold");
    assert.deepEqual(tap(fall.over(72), y, 50, "pen"), [], "the stylus");
    assert.deepEqual(tap(8, LINE + 40), [], "beside the keyboard");
});

test("a key sounds while it is held, and a finger slid along the keyboard plays what it comes to", () => {
    const fall = opened();
    const white = fall.view.white;
    const x = (n) => 32 + (n + 0.5) * white;
    fall.down(1, x(0), 480);
    fall.move(1, x(0) + 2, 480);
    fall.move(1, x(1), 480);
    fall.down(2, x(1), 480);
    fall.up(1, x(1), 480);
    fall.up(2, x(1), 480);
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
    const { low, high } = fall.view.range;
    fall.down(1, 400, 200);
    fall.down(2, 600, 210);
    fall.move(2, 800, 210);
    assert.ok(fall.view.range.high - fall.view.range.low < high - low, "fewer keys");
    fall.up(1, 400, 200);
    fall.up(2, 800, 210);
    assert.deepEqual(fall.told.filter(([kind]) => kind !== "zoom"), []);
});

test("a key is marked while its lane touches it, in the hand's colour, and only while the sound goes", () => {
    const standing = opened();
    assert.ok(!standing.marks.log.includes('fillStyle="#e3b65b"'), "standing: no key marked");
    const fall = opened({ playing: true });
    assert.ok(fall.marks.log.includes('fillStyle="#e3b65b"'));
    assert.ok(fall.marks.log.includes('fillStyle="#8a6420"'), "the left hand's dash");
    fall.marks.log.length = 0;
    fall.view.position({ tick: 480, playing: true, at: 480 });
    page.frame();
    assert.ok(fall.marks.log.includes('fillStyle="#16140f"') && !fall.marks.log.includes('fillStyle="#8a6420"'), "then the right hand's");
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
    fall.down(1, fall.over(72), LINE - 1);
    fall.up(1, fall.over(72), LINE - 1);
    assert.deepEqual(fall.told, [["seek", 2880]], "the place at the line is the player's, already past the one let go at");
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

test("the place stays whole in the view after a turn of the iPad, until the musician sets the scale", () => {
    const fall = opened();
    const told = () => fall.told.filter(([kind]) => kind === "zoom").at(-1)?.[1];
    page.resize(834, 972);
    assert.equal(fall.view.scale, 880 / 3840);
    assert.equal(fall.view.layout.keys.left, 20, "a narrow view's margin");
    fall.view.step("timeIn");
    assert.deepEqual([told().bars, told().auto], [1, false]);
    const { scale } = fall.view;
    page.resize(1194, 492);
    assert.equal(fall.view.scale, scale);
    fall.view.step("auto");
    assert.deepEqual([told().bars, told().auto], [2, true]);
});

test("each note's name stands by its lane while a white key is wider than 40, and every C's on its key", () => {
    const fall = opened();
    const written = (canvas) => canvas.log.filter((line) => line.startsWith("fillText")).map((line) => /"([^"]*)"/.exec(line)[1]);
    assert.ok(fall.view.white > 40);
    assert.deepEqual(written(fall.lanes).filter((text) => /\p{L}/u.test(text)).slice(-4), ["до", "ми", "соль", "до"]);
    const { low, high } = fall.view.range;
    assert.equal(written(fall.ground).slice(-4).filter((text) => text === "до").length, Math.min(4, Math.floor(high / 12) - Math.ceil(low / 12) + 1));
    fall.lanes.log.length = 0;
    fall.view.step("keysOut");
    page.frame();
    assert.ok(fall.view.white <= 40);
    assert.deepEqual(written(fall.lanes).filter((text) => /\p{L}/u.test(text)), []);
});
