// A tap on the iPad's score page by the kit «Полка»'s gestures (Scripts/score/ipad-page/page-taps.ts tapOnSheet, page-ahead.ts;
// kit rules, «Скрыть панели»; E-paper-1): what the page tells the app of a finger's tap on the notes, on the empty paper and
// at the screen's very edge, which no longer turns the page. Whose each point is: sheet-taps.test.mjs. Run in Node on the
// compiled modules, over a stand-in for the page with one system in the middle of a view 400 wide:
//   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

import { Element, body, module, page, posted, send } from "./page-stand-in.mjs";

const { state } = await module("page-state");
const { installSelection, select } = await module("page-selection");
const { installColouring } = await module("page-colouring");
const { grabs, installPlayheads } = await module("page-playheads");
const { input, listenPointerKind, listenTaps, pen } = await module("page-taps");
const { pageView } = await module("page-turning");
const { showAhead } = await module("page-ahead");
const { shown } = await module("page-phrase-state");

listenPointerKind();
installSelection();
installColouring();
installPlayheads();
listenTaps();
pageView({ turning: "pages", size: "page", ahead: true });

// Laid out by hand, once `pageView` has laid out its empty page.
const system = (top) => ({ left: 60, right: 340, top, bottom: top + 100 });
const bars = [system(200), system(350)].map((at, index) => ({ ...at, tick: index * 1920, end: (index + 1) * 1920, system: index, ink: at }));
state.geometry = {
    bars, systems: bars, notes: [], band: () => [], barAt: (tick) => bars.find((bar) => tick < bar.end),
    onsets: (bar) => [bar.tick], tickAt: (bar, x) => bar.tick + ((x - 60) / 280) * 1920, barNear: (_x, y) => (y < 325 ? bars[0] : bars[1]), playhead: (tick) => ({ x: 60 + ((tick % 1920) / 1920) * 280 }),
};
state.beats = [0, 480, 960, 1440, 1920, 2400, 2880, 3360, 3840];
state.mode = "select";

/** The rules Swift sends for a finger: the kit's gestures, or the modes of before (sight-reading's page). */
const rules = (select) => ({ touch: { select, tap: true, handles: false }, pen: { select, tap: true, handles: false }, places: true });

/** One finger, or a `pointer`, down at `x`, `y`, lifted `held` ms later, and the browser's click; what the page told the app. */
function tap(x, y, held = 50, target = body, pointer = "touch") {
    posted.length = 0;
    const event = { pointerType: pointer, pointerId: 1, isPrimary: true, button: 0, clientX: x, clientY: y, target, timeStamp: 1000, preventDefault() {}, stopPropagation() {} };
    for (const [name, timeStamp] of [["pointerdown", 1000], ["pointerup", 1000 + held], ["click", 1000 + held]]) {
        for (const element of target === body ? [page, body] : [page, target]) {
            send(element, name, { ...event, timeStamp });
        }
    }
    return [...posted];
}

test("by the kit's gestures the very edge of the screen is paper like the rest of the margin: a tap there turns no page", () => {
    input(rules("touch"));
    assert.deepEqual(tap(2, 250), [{ blank: true }], "the left edge");
    assert.deepEqual(tap(398, 250), [{ blank: true }], "the right edge");
    assert.deepEqual(tap(200, 600), [{ blank: true }], "under the last system");
});

test("a tap on the notes puts the cursor; a narrow gap between two systems and a hold on the paper tell the app nothing", () => {
    input(rules("touch"));
    assert.deepEqual(tap(200, 250), [{ place: { start: 960, end: 1440 } }]);
    assert.deepEqual(tap(200, 325), []);
    assert.deepEqual(tap(200, 600, 600), []);
});

test("the click WebKit sends after a short drag of the red line, where the finger came down, moves the line nowhere; the next tap does (E-pagecursor-9)", () => {
    input(rules("touch"));
    state.heads = {};
    const line = Object.assign(new Element(), { removeEventListener() {}, setPointerCapture() {}, hasPointerCapture: () => false });
    const finger = { pointerType: "touch", pointerId: 1, isPrimary: true, button: 0, clientY: 250, target: line, currentTarget: line, timeStamp: 1000, preventDefault() {}, stopPropagation() {} };
    const lead = () => {
        send(page, "pointerdown", { ...finger, clientX: 200 });
        grabs.begin("black", { ...finger, clientX: 200 });
        send(line, "pointermove", { ...finger, clientX: 237 });
        send(line, "pointerup", { ...finger, type: "pointerup", clientX: 237 });
        posted.length = 0;
    };
    lead();
    send(body, "click", { ...finger, clientX: 200, target: body });
    assert.deepEqual(posted, [], "the notes under the place where the finger came down are not tapped");
    lead();
    assert.deepEqual(tap(280, 250), [{ place: { start: 1440, end: 1920 } }], "a drag that brought no click takes none of the next tap's");
    state.heads = null;
});

test("two quick taps on the paper right under the staves are two taps of the paper, and choose no bar", () => {
    input(rules("touch"));
    assert.deepEqual([tap(200, 468), tap(200, 468)], [[{ blank: true }], [{ blank: true }]]);
});

test("a mouse's click on the paper is a finger's tap there: the place stays, chosen or not, and the panels are told", () => {
    const click = (x, y, held) => tap(x, y, held, body, "mouse");
    input(rules("touch"));
    assert.deepEqual([click(2, 250), click(200, 600)], [[{ blank: true }], [{ blank: true }]]);
    select({ start: 0, end: 1920 });
    assert.deepEqual([click(2, 250), click(200, 600)], [[{ blank: true }], [{ blank: true }]], "beside a chosen place, which stays");
    assert.deepEqual([click(200, 325), click(200, 600, 600)], [[], []], "a narrow gap, a button held down");
    assert.equal(click(200, 400)[0].chosen?.start, 1920, "on the notes it chooses at once, as before");
    pen(true);
    state.mode = "pen";
    assert.deepEqual(click(200, 600), [{ blank: true }], "with the pencil on, where a finger does not write");
    input({ ...rules("touch"), touch: { select: "none", tap: false, handles: false } });
    assert.deepEqual(click(200, 600), [], "where a finger writes");
    pen(false);
    state.mode = "select";
    input(rules("now"));
    assert.deepEqual(click(200, 600).map((message) => Object.keys(message)[0]), ["cleared"], "by the modes of before the margin takes the place away");
    select(null);
});

test("the stylus on the paper tells the app nothing, with the boundary tool or without; on the notes it puts the cursor", () => {
    const stylus = (x, y) => tap(x, y, 50, body, "pen");
    input(rules("touch"));
    assert.deepEqual([stylus(2, 250), stylus(200, 600)], [[], []]);
    assert.deepEqual(stylus(200, 250), [{ place: { start: 960, end: 1440 } }]);
    shown.tool = true;
    assert.deepEqual(stylus(2, 250), []);
    shown.tool = false;
});

test("with the pencil's boundary tool on the bars are the tool's, and the paper beside them still tells the app", () => {
    input(rules("touch"));
    shown.tool = true;
    assert.deepEqual(tap(2, 250), [{ blank: true }]);
    assert.deepEqual(tap(2, 250, 600), [], "a hold");
    assert.equal(tap(130, 250).some((message) => message.blank || message.place), false, "on a bar the tap is the tool's");
    shown.tool = false;
});

test("by the modes of before a tap at the edge is the turn's, and tells the app nothing", () => {
    input(rules("now"));
    assert.equal(tap(2, 250).some((message) => message.blank), false);
});

test("a tap at the screen's edge on the next page's picture is a tap on the picture, by the kit's gestures alone", () => {
    const turned = (select) => {
        input(rules(select));
        let taps = 0;
        showAhead(new Element(), 1, new Element(), { line: 400, cut: 380, shift: 0 }, () => taps++);
        tap(398, 100, 50, body.children.at(-1));
        return taps;
    };
    assert.equal(turned("touch"), 1);
    assert.equal(turned("now"), 0, "else it turns there as anywhere at the edge");
});
