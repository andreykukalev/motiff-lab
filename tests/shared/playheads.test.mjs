// Tests for the playheads of version 0.5 (once the experiment Two playheads and modes; product spec two-playheads; v0.5.2), run in
// Node on the compiled modules:   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { edgeOf, playheadsOf } from "../../src/shared/wwwroot/js/score/playheads.js";
import { viewOf } from "../../src/shared/wwwroot/js/playback/playback-model.js";

test("both apps draw both playheads of the playback model: black at the position, blue held to the selection (#495 UX-10)", () => {
    const selection = { start: 960, end: 1920 };
    const before = viewOf({ selection, loop: false, tick: 480, transport: "playing" });
    assert.deepEqual(playheadsOf(before, selection), { global: 480, selection: 960, globalPlays: true, selectionAtEnd: false, follow: "global" });
    const inside = viewOf({ selection, loop: true, tick: 1200, transport: "stopped" });
    assert.deepEqual(playheadsOf(inside, selection), { global: 1200, selection: 1200, globalPlays: false, selectionAtEnd: false, follow: "global" }, "together inside, the dot hollow when it stands");
    const after = viewOf({ selection, loop: false, tick: 2400, transport: "playing" });
    assert.deepEqual(playheadsOf(after, selection), { global: 2400, selection: 1920, globalPlays: true, selectionAtEnd: true, follow: "global" }, "blue stands at the end, black goes on");
    const none = viewOf({ selection: null, loop: true, tick: 1200, transport: "playing" });
    assert.equal(playheadsOf(none, null).selection, null, "no blue without a selection");
    const waiting = viewOf({ selection, loop: true, tick: 2400, transport: "stopped" });
    assert.deepEqual(playheadsOf(waiting, selection), { global: 2400, selection: 960, globalPlays: false, selectionAtEnd: false, follow: "global" }, "stopped outside with Цикл on, blue waits at the start Play will play from");
});

test("the blue playhead standing at a bar line stands at the right edge of the selection's last bar, not on the next line", () => {
    const last = { tick: 960, end: 1920, left: 100, right: 300, top: 50, bottom: 150 };
    const next = { tick: 1920, end: 2880, left: 40, right: 240, top: 250, bottom: 350 };
    const atEnd = { x: 40, top: 250, bottom: 350, bar: next };
    const beforeEnd = { x: 296, top: 50, bottom: 150, bar: last };
    assert.deepEqual(edgeOf(atEnd, beforeEnd, 1920), { x: 300, top: 50, bottom: 150, bar: last });
    const midBar = { x: 180, top: 50, bottom: 150, bar: last };
    assert.deepEqual(edgeOf(midBar, beforeEnd, 1440), midBar, "an end inside a bar stays where it lies");
    assert.deepEqual(edgeOf(undefined, beforeEnd, 1920), { x: 300, top: 50, bottom: 150, bar: last }, "the piece's end");
});

/** The few parts of the DOM the playheads' marks use. */
class FakeMark {
    constructor() {
        this.className = "";
        this.style = {};
        this.hidden = false;
        this.children = [];
        this.parentElement = null;
        this.listeners = {};
        const owner = this;
        this.classList = {
            add: (name) => { owner.className = [...new Set([...owner.className.split(" ").filter(Boolean), name])].join(" "); },
            remove: (name) => { owner.className = owner.className.split(" ").filter((one) => one && one !== name).join(" "); },
            toggle: (name, on) => (on ? owner.classList.add(name) : owner.classList.remove(name)),
            contains: (name) => owner.className.split(" ").includes(name),
        };
    }

    setAttribute() {}

    addEventListener(name, listener) {
        this.listeners[name] = listener;
    }

    append(...children) {
        for (const child of children) {
            child.parentElement = this;
            this.children.push(child);
        }
    }

    remove() {
        this.parentElement = null;
    }

    get isConnected() {
        return this.parentElement !== null;
    }

    get firstElementChild() {
        return this.children[0] ?? null;
    }

    /** The box a test gives the mark, as the page would lay it out. */
    getBoundingClientRect() {
        return this.box;
    }
}

test("the black playhead is a line across the staves at its place, itself its handle, with no track or dot between the systems (v1.11)", async () => {
    globalThis.document = { createElement: () => new FakeMark(), documentElement: {} };
    try {
        const { ScorePlayheadMarks, BLACK_CLASS, HELD_CLASS, STOP_CLASS } = await import("../../src/shared/wwwroot/js/score/playheads.js");
        const host = new FakeMark();
        const bar = { left: 100, right: 300, top: 50, bottom: 150, system: 0 };
        const grabbed = [];
        const marks = new ScorePlayheadMarks(host, { at: (tick) => ({ x: 100 + tick / 10, top: 60, bottom: 140, bar }), grab: (handle) => grabbed.push(handle) });
        const black = () => host.children.find((child) => child.className.split(" ").includes(BLACK_CLASS));
        marks.place({ global: 480, selection: null, globalPlays: false });
        assert.equal(black().hidden, false, "it always shows where the music is");
        assert.equal(black().style.transform, "translate(147px, 60px)", "at the place, from the top staff");
        assert.equal(black().style.height, "80px", "across the staves");
        assert.ok(black().classList.contains(STOP_CLASS), "quieter while the piece stands");
        assert.equal(black().classList.contains(HELD_CLASS), false);
        assert.deepEqual(host.children.map((child) => child.className.split(" ")[0]), [BLACK_CLASS], "no track and no dot under the system");
        marks.place({ global: 1440, selection: null, globalPlays: true, held: true });
        assert.equal(black().style.transform, "translate(243px, 60px)", "it follows the pen, playing or not");
        assert.ok(black().classList.contains(HELD_CLASS), "held, in full ink");
        assert.equal(black().classList.contains(STOP_CLASS), false, "playing, in full ink");
        marks.place({ global: 1440, selection: null, globalPlays: true });
        assert.equal(black().classList.contains(HELD_CLASS), false, "let go, it stays where it was");
        assert.ok(black().classList.contains("grip"), "the line itself takes the pen or a finger");
        black().listeners.pointerdown({});
        assert.deepEqual(grabbed, ["black"]);
        marks.place({ global: null, selection: null, globalPlays: false });
        assert.equal(black().hidden, true, "no place, no line");
    } finally {
        delete globalThis.document;
    }
});

test("the black line is reported as a handle from its top to its bottom, the knob as its centre, for the iPad's finger rule (v1.11)", async () => {
    globalThis.document = { createElement: () => new FakeMark(), documentElement: {} };
    try {
        const { ScorePlayheadMarks, BLACK_CLASS } = await import("../../src/shared/wwwroot/js/score/playheads.js");
        const host = new FakeMark();
        const bar = { left: 100, right: 300, top: 50, bottom: 150, system: 0 };
        const marks = new ScorePlayheadMarks(host, { at: (tick) => ({ x: 100 + tick / 10, top: 60, bottom: 140, bar }), grab: () => {} });
        marks.place({ global: 480, selection: 960, globalPlays: false });
        const black = host.children.find((child) => child.className.split(" ").includes(BLACK_CLASS));
        const line = host.children.find((child) => child.className.split(" ").includes("ph-sel"));
        black.box = { left: 146, top: 52, width: 2, height: 96, bottom: 148 };
        line.firstElementChild.box = { left: 190, top: 28, width: 12, height: 16, bottom: 44 };
        assert.deepEqual(marks.grips(), [
            { handle: "black", x: 147, y: 100, top: 52, bottom: 148 },
            { handle: "blue", x: 196, y: 36, top: 36, bottom: 36 },
        ]);
        marks.place({ global: null, selection: null, globalPlays: false });
        assert.deepEqual(marks.grips(), [], "hidden, no handle");
    } finally {
        delete globalThis.document;
    }
});
