// Closed notes on the iPad's score page (v1.18 «Сначала сам»; ipad-page/page-closed.ts): the page keeps what Swift closed
// (a tied note's later piece and a tablature's copy with their note) and closes it again on pages engraved again and on
// every new card in focus; while the piece plays the closed notes are not lit as they sound, the others are, and the page
// still follows them; a fact's notes closed are neither coloured nor ringed until they open. Run in Node on the compiled
// modules, after `dotnet build src/shared`:
//   node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { CLOSED } from "../../src/shared/wwwroot/js/score/closed-notes.js";
import { parse, svg, timemap } from "./closed-page.mjs";

/** The page's modules build their layers as they load: a document that takes anything and gives nothing back. */
const anything = new Proxy(function () {}, {
    get: (_, key) => (key === Symbol.iterator ? function* () {} : key === Symbol.toPrimitive ? () => 0 : anything),
    apply: () => anything,
    set: () => true,
});

/** Something that answers `overrides` as given and anything else as `anything`. */
const fake = (overrides) => new Proxy(anything, { get: (_, key) => (key in overrides ? overrides[key] : anything) });

/** The engraved pages and the card's pages the document holds now, as parsed SVG. */
const shownNow = { pages: [], card: [] };
/** The card's score (page-card.ts `cardScore`, made as the modules load): its pages are the card's. */
const cardScore = fake({ querySelectorAll: (selector) => (selector === ":scope > .card-page > svg" ? shownNow.card : []), querySelector: () => null });
/** The page's document: its pages are the engraved ones; it finds nothing else. */
const pageDocument = fake({
    createElement: () => fake({ querySelector: (selector) => (selector === ".card-score" ? cardScore : anything) }),
    querySelectorAll: (selector) => (selector === "#pages > .page > svg" ? shownNow.pages : []),
    querySelector: () => null,
});
globalThis.document = pageDocument;
globalThis.window ??= fake({ innerHeight: 800 });
globalThis.CSS ??= { escape: (id) => id };
globalThis.getComputedStyle ??= () => ({ getPropertyValue: () => "" });
globalThis.ResizeObserver ??= class { observe() {} };

const page = (name) => import(`../../src/shared/wwwroot/js/score/ipad-page/${name}.js`);

/** Whether the note `id`'s head is hidden on the parsed page `shown`. */
const headHidden = (shown, id) => shown.byId(id).children.find((child) => child.classList.contains("notehead")).classList.contains(CLOSED);

test("the notes Swift closed are closed, with a tied note's later piece and its tablature copy, until nothing is", async () => {
    const { closed } = await page("page-closed");
    const { isClosed } = await page("page-closed-state");
    closed({ notes: ["n_0003"], start: 0, end: 960 });
    assert.ok(isClosed("n_0003") && isClosed("n_0003-2") && isClosed("tab-n_0003"));
    assert.ok(!isClosed("n_0004"));
    closed({});
    assert.ok(!isClosed("n_0003"));
});

test("pages engraved again close the same notes, and so does every new card in focus (E-closed-1, E-closed-11)", async () => {
    const { closed } = await page("page-closed");
    const { show } = await page("page-layout");
    const { showCard } = await page("page-card");
    // The page's selection layer, as page.ts adds it before the first pages show.
    (await page("page-selection")).installSelection();
    shownNow.pages = [parse(svg)];
    show({ pages: [svg], timemap });
    assert.equal(closed({ notes: ["a1"], start: 0, end: 3840 }), 1);
    assert.ok(headHidden(shownNow.pages[0], "a1") && !headHidden(shownNow.pages[0], "a2"));
    // The iPad turned, «Вид страницы», «Ноты крупнее»: the same notes engraved on new pages.
    shownNow.pages = [parse(svg)];
    show({ pages: [svg], timemap });
    assert.ok(headHidden(shownNow.pages[0], "a1"), "closed on the pages engraved again");
    shownNow.card = [parse(svg)];
    showCard({ pages: [svg], timemap, start: 0 });
    assert.ok(headHidden(shownNow.card[0], "a1") && !headHidden(shownNow.card[0], "b1"), "closed on the card");
    closed({});
    assert.ok(!headHidden(shownNow.pages[0], "a1") && !headHidden(shownNow.card[0], "a1"), "open everywhere again");
    shownNow.pages = [];
    shownNow.card = [];
});

/** Plays `tick` on a page whose notes sounding are `ids`, `lit` keeping those marked as playing; what `playing` answered. */
async function play(tick, ids, lit, system) {
    const { playing } = await page("page-sounding");
    const { state } = await page("page-state");
    const { ScoreTimeline } = await import("../../src/shared/wwwroot/js/score/score-timeline.js");
    const element = (id) => ({ closest: () => system, classList: { add: (name) => name === "playing" && lit.add(id), remove: () => lit.delete(id) } });
    globalThis.document = fake({ querySelector: (selector) => (selector.startsWith("#pages [id=") ? element(/"(.*)"/.exec(selector)[1]) : null) });
    state.timeline = ScoreTimeline.fromTimemap([{ qstamp: 0, on: ids }, { qstamp: 1, off: ids }]);
    try {
        return playing({ tick, playing: true, auto: system !== null });
    } finally {
        state.timeline = null;
        globalThis.document = pageDocument;
    }
}

test("while the piece plays the closed notes are not lit as they sound; the open ones are (plan item 2)", async () => {
    const { closed } = await page("page-closed");
    const lit = new Set();
    closed({ notes: ["n_0001"], start: 0, end: 480 });
    await play(100, ["n_0001", "n_0002"], lit, null);
    assert.deepEqual([...lit], ["n_0002"]);
    closed({});
});

test("«Лентой» follows the notes sounding when all of them are closed, none lit (E-closed-8)", async () => {
    const { closed } = await page("page-closed");
    const lit = new Set();
    // The system below the screen, 800 high: the page scrolls it up under the reading line (72 px).
    const system = { getBoundingClientRect: () => ({ top: 2000, bottom: 2400 }) };
    closed({ notes: ["n_0005"], start: 0, end: 480 });
    assert.equal(await play(100, ["n_0005"], lit, system), 2000 - 72);
    assert.deepEqual([...lit], [], "nothing lit");
    closed({});
});

test("a fact's notes closed are neither coloured nor ringed, and both again once they open (E-closed-9)", async () => {
    const { closed } = await page("page-closed");
    const { highlight, forgetRings } = await page("page-rings");
    const { state } = await page("page-state");
    const note = () => {
        const names = new Set();
        const classList = { add: (name) => names.add(name), remove: (name) => names.delete(name) };
        return { names, classList, closest: () => null, querySelector: () => null, getBoundingClientRect: () => ({ left: 0, top: 0, width: 10, height: 10 }) };
    };
    const notes = new Map([["n_1", note()], ["n_2", note()]]);
    const rings = [];
    globalThis.document = fake({
        getElementById: (id) => notes.get(id) ?? null,
        querySelector: () => null,
        querySelectorAll: (selector) => (selector === "body > .ring" ? [...rings] : []),
        createElement: () => {
            const ring = { dataset: {}, style: {}, setAttribute: () => {}, remove: () => rings.splice(rings.indexOf(ring), 1) };
            return ring;
        },
        body: { append: (ring) => rings.push(ring) },
    });
    state.timeline = { spans: [...notes.keys()].map((id) => ({ id, onset: 0, end: 240 })), rests: [] };
    try {
        closed({ notes: ["n_1"], start: 0, end: 240 });
        highlight({ places: [{ onset: 0, end: 240, noteIds: ["n_1", "n_2"] }], scroll: false });
        assert.deepEqual([...notes].filter(([, each]) => each.names.has("highlight")).map(([id]) => id), ["n_2"]);
        assert.equal(rings.length, 1, "the open note's ring alone");
        closed({});
        assert.ok(notes.get("n_1").names.has("highlight"), "coloured again as it opens, with no new choice");
        assert.equal(rings.length, 2);
    } finally {
        forgetRings();
        state.timeline = null;
        globalThis.document = pageDocument;
    }
});

test("the count over the notes goes while notes are hidden and is back as they show (brief 4.9.1)", async () => {
    const { closed } = await page("page-closed");
    const { count } = await page("page-count");
    const { state } = await page("page-state");
    const marks = [];
    globalThis.document = fake({
        querySelector: () => null,
        querySelectorAll: (selector) => (selector === "body > .count-mark" ? [...marks] : []),
        createElement: () => {
            const mark = { dataset: {}, style: {}, setAttribute: () => {}, remove: () => marks.splice(marks.indexOf(mark), 1) };
            return mark;
        },
        body: { append: (mark) => marks.push(mark) },
    });
    const before = { timeline: state.timeline, geometry: state.geometry };
    state.timeline = { spans: [], rests: [], onsetOf: () => undefined };
    state.geometry = { playhead: (tick) => ({ x: tick, top: 90, bottom: 210 }) };
    try {
        assert.equal(count({ marks: [{ at: 0, text: "1", kind: "beat" }, { at: 480, text: "2", kind: "beat" }] }), 2);
        closed({ notes: ["n_1"], start: 0, end: 960 });
        assert.equal(marks.length, 0, "hidden with the notes");
        closed({});
        assert.equal(marks.length, 2, "back as the notes show");
        count({});
    } finally {
        Object.assign(state, before);
        globalThis.document = pageDocument;
    }
});
