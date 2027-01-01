// Selection by the place of the touch on the score's page (v0.6.2, #601 H items 1-4, 8, 9): Scripts/score/
// selection-place-layer.ts over a small stand-in for the page (one system of four bars, two staves). The Pencil draws a new
// passage from outside (the old one dashed meanwhile), moves an edge from its grip, extends from inside, taps a bar, a note
// head or the margin, double taps inside to zoom; a finger beside it scrolls; with the rule off nothing is taken. Since
// v0.6.3 (#608) a new passage is drawn with a dashed rectangle, from the margin too, and the stylus' touches never move the
// page while the rule is on.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { HOLD_MS } from "../../src/shared/wwwroot/js/selection/selection-gesture.js";

class FakeElement {
    constructor(own = false) {
        this.own = own;
        this.className = "";
        this.style = {};
        Object.defineProperty(this.style, "setProperty", { value: (name, value) => (this.style[name] = value) });
        this.attributes = {};
        this.parent = null;
    }
    setAttribute(name, value) {
        this.attributes[name] = value;
    }
    closest() {
        return this.own ? this : null;
    }
    remove() {
        this.parent?.children.splice(this.parent.children.indexOf(this), 1);
        this.parent = null;
    }
}

class FakeRoot {
    constructor() {
        this.children = [];
        this.listeners = {};
        this.scrollLeft = 0;
        this.scrollTop = 0;
    }
    addEventListener(name, listener) {
        this.listeners[name] = listener;
    }
    removeEventListener() {}
    getBoundingClientRect() {
        return { left: 0, top: 0 };
    }
    setPointerCapture() {}
    append(...elements) {
        for (const element of elements) {
            element.parent = this;
            this.children.push(element);
        }
    }
    querySelectorAll(selector) {
        const names = selector.split(",").map((part) => part.trim().replace(":scope > .", ""));
        return this.children.filter((child) => names.some((name) => child.className.split(" ").includes(name)));
    }
}

globalThis.document = { createElement: () => new FakeElement() };
globalThis.window = {
    addEventListener() {},
    removeEventListener() {},
    setTimeout: (callback, ms) => setTimeout(callback, ms),
    requestAnimationFrame: () => 0,
    cancelAnimationFrame() {},
    scrollBy() {},
    innerHeight: 1000,
};
globalThis.Element = FakeElement;
// The kit's measures the layer reads (polka-tokens.css): an edge's ring 18 under brackets 3 wide, the edge's zone 48, a tap's slop 10.
const TOKENS = { "--polka-measure-place-bracket-width": "3px", "--polka-measure-place-ring": "18px", "--polka-size-hit-place-edge": "48px", "--polka-measure-drag-start": "10px" };
globalThis.getComputedStyle = () => ({ getPropertyValue: (name) => TOKENS[name] ?? "" });

const { PlaceLayer } = await import("../../src/shared/wwwroot/js/score/selection-place-layer.js");
const { edgeHandles } = await import("../../src/shared/wwwroot/js/selection/selection-places.js");

const BAR = 1920;
const staves = [{ n: 1, top: 100, bottom: 180 }, { n: 2, top: 220, bottom: 300 }];
const bars = [0, 1, 2, 3].map((i) => ({ tick: i * BAR, end: (i + 1) * BAR, left: 100 + i * 200, right: 300 + i * 200, top: 100, bottom: 300, system: 0, staves }));
const xOf = (tick) => 100 + (tick / BAR) * 200;
const geometry = {
    bars,
    systems: [{ left: 100, right: 900, top: 100, bottom: 300, bars: [0, 1, 2, 3] }],
    notes: [{ id: "n1", cx: 150, cy: 140 }],
    barNear: (x) => bars.find((bar) => x >= bar.left && x < bar.right) ?? (x < 100 ? bars[0] : bars[3]),
    barAt: (tick) => bars.find((bar) => tick >= bar.tick && tick < bar.end),
    band: (start, end, _padding, only) => {
        const lanes = only === undefined ? staves : staves.filter((staff) => only.includes(staff.n));
        return [{ left: xOf(start), right: xOf(end), top: lanes[0].top - 8, bottom: lanes[lanes.length - 1].bottom + 8, system: 0 }];
    },
};

function page({ selection = { start: BAR, end: 2 * BAR }, on = true, view, grid, edges, handles, onNotes, rule = (type) => (type === "touch" ? "longPress" : "now") } = {}) {
    const root = new FakeRoot();
    const said = [];
    const drawBand = (range) => {
        for (const band of root.querySelectorAll(":scope > .sel-band")) {
            band.remove();
        }
        if (range !== null) {
            const band = new FakeElement();
            band.className = "sel-band";
            const [run] = geometry.band(range.start, range.end);
            Object.assign(band.style, { left: `${run.left}px`, top: `${run.top}px`, width: `${run.right - run.left}px`, height: `${run.bottom - run.top}px` });
            root.append(band);
        }
    };
    drawBand(selection);
    const layer = new PlaceLayer(root, {
        geometry: () => geometry,
        beats: { lines: () => null, lineX: (_bar, line) => xOf(line) },
        on: () => on,
        rule,
        selection: () => selection,
        show: (range) => {
            said.push({ show: range });
            drawBand(range ?? selection);
        },
        chosen: (range, how, _gesture, led) => said.push({ chosen: range, how, ...(led ? { led } : {}) }),
        picked: (id, how) => said.push({ picked: id, how }),
        cleared: () => said.push({ cleared: true }),
        zoom: () => said.push({ zoom: true }),
        tapped: (event) => said.push({ tapped: event.clientX }),
        view: view === undefined ? undefined : () => view,
        grid: grid === undefined ? undefined : () => grid,
        edges,
        handles: handles === undefined ? undefined : () => handles,
        onNotes,
    });
    let time = 0;
    const event = (x, y, pointerType = "pen") => ({ pointerId: 1, pointerType, isPrimary: true, button: 0, clientX: x, clientY: y, target: null, timeStamp: (time += 100) });
    const gesture = (points, pointerType) => {
        root.listeners.pointerdown(event(...points[0], pointerType));
        for (const point of points.slice(1)) {
            root.listeners.pointermove(event(...point, pointerType));
        }
        root.listeners.pointerup(event(...points[points.length - 1], pointerType));
    };
    return { root, layer, said, gesture, classes: () => root.children.map((child) => child.className) };
}

test("the Pencil draws a new passage from outside at once, the old one dashed meanwhile, and it replaces the selection", () => {
    const { root, said, layer } = page();
    root.listeners.pointerdown({ pointerId: 1, pointerType: "pen", isPrimary: true, button: 0, clientX: 650, clientY: 140, target: null });
    root.listeners.pointermove({ pointerId: 1, pointerType: "pen", clientX: 850, clientY: 150 });
    assert.ok(root.children.some((child) => child.className === "sel-ghost"), "the old selection is dashed");
    assert.equal(layer.active(), true);
    root.listeners.pointerup({ pointerId: 1, pointerType: "pen", clientX: 850, clientY: 150, timeStamp: 1 });
    const chosen = said.find((step) => step.chosen);
    assert.deepEqual(chosen, { chosen: { start: 2 * BAR, end: 4 * BAR }, how: "replace" }, "a stroke within the upper staff takes the bars on both staves");
    assert.equal(root.children.some((child) => child.className === "sel-ghost"), false);
    assert.equal(layer.swallowsClick(), true, "the click after it is no tap on the page");
});

test("a stroke within one staff or across the gap between the staves takes both hands (1.7.1)", () => {
    for (const stroke of [[[650, 140], [860, 160]], [[650, 140], [860, 260]], [[650, 240], [860, 260]]]) {
        const { said, gesture } = page();
        gesture(stroke);
        assert.ok(!("hand" in said.find((step) => step.chosen).chosen));
    }
});

test("an edge's grip, anywhere along the band's height, moves that edge", () => {
    const { said, gesture, root } = page();
    gesture([[505, 290], [700, 290]]);
    assert.deepEqual(said.find((step) => step.chosen), { chosen: { start: BAR, end: 3 * BAR }, how: "edit" });
    assert.ok(root.children.filter((child) => child.className.startsWith("sel-edge")).length === 2, "the edges are drawn over the band again");
});

test("an edge is drawn down to its foot (edgeHandles), under which score.css hangs the ring that takes a press, so the two cannot drift apart", () => {
    const { root, layer } = page();
    layer.decorate();
    const drawn = root.children.filter((child) => child.className.startsWith("sel-edge"))
        .map((edge) => ({ x: parseFloat(edge.style.left), y: parseFloat(edge.style.top) + parseFloat(edge.style.height) }));
    const band = root.children.find((child) => child.className === "sel-band");
    const box = { left: parseFloat(band.style.left), top: parseFloat(band.style.top), right: parseFloat(band.style.left) + parseFloat(band.style.width), bottom: parseFloat(band.style.top) + parseFloat(band.style.height) };
    assert.deepEqual(drawn, edgeHandles([box]));
});

test("an edge's ring takes a press in its touch target, also below the reach of the edge's line (E-pagecursor-3)", () => {
    const { said, gesture } = page();
    // The start's ring centre is at (300, 318.5); 18 under it is 28.5 under the foot, past EDGE_REACH (20) of the edge itself.
    gesture([[300, 336.5], [100, 336.5]]);
    assert.deepEqual(said.find((step) => step.chosen), { chosen: { start: 0, end: 2 * BAR }, how: "edit" }, "the start edge moved, no new passage drawn");
});

// «Лист на пюпитре» (kit rules, 21.12): the edges' handles show only while the place's panel is open; the host says so.
test("with the handles hidden the edges are plain and their rings take no press, while an edge's line still moves it", () => {
    const shown = page();
    shown.layer.decorate();
    assert.equal(shown.classes().filter((name) => name.startsWith("sel-edge")).some((name) => name.includes("plain")), false, "the rings show unless the host hides them");
    const hidden = page({ handles: false });
    hidden.layer.decorate();
    const edges = hidden.classes().filter((name) => name.startsWith("sel-edge"));
    assert.equal(edges.length, 2, "the edges keep their brackets");
    assert.ok(edges.every((name) => name.split(" ").includes("plain")), "no ring under them");
    // Where the ring's touch target reaches below the edge's own line (the test above): no ring, so no edge is taken.
    hidden.gesture([[300, 336.5], [100, 336.5]]);
    assert.equal(hidden.said.some((step) => step.how === "edit"), false, "no edge moved from where its ring would be");
    assert.equal(hidden.layer.handleAt({ pointerType: "pen", clientX: 300, clientY: 318.5 }), false, "no handle wins over a playhead there");
    const line = page({ handles: false });
    line.gesture([[505, 290], [700, 290]]);
    assert.deepEqual(line.said.find((step) => step.chosen), { chosen: { start: BAR, end: 3 * BAR }, how: "edit" }, "the edge's line still moves it");
});

test("a move from inside extends the selection, the addition dashed while it goes", () => {
    const { said, root } = page();
    root.listeners.pointerdown({ pointerId: 1, pointerType: "pen", isPrimary: true, button: 0, clientX: 400, clientY: 200, target: null });
    root.listeners.pointermove({ pointerId: 1, pointerType: "pen", clientX: 130, clientY: 200 });
    assert.ok(root.children.some((child) => child.className === "sel-add"));
    root.listeners.pointerup({ pointerId: 1, pointerType: "pen", clientX: 130, clientY: 200, timeStamp: 1 });
    assert.deepEqual(said.find((step) => step.chosen), { chosen: { start: 0, end: 2 * BAR }, how: "edit" });
});

test("taps: a bar outside selects it, a note head selects the note, the margin clears, inside nothing", () => {
    const bar = page();
    bar.gesture([[750, 260]]);
    assert.deepEqual(bar.said.find((step) => step.chosen), { chosen: { start: 3 * BAR, end: 4 * BAR }, how: "replace" });
    const note = page();
    note.gesture([[152, 143]]);
    assert.deepEqual(note.said.find((step) => step.picked), { picked: "n1", how: "replace" });
    const margin = page();
    margin.gesture([[500, 600]]);
    assert.ok(margin.said.some((step) => step.cleared));
    const inside = page();
    inside.gesture([[400, 200]]);
    assert.equal(inside.said.some((step) => step.chosen || step.cleared || step.zoom), false);
});

test("the kit «Полка»'s touch (2.0): a tap is the page's, a double tap chooses the bar, an edge moves at once", () => {
    const touch = () => "touch";
    const once = page({ rule: touch });
    once.gesture([[750, 260]], "touch");
    assert.equal(once.said.some((step) => step.chosen || step.picked || step.cleared), false, "one tap leaves the sound's position to the page");
    assert.equal(once.layer.swallowsClick(), false, "its click reaches the page");
    const twice = page({ rule: touch });
    twice.gesture([[750, 260]], "touch");
    twice.gesture([[752, 262]], "touch");
    assert.deepEqual(twice.said.find((step) => step.chosen), { chosen: { start: 3 * BAR, end: 4 * BAR }, how: "replace" }, "the bar, not the note");
    assert.equal(twice.layer.swallowsClick(), true, "the second click does not move the sound's position again");
    const edge = page({ rule: touch });
    edge.gesture([[505, 290], [700, 290]], "touch");
    assert.deepEqual(edge.said.find((step) => step.chosen), { chosen: { start: BAR, end: 3 * BAR }, how: "edit" });
});

test("the pen's colour bars (finding 31): with no selection and no edges every press is a new passage, as Select's", () => {
    // A drag colours what its rectangle covers, a tap a bar or a note head; the selection's band keeps no edges of its own.
    const drawn = page({ selection: null, edges: false });
    drawn.gesture([[650, 140], [860, 260]]);
    assert.deepEqual(drawn.said.find((step) => step.chosen), { chosen: { start: 2 * BAR, end: 4 * BAR }, how: "create" });
    const bar = page({ selection: null, edges: false });
    bar.gesture([[750, 260]]);
    assert.deepEqual(bar.said.find((step) => step.chosen), { chosen: { start: 3 * BAR, end: 4 * BAR }, how: "create" });
    const note = page({ selection: null, edges: false });
    note.gesture([[152, 143]]);
    assert.deepEqual(note.said.find((step) => step.picked), { picked: "n1", how: "create" });
    const banded = page({ edges: false });
    banded.layer.decorate();
    assert.equal(banded.classes().some((name) => name.startsWith("sel-edge")), false, "no edges over a band it does not own");
});

test("a double tap inside zooms to the selection", () => {
    const { said, gesture } = page();
    gesture([[400, 200]]);
    gesture([[402, 201]]);
    assert.ok(said.some((step) => step.zoom));
});

test("a finger beside the Pencil scrolls: its move takes nothing, and its tap is the page's", () => {
    const { said, gesture, layer } = page();
    gesture([[650, 140], [850, 150]], "touch");
    assert.equal(said.some((step) => step.chosen), false);
    gesture([[750, 260]], "touch");
    assert.equal(said.some((step) => step.chosen), false);
    assert.equal(layer.swallowsClick(), false);
});

test("with the rule off the layer takes no press and draws no edges", () => {
    const { said, gesture, root, layer } = page({ on: false });
    gesture([[650, 140], [850, 150]]);
    layer.decorate();
    assert.equal(said.length, 0);
    assert.equal(root.children.some((child) => child.className.startsWith("sel-edge")), false);
});

test("a new passage is drawn with a dashed rectangle from the press to the stylus, following it, gone when it lifts", () => {
    const { root, said } = page();
    root.listeners.pointerdown({ pointerId: 1, pointerType: "pen", isPrimary: true, button: 0, clientX: 650, clientY: 140, target: null });
    root.listeners.pointermove({ pointerId: 1, pointerType: "pen", clientX: 720, clientY: 160 });
    const trace = () => root.children.filter((child) => child.className === "sel-trace");
    assert.equal(trace().length, 1);
    assert.deepEqual(trace()[0].style, { left: "650px", top: "140px", width: "70px", height: "20px" });
    root.listeners.pointermove({ pointerId: 1, pointerType: "pen", clientX: 600, clientY: 270 });
    assert.equal(trace().length, 1, "one rectangle");
    assert.deepEqual(trace()[0].style, { left: "600px", top: "140px", width: "50px", height: "130px" }, "it follows the stylus, any way");
    assert.deepEqual(said.at(-1), { show: { start: 2 * BAR, end: 3 * BAR } }, "the band grows under it");
    root.listeners.pointerup({ pointerId: 1, pointerType: "pen", clientX: 600, clientY: 270, timeStamp: 1 });
    assert.equal(trace().length, 0);
});

test("a stroke from the margin draws a rectangle and selects what it covers (Andrei: «Да, рисует»); a tap there clears", () => {
    const { said, gesture } = page();
    gesture([[60, 140], [620, 150]]);
    assert.deepEqual(said.find((step) => step.chosen), { chosen: { start: 0, end: 3 * BAR }, how: "replace" });
    const from = page();
    from.gesture([[500, 40], [760, 320]]);
    assert.deepEqual(from.said.find((step) => step.chosen), { chosen: { start: 2 * BAR, end: 4 * BAR }, how: "replace" }, "from above the system");
});

test("a rectangle that reaches no music changes nothing: the selection shows as it is, no ghost", () => {
    const { said, root } = page();
    root.listeners.pointerdown({ pointerId: 1, pointerType: "pen", isPrimary: true, button: 0, clientX: 300, clientY: 600, target: null });
    root.listeners.pointermove({ pointerId: 1, pointerType: "pen", clientX: 500, clientY: 650 });
    assert.ok(root.children.some((child) => child.className === "sel-trace"));
    assert.equal(root.children.some((child) => child.className === "sel-ghost"), false);
    assert.deepEqual(said.at(-1), { show: null });
    root.listeners.pointerup({ pointerId: 1, pointerType: "pen", clientX: 500, clientY: 650, timeStamp: 1 });
    assert.equal(said.some((step) => step.chosen || step.cleared), false);
});

test("the same stroke gives the same passage every time", () => {
    const results = [];
    for (let i = 0; i < 3; i++) {
        const { said, gesture } = page();
        gesture([[640, 150], [700, 155], [770, 165]]);
        results.push(said.find((step) => step.chosen));
    }
    assert.deepEqual(results[1], results[0]);
    assert.deepEqual(results[2], results[0]);
});

function touch(type, target = new FakeElement()) {
    const event = { cancelable: true, target, touches: [{}], changedTouches: [{ touchType: type }], defaultPrevented: false };
    event.preventDefault = () => (event.defaultPrevented = true);
    return event;
}

test("while the rule is on the touches of a stylus that selects at once never move the page; a finger's do", () => {
    const { root } = page();
    const start = touch("stylus");
    root.listeners.touchstart(start);
    assert.equal(start.defaultPrevented, true, "the stylus' touch is kept from WebKit's scrolling and click");
    const move = touch("stylus");
    root.listeners.touchmove(move);
    assert.equal(move.defaultPrevented, true);
    const finger = touch("direct");
    root.listeners.touchstart(finger);
    root.listeners.touchmove(finger);
    assert.equal(finger.defaultPrevented, false, "a finger scrolls");
    assert.match(readFileSync(new URL("../../src/shared/Scripts/score/selection-place-press.ts", import.meta.url), "utf8"), /OWN_TARGETS = "#ahead, /, "the next page's half takes its own tap (E-score-22)");
    const off = page({ on: false });
    const navigate = touch("stylus");
    off.root.listeners.touchstart(navigate);
    off.root.listeners.touchmove(navigate);
    assert.equal(navigate.defaultPrevented, false, "in Navigate the stylus scrolls");
});

// INK-01 (Andrei, 31 December): until the pencil is on the stylus does what a finger does, the page's scrolling and its own click among it.
test("under the kit's touch the stylus' touches are a finger's: kept on an edge alone, and while a gesture moves the selection", async () => {
    for (const type of ["direct", "stylus"]) {
        const { root } = page({ rule: () => "touch" });
        const kept = (name, clientX) => {
            const event = touch(type);
            Object.assign(event.changedTouches[0], { clientX, clientY: 140 });
            root.listeners[name](event);
            return event.defaultPrevented;
        };
        assert.deepEqual([kept("touchstart", 400), kept("touchmove", 400), kept("touchstart", 305)], [false, false, true], type);
        root.listeners.pointerdown({ pointerId: 1, pointerType: type === "stylus" ? "pen" : "touch", isPrimary: true, button: 0, clientX: 750, clientY: 140, target: null, timeStamp: 1 });
        assert.equal(kept("touchmove", 750), false, `${type}: before the hold it scrolls`);
        await new Promise((done) => setTimeout(done, HOLD_MS + 20));
        assert.equal(kept("touchmove", 850), true, `${type}: held, it draws the bars and the page stands`);
        root.listeners.pointerup({ pointerId: 1, pointerType: type === "stylus" ? "pen" : "touch", clientX: 850, clientY: 140, timeStamp: 900 });
    }
});

// #1381: WebKit lets no gesture over the web view take a touch the page kept, so the pen's own never began: on an iPad the
// stylus wrote nothing. The rule for a stylus that writes is Swift's (InputRules.page): it chooses nothing.
test("where the stylus writes the page keeps none of its touches, on the place's edge and on a sign too; a finger's on the edge stays kept", () => {
    const { root, said } = page({ rule: (type) => (type === "pen" ? "none" : "touch") });
    const at = (type, clientX, target) => {
        const event = touch(type, target);
        Object.assign(event.changedTouches[0], { identifier: 1, target: event.target, clientX, clientY: 140 });
        return event;
    };
    for (const [where, x, target] of [["the notes", 750], ["the place's edge", 305], ["a sign", 750, new FakeElement(true)]]) {
        const kept = ["touchstart", "touchmove"].filter((name) => {
            const event = at("stylus", x, target);
            root.listeners[name](event);
            return event.defaultPrevented;
        });
        root.listeners.touchend({ ...at("stylus", x, target), type: "touchend" });
        assert.deepEqual(kept, [], where);
    }
    assert.equal(said.some((step) => step.tapped !== undefined), false, "a sign it presses is the pen's to tell (pressSign)");
    const finger = at("direct", 305);
    root.listeners.touchstart(finger);
    assert.equal(finger.defaultPrevented, true);
});

// #1330: WebKit sends no click once a move of the touch is kept, and the stylus never lifts without a move. The touch alone
// tells the tap: the next page's half (`#ahead`) keeps its pointer's events to itself.
test("a sign pressed by a stylus that selects at once (a label's, a phrase's number, the next page's half) is the page's tap, a trembling hand's too; a finger's click stays the browser's", () => {
    const press = (type, [from, to], { ends = "touchend", palm = false, together = false, ...options } = {}) => {
        const { root, layer, said } = page({ rule: (pointer) => (pointer === "pen" ? "now" : "touch"), ...options });
        const target = new FakeElement(true);
        const send = (name, identifier, touchType, [clientX, clientY], on) => {
            const event = { ...touch(touchType, on), type: name, changedTouches: [{ identifier, touchType, target: on, clientX, clientY }] };
            event.preventDefault = () => (event.defaultPrevented = true);
            root.listeners[name](event);
            return event.defaultPrevented;
        };
        const kept = send("touchstart", 1, type, from, target);
        if (together) {
            root.listeners.touchstart({ ...touch("direct"), changedTouches: [{ identifier: 2, touchType: "direct", target: new FakeElement(), clientX: 600, clientY: 280 }, { identifier: 1, touchType: type, target, clientX: from[0], clientY: from[1] }] });
        }
        if (palm) {
            root.listeners.pointerdown({ pointerId: 2, pointerType: "touch", isPrimary: false, button: 0, clientX: 600, clientY: 280, target: null, timeStamp: 100 });
            send("touchstart", 2, "direct", [600, 280]);
            send("touchend", 2, "direct", [600, 280]);
        }
        send("touchmove", 1, type, to, target);
        send(ends, 1, type, to, target);
        return { kept, tapped: said.filter((step) => step.tapped !== undefined).map((step) => step.tapped), swallows: layer.swallowsClick() };
    };
    const tapped = { kept: true, tapped: [403], swallows: false };
    assert.deepEqual(press("stylus", [[400, 140], [403, 140]]), tapped);
    assert.deepEqual(press("stylus", [[400, 140], [403, 140]], { palm: true }), tapped, "the hand coming down meanwhile takes nothing from it");
    assert.deepEqual(press("stylus", [[400, 140], [403, 140]], { together: true }), tapped, "nor both in one event");
    assert.deepEqual(press("stylus", [[400, 140], [410, 140]]).tapped, [], "moved by drag-start: no tap");
    assert.deepEqual(press("stylus", [[400, 140], [403, 140]], { ends: "touchcancel" }).tapped, [], "taken by the system: no tap");
    assert.deepEqual(press("direct", [[305, 140], [308, 140]]), { kept: false, tapped: [], swallows: false }, "a finger, over the place's edge too");
});

// #1117: a tap on the first note of the place lands in the reach of its edge.
test("under the kit's touch a tap on an edge is the page's tap, and on its ring none; only a move takes the edge", () => {
    const at = (type, x, y) => ({ ...touch(type), changedTouches: [{ touchType: type === "stylus" ? type : undefined, clientX: x, clientY: y }] });
    const press = (points, type = "direct", handles = true) => {
        const { root, layer, said } = page({ rule: () => "touch", handles });
        const event = ([x, y]) => ({ pointerId: 1, pointerType: type === "stylus" ? "pen" : "touch", isPrimary: true, button: 0, clientX: x, clientY: y, target: null, timeStamp: 100 });
        const start = at(type, ...points[0]);
        start.preventDefault = () => (start.defaultPrevented = true);
        root.listeners.pointerdown(event(points[0]));
        root.listeners.touchstart(start);
        points.slice(1).forEach((point) => root.listeners.pointermove(event(point)));
        root.listeners.pointerup(event(points.at(-1)));
        return { kept: start.defaultPrevented, tapped: said.filter((step) => step.tapped !== undefined).length, chosen: said.find((step) => step.chosen)?.chosen, swallows: layer.swallowsClick() };
    };
    const tap = { kept: true, tapped: 1, chosen: undefined, swallows: false };
    assert.deepEqual(press([[305, 140]]), tap, "the start edge, inside the place");
    assert.deepEqual(press([[290, 140]]), tap, "the start edge, from the bar beside it");
    assert.deepEqual(press([[495, 140]]), tap, "the end edge");
    assert.deepEqual(press([[500, 335]]), { ...tap, tapped: 0, swallows: true }, "the end's ring, below the reach of its line: nothing, #1302");
    assert.deepEqual(press([[495, 300]], "direct", false), tap, "the same foot with no ring shown");
    assert.deepEqual(press([[305, 140], [309, 142]]), tap, "a finger that trembles still taps");
    assert.deepEqual(press([[305, 140]], "stylus"), tap, "the stylus as a finger");
    for (const type of ["direct", "stylus"]) {
        assert.deepEqual(press([[400, 140]], type), { kept: false, tapped: 0, chosen: undefined, swallows: false }, "inside, the browser's own click brings the tap");
    }
    const moved = press([[495, 140], [700, 140]]);
    assert.deepEqual([moved.tapped, moved.chosen], [0, { start: BAR, end: 3 * BAR }], "led on, the edge moves");
});

/** Fingers and the stylus on one page, each a pointer of its own; `down` takes the points of the pointers that land at once. */
function hands() {
    const { root, said } = page({ rule: () => "touch" });
    const held = new Map();
    const send = (name, id) => root.listeners[name](held.get(id));
    const down = (...landed) => {
        for (const [pointerId, clientX, clientY, pointerType = "touch"] of landed) {
            held.set(pointerId, { pointerId, pointerType, isPrimary: held.size === 0 || pointerType === "pen", button: 0, clientX, clientY, target: null, timeStamp: pointerId * 1000 });
            send("pointerdown", pointerId);
        }
        const changedTouches = landed.map(([, clientX, clientY, type]) => ({ touchType: type === "pen" ? "stylus" : "direct", clientX, clientY }));
        root.listeners.touchstart({ ...touch("direct"), touches: [...held.keys()], changedTouches });
    };
    const lift = (id) => {
        send("pointerup", id);
        held.delete(id);
    };
    const slide = (id, clientX, clientY) => {
        Object.assign(held.get(id), { clientX, clientY });
        send("pointermove", id);
    };
    return { down, lift, slide, taps: () => said.filter((step) => step.tapped !== undefined).map((step) => step.tapped) };
}

test("two fingers are no tap, wherever each lands", () => {
    for (const [first, second] of [[[400, 140], [495, 140]], [[305, 140], [495, 140]], [[305, 140], [400, 140]]]) {
        const { down, lift, taps } = hands();
        down([1, ...first]);
        down([2, ...second]);
        lift(1);
        lift(2);
        assert.deepEqual(taps(), [], `${first} and ${second}`);
    }
});

test("a hand beside the stylus takes nothing from its tap on an edge, and the stylus leaves nothing to two fingers", () => {
    const resting = hands();
    resting.down([1, 400, 140]);
    resting.slide(1, 420, 150);
    resting.down([2, 305, 140, "pen"]);
    resting.lift(2);
    assert.deepEqual(resting.taps(), [305], "the hand first, slid a little");
    const during = hands();
    during.down([1, 305, 140, "pen"]);
    during.down([2, 600, 280]);
    during.lift(1);
    during.down([3, 307, 140, "pen"]);
    during.lift(3);
    assert.deepEqual(during.taps(), [305, 307], "the hand comes down during the first tap and stays for the second");
    const after = hands();
    after.down([1, 305, 140, "pen"]);
    after.slide(1, 440, 140);
    after.lift(1);
    after.down([2, 350, 140], [3, 450, 140]);
    after.lift(2);
    after.lift(3);
    assert.deepEqual(after.taps(), []);
});

test("a double tap on an edge chooses the bar, and its second tap is not the page's", () => {
    const { root, said } = page({ rule: () => "touch" });
    for (const timeStamp of [100, 300]) {
        const event = { pointerId: 1, pointerType: "touch", isPrimary: true, button: 0, clientX: 305, clientY: 140, target: null, timeStamp };
        root.listeners.pointerdown(event);
        root.listeners.touchstart({ ...touch("direct"), changedTouches: [{ clientX: 305, clientY: 140 }] });
        root.listeners.pointerup(event);
    }
    assert.equal(said.filter((step) => step.tapped !== undefined).length, 1);
    assert.deepEqual(said.find((step) => step.chosen)?.chosen, { start: BAR, end: 2 * BAR });
});

// «Двойное касание ждут только ноты, поэтому бумага отвечает сразу» (kit rules of 23.12, sheet-taps.ts).
test("off the notes a double tap is two taps of the page and a hold chooses nothing, as the host says whose the point is", async () => {
    const paper = { rule: () => "touch", onNotes: ({ y }) => y < 305 };
    const twice = page(paper);
    for (let tap = 0; tap < 2; tap++) {
        twice.gesture([[750, 310]], "touch");
        assert.equal(twice.layer.swallowsClick(), false, `the click of tap ${tap + 1} reaches the page`);
    }
    assert.equal(twice.said.some((step) => step.chosen), false);
    const notes = page(paper);
    notes.gesture([[750, 304]], "touch");
    notes.gesture([[750, 304]], "touch");
    assert.deepEqual(notes.said.find((step) => step.chosen)?.chosen, { start: 3 * BAR, end: 4 * BAR }, "on them it chooses the bar as ever");
    const held = async (y) => {
        const { root, said } = page(paper);
        const event = { pointerId: 1, pointerType: "touch", isPrimary: true, button: 0, clientX: 750, clientY: y, target: null, timeStamp: 100 };
        root.listeners.pointerdown(event);
        await new Promise((resolve) => setTimeout(resolve, 500));
        root.listeners.pointerup(event);
        return said.some((step) => step.chosen);
    };
    assert.deepEqual(await Promise.all([held(310), held(304)]), [false, true], "a hold on the paper, on the notes");
});

test("the click after a stylus' tap is swallowed whenever it comes, until the next press", async () => {
    const { layer, gesture, root } = page();
    gesture([[750, 260]]);
    await new Promise((resolve) => setTimeout(resolve, 5));
    assert.equal(layer.swallowsClick(), true, "WebKit's late click is no tap on a beat");
    gesture([[750, 260]]);
    root.listeners.pointerdown({ pointerId: 2, pointerType: "touch", isPrimary: true, button: 0, clientX: 300, clientY: 600, target: null });
    assert.equal(layer.swallowsClick(), false, "a new press's click is its own");
});

test("a playhead's handle at the selection's edge takes the press; only on the edge's own handle the edge wins (0.8 finding 1)", () => {
    const { layer } = page();
    const at = (x, y, pointerType = "pen") => ({ pointerType, clientX: x, clientY: y });
    assert.equal(layer.handleAt(at(300, 308)), true, "the start edge's ring, under the foot of the band");
    // The ring's centre hangs 10.5 under the foot (308): half the brackets' 3 and half the ring's 18 (score.css .sel-edge::after).
    assert.equal(layer.handleAt(at(300, 318.5 + 18)), true, "18 under the ring's centre, in the edge's zone of 48 (kit rules of 23.12, PS-15)");
    assert.equal(layer.handleAt(at(300 - 15, 318.5 + 15)), true, "beside and under the ring, within 24 of its centre");
    assert.equal(layer.handleAt(at(300, 318.5 + 25)), false, "past the zone: the notes, as before");
    assert.equal(layer.handleAt(at(500, 308)), true, "the end edge's knob");
    assert.equal(layer.handleAt(at(300, 90)), false, "at the edge's top, where the blue playhead's knob stands: the playhead");
    assert.equal(layer.handleAt(at(300, 200)), false, "up the edge, away from its knob: the playhead");
    assert.equal(layer.handleAt(at(400, 308)), false, "inside");
    assert.equal(layer.handleAt(at(300, 308, "touch")), false, "a finger that scrolls and holds takes the playhead");
    assert.equal(page({ rule: () => "touch" }).layer.handleAt(at(300, 308, "touch")), true, "the kit's finger takes the edge by its knob");
    assert.equal(page({ on: false }).layer.handleAt(at(300, 308)), false);
});

test("the page scrolls by itself only at the edges of the part of the window the score shows, toward where the stylus went", () => {
    const scrolled = [];
    const frames = [];
    Object.assign(window, { requestAnimationFrame: (callback) => frames.push(callback), scrollBy: (_x, y) => scrolled.push(y) });
    try {
        const { root } = page({ view: { top: 80, bottom: 700 } });
        root.listeners.pointerdown({ pointerId: 1, pointerType: "pen", isPrimary: true, button: 0, clientX: 650, clientY: 140, target: null });
        root.listeners.pointermove({ pointerId: 1, pointerType: "pen", clientX: 700, clientY: 150 });
        frames.shift()?.();
        assert.deepEqual(scrolled, [], "away from the view's edges");
        root.listeners.pointerup({ pointerId: 1, pointerType: "pen", clientX: 700, clientY: 150, timeStamp: 1 });
        root.listeners.pointerdown({ pointerId: 1, pointerType: "pen", isPrimary: true, button: 0, clientX: 650, clientY: 140, target: null });
        root.listeners.pointermove({ pointerId: 1, pointerType: "pen", clientX: 700, clientY: 690 });
        frames.shift()?.();
        assert.ok(scrolled.length === 1 && scrolled[0] > 0, "at the bottom of the view, above the pill");
    } finally {
        Object.assign(window, { requestAnimationFrame: () => 0, scrollBy() {} });
    }
});

// The sixteenth grid of v0.6.4 (selection-grid.ts) as the iPad's page passes it.
const SIXTEENTHS = Array.from({ length: (4 * BAR) / 120 + 1 }, (_, i) => i * 120);

test("with the host's grid an edge stops on any sixteenth, and a rectangle covers part of a bar", () => {
    const { said, gesture } = page({ grid: SIXTEENTHS });
    // The end edge at x 500 moved 30 px right: 30 / 200 of a bar is 288 ticks, the nearest sixteenth 240.
    gesture([[500, 290], [530, 290]]);
    assert.deepEqual(said.find((step) => step.chosen), { chosen: { start: BAR, end: 2 * BAR + 240 }, how: "edit" });
    const drawn = page({ grid: SIXTEENTHS, selection: null });
    drawn.gesture([[612, 140], [640, 150]]);
    const chosen = drawn.said.find((step) => step.chosen).chosen;
    assert.ok(chosen.start > 2 * BAR && chosen.end < 3 * BAR, "inside one bar");
    assert.equal(chosen.start % 120, 0);
    assert.equal(chosen.end % 120, 0);
});

test("an edge let go is where a press takes it again before the owner answers, never back where it was", () => {
    const { said, gesture, layer } = page({ grid: SIXTEENTHS });
    gesture([[500, 290], [600, 290]]);
    assert.deepEqual(said.filter((step) => step.chosen).at(-1).chosen, { start: BAR, end: 2 * BAR + 960 });
    // The owner has not answered: the band shows the new end at x 600, and the end is taken there and moved on.
    gesture([[600, 290], [650, 290]]);
    assert.deepEqual(said.filter((step) => step.chosen).at(-1).chosen, { start: BAR, end: 2 * BAR + 1440 });
    layer.settle();
});

test("in Select the stylus on the black playhead's line selects, a finger takes the line; in Navigate the stylus takes it (v1.11, E-shelf-5)", async () => {
    const { ScoreGrab } = await import("../../src/shared/wwwroot/js/score/playhead-grab.js");
    const { PlayheadDrag, lineTakesHead } = await import("../../src/shared/wwwroot/js/playback/playhead-drag.js");
    /** The black line, itself its handle: its listeners and the pointer's capture. */
    class Line {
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
    globalThis.HTMLElement = Line;
    const { root, said, layer } = page({ selection: null });
    let selects = true;
    // The score's grab as page-playheads.ts makes it, the iPad used with a stylus: the black line by lineTakesHead.
    const grab = new ScoreGrab({
        geometry: () => geometry,
        onsetOf: () => undefined,
        selection: () => null,
        takes: (type, handle) => handle !== "black" || lineTakesHead(type, true, selects),
        point: (event) => ({ x: event.clientX, y: event.clientY }),
        moved: () => {},
    }, new PlayheadDrag(() => {}, (run) => run()));
    const line = new Line();
    let time = 0;
    const event = (type, x, pointerType) => {
        const made = { type, pointerId: 1, pointerType, isPrimary: true, button: 0, clientX: x, clientY: 140, target: null, currentTarget: line, timeStamp: (time += 100), stopped: false };
        made.stopPropagation = () => { made.stopped = true; };
        made.preventDefault = () => {};
        return made;
    };
    // A press 15 px beside the line at 645, on its strip: the line's grab first, then the page's root unless it was stopped.
    const press = (pointerType) => {
        const down = event("pointerdown", 660, pointerType);
        grab.begin("black", down);
        if (!down.stopped) {
            root.listeners.pointerdown(down);
        }
        return down;
    };

    const stylus = press("pen");
    assert.equal(stylus.stopped, false, "the stylus' press goes on to the place layer beneath the line");
    assert.equal(grab.held, null, "the playhead is not taken");
    root.listeners.pointermove(event("pointermove", 860, "pen"));
    assert.equal(layer.active(), true, "the stroke draws a selection");
    root.listeners.pointerup(event("pointerup", 860, "pen"));
    assert.deepEqual(said.find((step) => step.chosen)?.chosen, { start: 2 * BAR, end: 4 * BAR }, "from the line's strip as from anywhere");

    said.length = 0;
    const finger = press("touch");
    assert.equal(finger.stopped, true, "a finger takes the line, so the page's stroke never starts");
    assert.equal(grab.held, "black");
    line.fire("pointerup", event("pointerup", 660, "touch"));
    assert.equal(grab.held, null);
    assert.deepEqual(said, [], "nothing selected");

    selects = false;
    const navigate = press("pen");
    assert.equal(navigate.stopped, true, "in Navigate the stylus takes the line as before");
    assert.equal(grab.held, "black");
    line.fire("pointerup", event("pointerup", 660, "pen"));
    delete globalThis.HTMLElement;
});

// #1302: the stylus on a ring where it writes: the app hears it and leads the edge through the layer.
test("the app's pointer takes an edge by its ring only while the ring shows, and what it chose is told as led", () => {
    const at = (x, y) => ({ clientX: x, clientY: y });
    const shown = page({ rule: () => "touch" });
    assert.equal(shown.layer.lead("down", at(400, 200)), false, "inside the place there is no ring");
    assert.equal(shown.layer.lead("move", at(700, 200)), false, "so nothing is led");
    assert.equal(shown.layer.lead("down", at(502, 318)), true);
    shown.layer.lead("move", at(700, 318));
    shown.layer.lead("up", at(700, 318));
    assert.deepEqual(shown.said.filter((step) => step.chosen !== undefined).map((step) => [step.chosen, step.led]), [[{ start: BAR, end: 3 * BAR }, true]]);
    shown.layer.settle();
    shown.layer.lead("down", at(300, 318));
    shown.layer.lead("move", at(120, 318));
    shown.layer.lead("cancel", at(120, 318));
    assert.equal(shown.said.filter((step) => step.chosen !== undefined).length, 1, "taken back, the edge stays");
    assert.equal(page({ rule: () => "touch", handles: false }).layer.lead("down", at(502, 318)), false, "no ring shows");
});

test("«Место» of the stylus' palette: a new place from anywhere, the old one's inside, edge and head too; a tap is the one bar", () => {
    const place = page({ selection: { start: BAR, end: 2 * BAR }, handles: true });
    const led = (...steps) => {
        place.said.length = 0;
        steps.forEach(([step, x, y = 150]) => place.layer.lead(step, { clientX: x, clientY: y }, true));
        return place.said.filter((said) => !("show" in said));
    };
    assert.deepEqual(led(["down", 400], ["move", 600], ["move", 890], ["up", 890]), [{ chosen: { start: BAR, end: 4 * BAR }, how: "replace", led: true }], "from inside the place, not its edge moved");
    assert.deepEqual(led(["down", 300], ["move", 500], ["move", 690], ["up", 690]), [{ chosen: { start: BAR, end: 3 * BAR }, how: "replace", led: true }], "from an edge");
    assert.deepEqual(led(["down", 150, 140], ["up", 150, 140]), [{ chosen: { start: 0, end: BAR }, how: "replace", led: true }], "a tap on a head is the bar");
    assert.deepEqual(led(["down", 400], ["up", 400]), [{ chosen: { start: BAR, end: 2 * BAR }, how: "replace", led: true }], "the bar chosen already, so that the app hears of it");
    assert.deepEqual(led(["down", 400], ["move", 600], ["cancel", 600]), []);
    assert.deepEqual(led(["down", 20], ["up", 20]).some((said) => said.cleared), false, "the margin takes no place away");
});
