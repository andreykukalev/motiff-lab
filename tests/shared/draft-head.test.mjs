// The round button of a row of the draft's sheet (kit «Полка», «Дорожки»; E-draft-compare-4): Scripts/score/draft-head.ts.
import assert from "node:assert/strict";
import { test } from "node:test";

import { onPlay } from "../../src/shared/wwwroot/js/score/draft-head.js";

/** A button that shows a pause while `sounds`, and what was pressed on it. */
function button() {
    const play = new EventTarget();
    play.sounds = false;
    play.classList = { contains: () => play.sounds };
    const pressed = [];
    onPlay(play, "v", (press) => pressed.push(press));
    return { play, pressed, send: (type) => play.dispatchEvent(new Event(type)) };
}

test("a pause stays a pause though the turn goes to the other row before the finger lifts, and play stays play", () => {
    const { play, pressed, send } = button();
    play.sounds = true;
    send("pointerdown");
    play.sounds = false;
    send("click");
    send("pointerdown");
    play.sounds = true;
    send("click");
    assert.deepEqual(pressed, [{ pause: true }, { play: "v" }]);
});

test("with no finger, or after one that slid away, the button does what it shows", () => {
    const { play, pressed, send } = button();
    send("pointerdown");
    send("pointercancel");
    play.sounds = true;
    send("click");
    assert.deepEqual(pressed, [{ pause: true }]);
});
