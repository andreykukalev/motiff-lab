// Closed notes on the iPad's score page (v1.18 «Сначала сам»; ipad-page/page-closed.ts): the page keeps what Swift closed
// (a tied note's later piece and a tablature's copy with their note), and while the piece plays the closed notes are not
// lit as they sound, the others are. Run in Node on the compiled modules, after `dotnet build src/shared`:
//   node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

/** The page's modules build their layers as they load: a document that takes anything and gives nothing back. */
const anything = new Proxy(function () {}, {
    get: (_, key) => (key === Symbol.iterator ? function* () {} : key === Symbol.toPrimitive ? () => 0 : anything),
    apply: () => anything,
    set: () => true,
});
globalThis.document ??= anything;
globalThis.window ??= anything;
globalThis.CSS ??= { escape: (id) => id };
globalThis.performance ??= { now: () => 0 };

const page = (name) => import(`../../src/shared/wwwroot/js/score/ipad-page/${name}.js`);

test("the notes Swift closed are closed, with a tied note's later piece and its tablature copy, until nothing is", async () => {
    const { closed, isClosed } = await page("page-closed");
    closed({ notes: ["n_0003"], start: 0, end: 960, label: "Ноты закрыты" });
    assert.ok(isClosed("n_0003") && isClosed("n_0003-2") && isClosed("tab-n_0003"));
    assert.ok(!isClosed("n_0004"));
    closed({});
    assert.ok(!isClosed("n_0003"));
});

test("while the piece plays the closed notes are not lit as they sound; the open ones are (plan item 2)", async () => {
    const { closed } = await page("page-closed");
    const { playing } = await page("page-sounding");
    const { state } = await page("page-state");
    const { ScoreTimeline } = await import("../../src/shared/wwwroot/js/score/score-timeline.js");
    const lit = new Set();
    const element = (id) => ({ classList: { add: (name) => name === "playing" && lit.add(id), remove: () => lit.delete(id) } });
    const before = globalThis.document;
    globalThis.document = new Proxy(anything, { get: (_, key) => (key === "querySelector" ? (selector) => (selector.startsWith("#pages [id=") ? element(/"(.*)"/.exec(selector)[1]) : null) : anything) });
    state.timeline = ScoreTimeline.fromTimemap([{ qstamp: 0, on: ["n_0001", "n_0002"] }, { qstamp: 1, off: ["n_0001", "n_0002"] }]);
    closed({ notes: ["n_0001"], start: 0, end: 480 });
    playing({ tick: 100, playing: true, auto: false });
    assert.deepEqual([...lit], ["n_0002"]);
    closed({});
    state.timeline = null;
    globalThis.document = before;
});
