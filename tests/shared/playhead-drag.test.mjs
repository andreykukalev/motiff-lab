// Tests for dragging the playheads (v0.5.2, #495 UX-08 and UX-10, slice I3): the point to a tick along a bar's onsets
// (tickInBar), the sixteenth grid and the limits (snapTick, scoreDragTick), the frame-by-frame sending (PlayheadDrag), and
// the score's handles, whose press goes no further, so a drag never selects a bar (ScoreGrab). In Node on the compiled modules:   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { DRAG_GRID, PlayheadDrag, barOf, lineTakesHead, snapTick } from "../../src/shared/wwwroot/js/playback/playhead-drag.js";
import { placeInBar, tickInBar } from "../../src/shared/wwwroot/js/score/score-geometry.js";
import { ScoreGrab, scoreDragTick } from "../../src/shared/wwwroot/js/score/playhead-grab.js";

const bar = { tick: 1920, end: 3840, left: 100, right: 500, top: 0, bottom: 80 };
const onsets = [{ tick: 1920, x: 120 }, { tick: 2400, x: 200 }, { tick: 2880, x: 360 }, { tick: 3360, x: 420 }];

// The page's `drag-start`, a finger's (short-press.ts).
globalThis.document ??= { documentElement: null };
globalThis.getComputedStyle ??= () => ({ getPropertyValue: () => "10px" });

test("the tick at an x is the playhead's place the other way round, along the bar's onsets", () => {
    for (const tick of [1920, 2000, 2400, 2700, 3000, 3500, 3800]) {
        assert.ok(Math.abs(tickInBar(bar, onsets, placeInBar(bar, onsets, tick)) - tick) < 1e-9, `tick ${tick}`);
    }
    assert.equal(tickInBar(bar, onsets, 40), 1920, "left of the bar: its start");
    assert.equal(tickInBar(bar, onsets, 900), 3840, "right of it: its end");
    assert.equal(tickInBar(bar, [], 300), 2880, "a bar without notes is crossed evenly");
});

test("a dragged place goes to the sixteenth grid of its bar, never past the bar's last sixteenth", () => {
    assert.equal(DRAG_GRID, 120);
    const span = { start: 1920, end: 3840 };
    assert.equal(snapTick(2000, span), 2040, "the nearest sixteenth");
    assert.equal(snapTick(1979, span), 1920);
    assert.equal(snapTick(3830, span), 3720, "the bar's last sixteenth, not the next bar");
    assert.equal(snapTick(100, span), 1920, "before the bar: its start");
    assert.equal(snapTick(2041.6, span), 2040, "a whole tick");
});

test("held to the selection, the blue playhead stays from its start to its last sixteenth", () => {
    const span = { start: 1920, end: 3840 };
    const selection = { start: 2400, end: 3360 };
    assert.equal(snapTick(2000, span, selection), 2400);
    assert.equal(snapTick(3500, span, selection), 3240, "the last sixteenth before the end");
    assert.equal(snapTick(2890, span, selection), 2880);
    assert.equal(snapTick(2950, span, { start: 2400, end: 2950 }), 2880, "an end off the grid");
    assert.equal(snapTick(1000, span, { start: 2410, end: 2420 }), 2410, "a selection shorter than a sixteenth: its start");
});

test("the bar of a tick, the last one past the end", () => {
    const bars = [{ start: 0, end: 1920 }, { start: 1920, end: 3840 }];
    assert.equal(barOf(bars, 2000), bars[1]);
    assert.equal(barOf(bars, 1920), bars[1]);
    assert.equal(barOf(bars, 9000), bars[1]);
    assert.equal(barOf(bars, -5), bars[0]);
    assert.equal(barOf([], 10), undefined);
});

/** A score with two bars on a line, as the drag reads it. */
function fakeGeometry() {
    const first = { ...bar, tick: 0, end: 1920, left: 100, right: 500, id: "m1" };
    const second = { ...bar, tick: 1920, end: 3840, left: 500, right: 900, id: "m2" };
    const bars = [first, second];
    return {
        bars,
        barNear: (x) => (x < 500 ? first : second),
        barAt: (tick) => bars.find((one) => tick >= one.tick && tick < one.end),
        tickAt: (one, x) => tickInBar(one, [], x),
        onsets: () => [],
        playhead: (tick) => ({ x: 0, top: 0, bottom: 80, bar: bars.find((one) => tick >= one.tick && tick < one.end) }),
    };
}

test("on the score the black playhead follows the pointer across bars (#543 5, B5 gone), the blue one keeps to the selection", () => {
    const geometry = fakeGeometry();
    const [, second] = geometry.bars;
    const none = () => undefined;
    assert.equal(scoreDragTick(geometry, none, "black", { x: 300, y: 40 }, null), 960);
    assert.equal(scoreDragTick(geometry, none, "black", { x: 700, y: 40 }, null), 2880, "over the next bar it goes into that bar");
    const selection = { start: 960, end: 2880 };
    assert.equal(scoreDragTick(geometry, none, "black", { x: 880, y: 40 }, selection), 3720, "the black one goes past the selection");
    assert.equal(scoreDragTick(geometry, none, "blue", { x: 600, y: 40 }, selection), 2400, "inside the selection, in the bar under it");
    assert.equal(scoreDragTick(geometry, none, "blue", { x: 880, y: 40 }, selection), 2760, "past the selection: its last sixteenth");
    assert.equal(scoreDragTick(geometry, none, "blue", { x: 120, y: 40 }, selection), 960, "before it: its start");
    assert.equal(scoreDragTick(geometry, none, "blue", { x: 300, y: 40 }, null), undefined, "no blue playhead without a selection");
    assert.equal(second.tick, 1920);
});

test("only the stylus in the stylus mode, selecting by its place, leaves the playhead line to the frame on the score (Andrei, 2026-11-17, INK-01)", () => {
    assert.equal(lineTakesHead("pen", true, true), false, "«Только Apple Pencil» on, Select: the stylus draws a frame on the line");
    assert.equal(lineTakesHead("pen", false, true), true, "«Только Apple Pencil» off: no stylus mode, the Pencil takes the line as a finger");
    assert.equal(lineTakesHead("pen", true, false), true, "the stylus in Navigate, or with the place rule off, takes the line");
    assert.equal(lineTakesHead("touch", true, true), true, "a finger takes the line");
    assert.equal(lineTakesHead("touch", false, true), true, "a finger takes the line without the stylus mode too");
});

/** A drag that sends to a list, with the frames run by hand and the clock set by hand. */
function fakeDrag() {
    const sent = [];
    const frames = [];
    const clock = { now: 0 };
    const drag = new PlayheadDrag((message) => sent.push(message), (run) => frames.push(run), () => clock.now);
    const frame = () => frames.splice(0).forEach((run) => run());
    return { drag, sent, frame, clock };
}

test("a drag is taken by its first move, sends the newest place once a frame and the last place before letting go", () => {
    const { drag, sent, frame } = fakeDrag();
    assert.equal(drag.grab("black", 1), true);
    assert.equal(drag.grab("blue", 2), false, "one playhead at a time");
    assert.deepEqual(sent, [], "a press alone is not a drag");
    assert.equal(drag.heard(480), 480, "the player's place until it moves");
    drag.move(1, 600);
    drag.move(1, 720);
    drag.move(2, 840);
    assert.equal(drag.heard(480), 720, "the place dragged to shows at once");
    frame();
    frame();
    drag.move(1, 840);
    drag.release(1);
    frame();
    assert.deepEqual(sent, [
        { phase: "grab", handle: "black" },
        { phase: "move", handle: "black", tick: 720 },
        { phase: "move", handle: "black", tick: 840 },
        { phase: "release", handle: "black" },
    ]);
});

test("taken at once while the music plays, the press tells the host at the start and a tap lets go (#533 4)", () => {
    const { drag, sent, frame } = fakeDrag();
    assert.equal(drag.grab("black", 1, true), true);
    assert.deepEqual(sent, [{ phase: "grab", handle: "black" }], "playback stands as soon as it is held");
    assert.equal(drag.heard(480), 480, "the place the player stood at, until it moves");
    drag.release(1);
    assert.deepEqual(sent.at(-1), { phase: "release", handle: "black" }, "a tap plays on");
    sent.length = 0;
    drag.grab("black", 1, true);
    drag.move(1, 720);
    frame();
    drag.release(1);
    assert.deepEqual(sent, [
        { phase: "grab", handle: "black" },
        { phase: "move", handle: "black", tick: 720 },
        { phase: "release", handle: "black" },
    ], "taken once: the first move does not take it again");
});

test("a tap on a handle sends nothing, and after a drag the place shows until the player reports it", () => {
    const { drag, sent, clock } = fakeDrag();
    drag.grab("blue", 1);
    drag.release(1);
    assert.deepEqual(sent, []);
    drag.grab("blue", 1);
    drag.move(1, 1200);
    drag.release();
    assert.equal(drag.heard(480), 1200, "the player has not caught up");
    assert.equal(drag.heard(1200), 1200);
    assert.equal(drag.heard(500), 500, "caught up, the player's place again");
    drag.grab("blue", 1);
    drag.move(1, 1320);
    drag.release(1);
    clock.now = 1000;
    assert.equal(drag.heard(480), 480, "or after a moment");
});

/** An element as the score's handles are, enough for the drag: listeners, the pointer's capture. */
class FakeElement {
    constructor() {
        this.listeners = new Map();
        this.captured = new Set();
    }

    addEventListener(name, listener) {
        this.listeners.set(name, [...(this.listeners.get(name) ?? []), listener]);
    }

    removeEventListener(name, listener) {
        this.listeners.set(name, (this.listeners.get(name) ?? []).filter((one) => one !== listener));
    }

    setPointerCapture(id) {
        this.captured.add(id);
    }

    hasPointerCapture(id) {
        return this.captured.has(id);
    }

    releasePointerCapture(id) {
        this.captured.delete(id);
    }

    fire(name, event) {
        for (const listener of this.listeners.get(name) ?? []) {
            listener(event);
        }
    }
}

function pointer(element, fields) {
    const event = { pointerId: 1, pointerType: "pen", button: 0, x: 0, y: 40, currentTarget: element, stopped: false, prevented: false, ...fields };
    event.stopPropagation = () => { event.stopped = true; };
    event.preventDefault = () => { event.prevented = true; };
    return event;
}

test("a press on a score handle is the handle's alone: captured, never passed on, so no bar is selected", () => {
    globalThis.HTMLElement = FakeElement;
    const geometry = fakeGeometry();
    const sent = [];
    const frames = [];
    let writes = false;
    const grab = new ScoreGrab({
        geometry: () => geometry,
        onsetOf: () => undefined,
        selection: () => null,
        takes: (type) => type !== "pen" || !writes,
        point: (event) => ({ x: event.x, y: event.y }),
        moved: () => { moves += 1; },
    }, new PlayheadDrag((message) => sent.push(message), (run) => frames.push(run)));
    let moves = 0;
    const dot = new FakeElement();
    const down = pointer(dot, { x: 160 });
    grab.begin("black", down);
    assert.equal(down.stopped, true, "the selection layer and the tap on a beat never see it");
    assert.equal(down.prevented, true);
    assert.equal(dot.hasPointerCapture(1), true, "the handle keeps the pointer");
    assert.equal(grab.held, "black", "held, the black playhead's line shows at once (#543 5)");
    assert.equal(moves, 1);
    dot.fire("pointermove", pointer(dot, { x: 162 }));
    assert.deepEqual(sent, [], "a tap's wobble moves nothing");
    const move = pointer(dot, { x: 700 });
    dot.fire("pointermove", move);
    assert.equal(move.stopped, true);
    frames.splice(0).forEach((run) => run());
    dot.fire("pointerup", pointer(dot, {}));
    assert.deepEqual(sent, [{ phase: "grab", handle: "black" }, { phase: "move", handle: "black", tick: 2880 }, { phase: "release", handle: "black" }], "the black playhead goes into the next bar");
    assert.equal(dot.hasPointerCapture(1), false);
    assert.equal(grab.held, null, "let go, the line goes");

    writes = true;
    const pen = pointer(dot, { x: 160 });
    grab.begin("black", pen);
    assert.equal(pen.stopped, false, "where the Pencil writes, it writes");
    const finger = pointer(dot, { x: 160, pointerType: "touch", pointerId: 2 });
    grab.begin("black", finger);
    assert.equal(finger.stopped, true, "a finger takes the handle there");
    dot.fire("pointermove", pointer(dot, { x: 300, pointerId: 2 }));
    dot.fire("lostpointercapture", pointer(dot, { pointerId: 2 }));
    assert.deepEqual(sent.slice(3).map((message) => message.phase), ["grab", "move", "release"], "a lost pointer lets the playhead go");
    delete globalThis.HTMLElement;
});

test("a press on a handle let go where it was taken is a tap at its point; the click after a drag is none (v1.11, E-shelf-5)", () => {
    globalThis.HTMLElement = FakeElement;
    const geometry = fakeGeometry();
    const sent = [];
    const tapped = [];
    const grab = new ScoreGrab({
        geometry: () => geometry,
        onsetOf: () => undefined,
        selection: () => null,
        takes: () => true,
        point: (event) => ({ x: event.x, y: event.y }),
        moved: () => {},
        tapped: (handle, event) => tapped.push([handle, event.x]),
    }, new PlayheadDrag((message) => sent.push(message), (run) => run()));
    const line = new FakeElement();
    grab.begin("black", pointer(line, { x: 175, type: "pointerdown" }));
    line.fire("pointermove", pointer(line, { x: 177 }));
    line.fire("pointerup", pointer(line, { x: 177, type: "pointerup" }));
    assert.deepEqual(sent, [], "a tap moves nothing");
    assert.deepEqual(tapped, [["black", 177]], "the page takes it as a tap where it was let go, 15 px beside the line as anywhere");
    assert.equal(grab.swallowsClick(), false, "its click is a tap on the score, before v1.11 dropped on the handle's 44 px strip");

    grab.begin("black", pointer(line, { x: 175, type: "pointerdown" }));
    line.fire("pointermove", pointer(line, { x: 300 }));
    line.fire("pointerup", pointer(line, { x: 300, type: "pointerup" }));
    assert.deepEqual(tapped, [["black", 177]], "a drag is no tap");
    assert.equal(grab.swallowsClick(), true, "the click it brings is no tap on the score");
    assert.equal(grab.swallowsClick(), false, "once");

    grab.begin("black", pointer(line, { x: 175, type: "pointerdown" }));
    line.fire("pointermove", pointer(line, { x: 300 }));
    line.fire("pointerup", pointer(line, { x: 300, type: "pointerup" }));
    grab.begin("black", pointer(line, { x: 175, type: "pointerdown" }));
    assert.equal(grab.swallowsClick(), false, "a drag that brought no click (a finger) swallows no later press's");
    line.fire("pointerup", pointer(line, { x: 175, type: "pointerup" }));
    delete globalThis.HTMLElement;
});

test("a finger that slips on a handle still taps it, up to `drag-start`; the stylus drags from 4 pixels on (IN-01)", () => {
    globalThis.HTMLElement = FakeElement;
    const geometry = fakeGeometry();
    const sent = [];
    const grab = new ScoreGrab({
        geometry: () => geometry,
        onsetOf: () => undefined,
        selection: () => null,
        takes: () => true,
        point: (event) => ({ x: event.x, y: event.y }),
        moved: () => {},
    }, new PlayheadDrag((message) => sent.push(message.phase), (run) => run()));
    const line = new FakeElement();
    const slipped = (pointerType, by) => {
        sent.length = 0;
        grab.begin("black", pointer(line, { x: 160, pointerType, type: "pointerdown" }));
        line.fire("pointermove", pointer(line, { x: 160 + by, pointerType }));
        line.fire("pointerup", pointer(line, { x: 160 + by, pointerType, type: "pointerup" }));
        return sent.includes("move");
    };
    assert.equal(slipped("touch", 9), false);
    assert.equal(slipped("touch", 10), true);
    assert.equal(slipped("pen", 3), false);
    assert.equal(slipped("pen", 4), true);
    delete globalThis.HTMLElement;
});

test("a quick drag goes to where it was let go, though its last moves, or all of them, were never told (E-pagecursor-8)", () => {
    globalThis.HTMLElement = FakeElement;
    const geometry = fakeGeometry();
    const sent = [];
    const tapped = [];
    const grab = new ScoreGrab({
        geometry: () => geometry,
        onsetOf: () => undefined,
        selection: () => null,
        takes: () => true,
        point: (event) => ({ x: event.x, y: event.y }),
        moved: () => {},
        tapped: (handle, event) => tapped.push([handle, event.x]),
    }, new PlayheadDrag((message) => sent.push(message), (run) => run()));
    const line = new FakeElement();
    const drag = (...moves) => {
        sent.length = 0;
        grab.begin("black", pointer(line, { x: 160, type: "pointerdown" }));
        moves.forEach((x) => line.fire("pointermove", pointer(line, { x })));
        line.fire("pointerup", pointer(line, { x: 700, type: "pointerup" }));
        return sent.map((message) => message.tick ?? message.phase);
    };
    assert.deepEqual(drag(), ["grab", 2880, "release"], "no move told");
    assert.equal(drag(300).at(-2), 2880, "the last move not told");
    assert.deepEqual(tapped, [], "neither is a tap");
    assert.equal(grab.swallowsClick(), true, "nor its click");

    sent.length = 0;
    grab.begin("black", pointer(line, { x: 160, type: "pointerdown" }));
    line.fire("pointercancel", pointer(line, { x: 700, type: "pointercancel" }));
    assert.deepEqual(sent, [], "a press the system took away moves nothing");
    delete globalThis.HTMLElement;
});

test("a handle pressed by a pointer already gone holds nothing, so the next press takes it (#543 9)", () => {
    globalThis.HTMLElement = FakeElement;
    const geometry = fakeGeometry();
    const sent = [];
    const drag = new PlayheadDrag((message) => sent.push(message), (run) => run());
    const grab = new ScoreGrab({
        geometry: () => geometry,
        onsetOf: () => undefined,
        selection: () => null,
        takes: () => true,
        point: (event) => ({ x: event.x, y: event.y }),
        moved: () => {},
    }, drag);
    const gone = new FakeElement();
    gone.setPointerCapture = () => { throw new Error("InvalidPointerId"); };
    grab.begin("black", pointer(gone, { x: 160 }));
    assert.equal(grab.held, null, "before 0.5.7 the playhead stayed taken and every later press on a handle did nothing");
    const dot = new FakeElement();
    grab.begin("black", pointer(dot, { x: 160, pointerId: 2 }));
    assert.equal(grab.held, "black");
    dot.fire("pointerup", pointer(dot, { pointerId: 2 }));
    assert.equal(grab.held, null);
    delete globalThis.HTMLElement;
});
