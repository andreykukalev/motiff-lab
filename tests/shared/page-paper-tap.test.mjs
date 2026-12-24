// A tap on the iPad's score page by the kit «Полка»'s gestures (Scripts/score/ipad-page/page-taps.ts tapOnSheet, page-ahead.ts;
// kit rules, «Скрыть панели»; E-paper-1): what the page tells the app of a finger's tap on the notes, on the empty paper and
// at the screen's very edge, which no longer turns the page. Whose each point is: sheet-taps.test.mjs. Run in Node on the
// compiled modules, over a stand-in for the page with one system in the middle of a view 400 wide:
//   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

const TOKENS = {
    "--h-touch": "44px", "--polka-behavior-tap-slop": "10px", "--polka-size-paper-margin": "44px", "--polka-size-hit-place-edge": "48px",
    "--polka-size-hit-cursor": "48px", "--polka-size-hit-staff": "14px", "--polka-size-hit-notehead": "14px",
};

/** An element just big enough for the page's modules: its listeners, looks and children; it is under no mark of the page's. */
class Element {
    constructor() {
        Object.assign(this, { listeners: {}, children: [], dataset: {}, style: { setProperty() {} }, classList: { add() {}, remove() {}, toggle() {} }, scrollLeft: 0, scrollTop: 0 });
    }
    addEventListener(name, listener) {
        (this.listeners[name] ??= []).push(listener);
    }
    append(...children) {
        this.children.push(...children);
    }
    getBoundingClientRect() {
        return { left: 0, top: 0, right: 400, bottom: 800, width: 400, height: 800 };
    }
    closest() {
        return null;
    }
    cloneNode() {
        return new Element();
    }
    querySelectorAll() {
        return [];
    }
    querySelector() {
        return null;
    }
    replaceChildren() {}
    setAttribute() {}
    toggleAttribute() {}
    hasAttribute() {
        return false;
    }
    remove() {}
    removeAttribute() {}
}

const body = new Element();
const root = Object.assign(new Element(), { clientWidth: 400, scrollWidth: 400, scrollHeight: 800 });
const posted = [];
const page = Object.assign(new Element(), { body, documentElement: root, fonts: { status: "loaded" }, createElement: () => new Element(), createElementNS: () => new Element(), getElementById: () => new Element() });
Object.assign(globalThis, {
    Element, HTMLElement: Element, SVGElement: Element, document: page, getComputedStyle: () => ({ getPropertyValue: (name) => TOKENS[name] ?? "" }),
    MutationObserver: class { observe() {} disconnect() {} }, ResizeObserver: class { observe() {} }, requestAnimationFrame: () => 0, cancelAnimationFrame() {},
});
globalThis.window = Object.assign(new Element(), {
    innerWidth: 400, innerHeight: 800, scrollX: 0, scrollY: 0, setTimeout, clearTimeout, scrollTo() {}, cancelAnimationFrame() {}, requestAnimationFrame: () => 0,
    webkit: { messageHandlers: { score: { postMessage: (message) => posted.push(message) } } },
});

const module = (name) => import(`../../src/shared/wwwroot/js/score/ipad-page/${name}.js`);
const { state } = await module("page-state");
const { installSelection } = await module("page-selection");
const { installColouring } = await module("page-colouring");
const { installPlayheads } = await module("page-playheads");
const { input, listenPointerKind, listenTaps } = await module("page-taps");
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
    onsets: (bar) => [bar.tick], barNear: (_x, y) => (y < 325 ? bars[0] : bars[1]), playhead: (tick) => ({ x: 60 + ((tick % 1920) / 1920) * 280 }),
};
state.beats = [0, 480, 960, 1440, 1920, 2400, 2880, 3360, 3840];
state.mode = "select";

/** The rules Swift sends for a finger: the kit's gestures, or the modes of before (sight-reading's page). */
const rules = (select) => ({ touch: { select, tap: true, handles: false }, pen: { select, tap: true, handles: false }, places: true });

const send = (element, name, event) => (element.listeners[name] ?? []).forEach((listener) => listener(event));

/** One finger down at `x`, `y`, lifted `held` ms later, and the browser's click; what the page told the app. */
function tap(x, y, held = 50, target = body) {
    posted.length = 0;
    const event = { pointerType: "touch", pointerId: 1, isPrimary: true, button: 0, clientX: x, clientY: y, target, timeStamp: 1000, preventDefault() {}, stopPropagation() {} };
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

test("two quick taps on the paper right under the staves are two taps of the paper, and choose no bar", () => {
    input(rules("touch"));
    assert.deepEqual([tap(200, 468), tap(200, 468)], [[{ blank: true }], [{ blank: true }]]);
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
