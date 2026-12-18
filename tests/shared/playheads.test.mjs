// Tests for the sound's cursor on the score (the playback model's black playhead since v0.5.2; one cursor since the kit
// «Полка» of 17.12, C-01…C-08), run in Node on the compiled modules:   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { playheadsOf } from "../../src/shared/wwwroot/js/score/playheads.js";
import { viewOf } from "../../src/shared/wwwroot/js/playback/playback-model.js";

test("one cursor (17.12): the score draws the model's position only, never a second line held to the selection", () => {
    const selection = { start: 960, end: 1920 };
    for (const [tick, transport] of [[480, "playing"], [1200, "stopped"], [2400, "playing"], [2400, "stopped"]]) {
        const view = viewOf({ selection, loop: true, tick, transport });
        assert.deepEqual(playheadsOf(view), { global: tick, globalPlays: transport === "playing" }, `${tick} ${transport}`);
    }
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
        marks.place({ global: 480, globalPlays: false });
        assert.equal(black().hidden, false, "it always shows where the music is");
        assert.equal(black().style.transform, "translate(147px, 60px)", "at the place, from the top staff");
        assert.equal(black().style.height, "80px", "across the staves");
        assert.ok(black().classList.contains(STOP_CLASS), "quieter while the piece stands");
        assert.equal(black().classList.contains(HELD_CLASS), false);
        assert.deepEqual(host.children.map((child) => child.className.split(" ")[0]), [BLACK_CLASS], "no track and no dot under the system");
        const words = () => black().children.find((child) => child.className === "words");
        assert.equal(words(), undefined, "no words while it is not held");
        marks.place({ global: 1440, globalPlays: true, held: true, words: "такт 3 · проходимые ноты звучат" });
        assert.equal(black().style.transform, "translate(243px, 60px)", "it follows the pen, playing or not");
        assert.ok(black().classList.contains(HELD_CLASS), "held, wider");
        assert.equal(black().classList.contains(STOP_CLASS), false, "playing");
        assert.equal(words().textContent, "такт 3 · проходимые ноты звучат", "held, the app's words beside it (C-06)");
        assert.equal(words().hidden, false);
        marks.place({ global: 1440, globalPlays: true, words: "такт 3 · проходимые ноты звучат" });
        assert.equal(black().classList.contains(HELD_CLASS), false, "let go, it stays where it was");
        assert.equal(words().hidden, true, "let go, its words go, even before the app takes them back");
        assert.ok(black().classList.contains("grip"), "the line itself takes the pen or a finger");
        black().listeners.pointerdown({});
        assert.deepEqual(grabbed, ["black"]);
        marks.place({ global: null, globalPlays: false });
        assert.equal(black().hidden, true, "no place, no line");
    } finally {
        delete globalThis.document;
    }
});

test("the cursor's line is reported as its handle from its top to its bottom, and nothing else is (v1.11, 17.12)", async () => {
    globalThis.document = { createElement: () => new FakeMark(), documentElement: {} };
    try {
        const { ScorePlayheadMarks, BLACK_CLASS } = await import("../../src/shared/wwwroot/js/score/playheads.js");
        const host = new FakeMark();
        const bar = { left: 100, right: 300, top: 50, bottom: 150, system: 0 };
        const marks = new ScorePlayheadMarks(host, { at: (tick) => ({ x: 100 + tick / 10, top: 60, bottom: 140, bar }), grab: () => {} });
        marks.place({ global: 480, globalPlays: false });
        const black = host.children.find((child) => child.className.split(" ").includes(BLACK_CLASS));
        black.box = { left: 146, top: 52, width: 2, height: 96, bottom: 148 };
        assert.deepEqual(marks.grips(), [{ handle: "black", x: 147, y: 100, top: 52, bottom: 148 }]);
        assert.equal(host.children.length, 1, "one mark: no second line, no knob");
        marks.place({ global: null, globalPlays: false });
        assert.deepEqual(marks.grips(), [], "hidden, no handle");
    } finally {
        delete globalThis.document;
    }
});
