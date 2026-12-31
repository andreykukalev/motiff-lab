// «Править ноты руками» on the falling notes (canvas B-31; Scripts/roll/fall-edit.ts, fall-edit-touch.ts), run in Node on
// the compiled modules over a page that writes down what is drawn (roll-fake-dom.mjs):
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { fakePage } from "./roll-fake-dom.mjs";
import { packed } from "./roll-notes.mjs";

const page = fakePage({ width: 1194, height: 904 });
const { FallingNotes } = await import("../../src/shared/wwwroot/js/roll/falling-notes.js");

const LINE = 800;
const NOTES = [
    { id: "a", name: "C", onset: 0, length: 480, pitch: 60, hand: 1 }, { id: "b", name: "E", onset: 480, length: 480, pitch: 64 },
    { id: "c", name: "G", onset: 960, length: 90, pitch: 67 }, { id: "d", name: "C", onset: 1920, length: 1920, pitch: 72 },
];
const NAMES = Array.from({ length: 128 }, (_, pitch) => `p${pitch}`);

/** Two bars from their start with the notes being changed, a sixteenth the step. */
function editing(told = {}) {
    globalThis.matchMedia = () => ({ matches: false });
    page.host.replaceChildren();
    const posted = [];
    const post = (kind) => (...args) => posted.push([kind, ...args]);
    const view = new FallingNotes(page.host, {
        drag: post("drag"), seek: post("seek"), paper: post("paper"), key: post("key"), zoom: () => {}, pick: post("pick"),
        change: ({ id, pitch, onset, length }) => posted.push(["change", id, pitch, onset, length]),
    });
    view.load(packed(NOTES));
    view.setPace(768);
    view.setPassage({ start: 0, end: 3840 });
    view.position({ tick: 0, playing: false, at: 0 });
    view.edit({ step: 120, selected: null, changed: [], names: NAMES, written: "written", waits: false, ...told });
    page.frame();
    posted.length = 0;
    const [, lanes, marks] = page.host.children;
    const send = (type) => (pointerId, clientX, clientY) =>
        marks.dispatch(type, { pointerId, clientX, clientY, pointerType: "touch", isPrimary: pointerId === 1, timeStamp: page.now });
    return {
        view, posted, lanes, x: (pitch) => view.layout.keys.centre(pitch), y: (tick) => LINE - tick * view.scale,
        down: send("pointerdown"), move: send("pointermove"), up: send("pointerup"), cancel: send("pointercancel"),
    };
}

/** Leads one finger from one point to another and lets go. */
function led(fall, from, to) {
    fall.down(1, ...from);
    fall.move(1, ...to);
    fall.up(1, ...to);
}

const without = (posted, kind) => posted.filter(([each]) => each !== kind);

test("a tap on a note chooses it and moves no sound; a tap beside the notes lets it go, and the next is the empty paper's", () => {
    const fall = editing();
    led(fall, [fall.x(64), fall.y(700)], [fall.x(64), fall.y(700)]);
    assert.deepEqual(fall.posted, [["pick", "b"]]);
    fall.view.edit({ step: 120, selected: "b", changed: [], names: NAMES, written: "written", waits: false });
    led(fall, [fall.x(76), 100], [fall.x(76), 100]);
    fall.view.edit({ step: 120, selected: null, changed: [], names: NAMES, written: "written", waits: false });
    led(fall, [fall.x(76), 100], [fall.x(76), 100]);
    assert.deepEqual(fall.posted.slice(1), [["pick", null], ["paper"]]);
});

test("the note chosen led sideways goes to the key under it, which sounds on the way, and its time stays", () => {
    const fall = editing({ selected: "b" });
    const y = fall.y(700);
    fall.down(1, fall.x(64), y);
    fall.move(1, fall.x(64) + 9, y);
    assert.deepEqual(fall.posted, [], "a tremble leads nothing");
    fall.move(1, fall.x(65), y + 5);
    fall.move(1, fall.x(67), y - 9);
    fall.up(1, fall.x(67), y - 9);
    const keys = fall.posted.filter(([kind]) => kind === "key").map(([, pitch, on]) => [pitch, on]);
    assert.deepEqual(keys, [[65, true], [65, false], [67, true], [67, false]]);
    assert.deepEqual(without(fall.posted, "key"), [["change", "b", 67, 480, 480]]);
    assert.equal(fall.view.scene(fall.view.layout).lanes.find((lane) => lane.note.id === "b").note.name, "p67", "it stays there until the notes come");
});

test("led up and down the note chosen moves in time onto the step's lines, inside the music", () => {
    const fall = editing({ selected: "b" });
    led(fall, [fall.x(64), fall.y(700)], [fall.x(64), fall.y(700 + 170)]);
    led(fall, [fall.x(64), fall.y(700)], [fall.x(64), fall.y(-3000)]);
    assert.deepEqual(fall.posted, [["change", "b", 64, 600, 480], ["change", "b", 64, 0, 480]]);
});

test("its ends make it longer and shorter, never shorter than a step", () => {
    const fall = editing({ selected: "b" });
    const x = fall.x(64);
    led(fall, [x, fall.y(960) - 15], [x, fall.y(960 + 230) - 15]);
    fall.view.edit({ step: 120, selected: "b", changed: [], names: NAMES, written: "written", waits: false });
    led(fall, [x, fall.y(480) + 15], [x, fall.y(480 + 130) + 15]);
    fall.view.edit({ step: 120, selected: "b", changed: [], names: NAMES, written: "written", waits: false });
    led(fall, [x, fall.y(960) - 15], [x, fall.y(0) - 15]);
    assert.deepEqual(fall.posted, [["change", "b", 64, 480, 720], ["change", "b", 64, 600, 360], ["change", "b", 64, 480, 120]]);
});

test("a note put back where it was asks for nothing, and one shorter than a step stays as long", () => {
    const fall = editing({ selected: "c" });
    const x = fall.x(67);
    fall.down(1, x, fall.y(1005));
    fall.move(1, x, fall.y(1130));
    fall.move(1, x, fall.y(1010));
    fall.up(1, x, fall.y(1010));
    assert.deepEqual(fall.posted, []);
    led(fall, [x, fall.y(1005)], [x, fall.y(1125)]);
    assert.deepEqual(fall.posted, [["change", "c", 67, 1080, 90]]);
});

test("a press taken away leaves the note as it was, and quiet", () => {
    const fall = editing({ selected: "b" });
    fall.down(1, fall.x(64), fall.y(700));
    fall.move(1, fall.x(67), fall.y(700));
    fall.cancel(1, fall.x(67), fall.y(700));
    assert.deepEqual(fall.posted, [["key", 67, true], ["key", 67, false]]);
    assert.equal(fall.view.scene(fall.view.layout).lanes.find((lane) => lane.note.id === "b").note.pitch, 64);
});

test("a tap inside the touch of the note chosen is that of the lane under the finger", () => {
    const fall = editing({ selected: "c" });
    fall.view.load(packed([...NOTES, { id: "e", name: "G", onset: 1050, length: 90, pitch: 67 }]));
    const x = fall.x(67);
    led(fall, [x, fall.y(1050) - 20], [x, fall.y(1050) - 20]);
    led(fall, [x, fall.y(1005)], [x, fall.y(1005)]);
    assert.deepEqual(fall.posted, [["pick", "e"], ["pick", "c"]]);
});

test("the notes of an earlier change coming under the finger take nothing from it", () => {
    const fall = editing({ selected: "b" });
    const told = (waits) => ({ step: 120, selected: "b", changed: [], names: NAMES, written: "written", waits });
    const at = () => fall.view.scene(fall.view.layout).lanes.find((lane) => lane.note.id === "b").note;
    led(fall, [fall.x(64), fall.y(700)], [fall.x(67), fall.y(700)]);
    fall.view.edit(told(true));
    assert.equal(at().pitch, 67, "it stays while its change is on its way");
    fall.down(1, fall.x(67), fall.y(700));
    fall.move(1, fall.x(67), fall.y(820));
    fall.view.load(packed(NOTES.map((note) => note.id === "b" ? { ...note, pitch: 67 } : note)));
    fall.view.edit(told(false));
    fall.move(1, fall.x(67), fall.y(940));
    fall.up(1, fall.x(67), fall.y(940));
    assert.deepEqual(without(fall.posted, "key"), [["change", "b", 67, 480, 480], ["change", "b", 67, 720, 480]]);
    fall.view.edit(told(false));
    assert.deepEqual([at().pitch, at().onset], [67, 480], "one refused is back where it was");
});

test("a note not chosen is not led: the lanes go under the finger, as they do anywhere", () => {
    const fall = editing({ selected: "b" });
    led(fall, [fall.x(72), fall.y(2400)], [fall.x(72), fall.y(2400) + 60]);
    assert.ok(fall.posted.some(([kind]) => kind === "drag"));
    assert.deepEqual(fall.posted.filter(([kind]) => kind === "change" || kind === "pick"), []);
});

test("a second finger before the note is led makes the two a pinch; once it is led, the second is no one's", () => {
    const fall = editing({ selected: "b" });
    const scale = fall.view.scale;
    const [x, y] = [fall.x(64), fall.y(700)];
    fall.down(1, x, y);
    fall.down(2, x, y - 100);
    fall.move(2, x, y - 200);
    fall.up(2, x, y - 200);
    fall.up(1, x, y);
    assert.notEqual(fall.view.scale, scale);
    assert.deepEqual(fall.posted.filter(([kind]) => kind === "change"), []);
    const led2 = editing({ selected: "b" });
    const before = led2.view.scale;
    led2.down(1, led2.x(64), led2.y(700));
    led2.move(1, led2.x(65), led2.y(700));
    led2.down(2, 600, 100);
    led2.move(2, 600, 10);
    led2.up(2, 600, 10);
    led2.up(1, led2.x(65), led2.y(700));
    assert.equal(led2.view.scale, before);
    assert.deepEqual(without(led2.posted, "key"), [["change", "b", 65, 480, 480]]);
});

test("the step's lines stand in the lanes, eighths whole and the finer ones dotted, and go with the editing", () => {
    const fall = editing();
    const lines = () => fall.view.scene(fall.view.layout);
    assert.deepEqual([lines().beats.length, lines().steps.length], [14, 16]);
    fall.view.edit({ step: 160, selected: null, changed: [], names: NAMES, written: "written", waits: false });
    assert.deepEqual([lines().beats.length, lines().steps.length], [6, 16], "triplets meet the eighths on the beats alone");
    fall.view.edit(null);
    assert.deepEqual([lines().beats.length, lines().steps.length], [6, 0]);
});

test("a note changed is rimmed with its place as written dashed, and the plate of the one chosen says what was there", () => {
    const fall = editing({ selected: "b", changed: [{ id: "b", was: { pitch: 63, onset: 480, length: 480, name: "D♯" } }, { id: "d", was: null }] });
    fall.lanes.log.length = 0;
    fall.view.wake();
    page.frame();
    const drawn = fall.lanes.log;
    assert.ok(drawn.includes("setLineDash [4,4]"), "as written");
    assert.equal(drawn.filter((line) => line.startsWith("arc ")).length, 2, "two handles");
    assert.ok(drawn.some((line) => line.startsWith('fillText "written D♯"')));
});
