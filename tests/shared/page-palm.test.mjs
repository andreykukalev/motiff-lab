// The palm beside the stylus on the iPad's score page (canvas ST-01; behavior.md, 4.11.9; Scripts/score/ipad-page/page-palm.ts):
// nothing the hand does while the stylus writes reaches the page. In Node on the compiled module, over the stand-in for the page:
//   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { beforeEach, test } from "node:test";

import { module, send } from "./page-stand-in.mjs";

const { listenPalm, quietHand } = await module("page-palm");
listenPalm();

let now = 0;
globalThis.PointerEvent = class { constructor(type, init) { Object.assign(this, { type, stopImmediatePropagation() {} }, init); } };

/** What the page's sheet heard, in order: each event the palm's listener let through. */
const heard = [];
const sheet = { dispatchEvent: (event) => tell(event.type, event) };

function tell(type, { pointerId = 1, pointerType = "touch" } = {}) {
    let stopped = false;
    send(window, type, { type, pointerId, pointerType, target: sheet, stopImmediatePropagation: () => { stopped = true; } });
    if (!stopped) {
        heard.push(type);
    }
}

function tap(pointer) {
    for (const type of ["pointerdown", "pointermove", "pointerup", "click"]) {
        tell(type, pointer);
    }
}

beforeEach((context) => {
    context.mock.method(performance, "now", () => now);
    now += 60_000;
    heard.length = 0;
});

test("while the stylus writes and half a second after, the palm's touch is not heard, nor its click", () => {
    quietHand(true);
    tap();
    tell("touchmove");
    quietHand(false);
    now += 490;
    tap({ pointerId: 2 });
    assert.deepEqual(heard, []);
    now += 520;
    tap({ pointerId: 3 });
    tell("touchmove");
    assert.deepEqual(heard, ["pointerdown", "pointermove", "pointerup", "click", "touchmove"], "then the finger is heard as before");
});

test("a touch the hand began before the stylus came is let go, and the rest of it is not heard", () => {
    tell("pointerdown");
    tell("pointermove");
    quietHand(true);
    tell("pointermove");
    quietHand(false);
    now += 5_000;
    tell("pointerup");
    tell("click");
    assert.deepEqual(heard, ["pointerdown", "pointermove", "pointercancel"], "though it lifts long after the stylus");
    now += 600;
    tell("click");
    assert.equal(heard.at(-1), "click", "VoiceOver's press, which no touch is behind");
});

test("a mouse and a trackpad are heard beside the stylus", () => {
    quietHand(true);
    tell("pointerdown", { pointerType: "mouse" });
    assert.deepEqual(heard, ["pointerdown"]);
});
