// Closed notes (v1.18 «Сначала сам», plan items 2 and 4; Scripts/score/closed-notes.ts, ipad-page/page-closed.ts): on
// pages Verovio engraves as the app does, the notes of a closed stretch vanish with their accidentals, ledger lines, stems,
// beams, rests, slurs, ties, dynamics, pedal and fingering, one hand alone where only it is closed, and the staves, clefs,
// signatures and barlines stay; nothing closed shows everything. Where the heads and staves are is the page's reading of the
// same SVG (page-reader.ts), as the page keeps it.
// Run in Node on the compiled modules, after `dotnet build src/shared`:
//   node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { CLOSED, closeNotes } from "../../src/shared/wwwroot/js/score/closed-notes.js";
import { readPage } from "../../src/shared/wwwroot/js/score/page-reader.js";
import { ScoreTimeline } from "../../src/shared/wwwroot/js/score/score-timeline.js";
import { parse, svg, timemap } from "./closed-page.mjs";

const root = new URL("../../", import.meta.url);

const timeline = ScoreTimeline.fromTimemap(timemap);

const RIGHT = ["a1", "a2", "a3", "a4", "a5", "a6", "a7"];
const LEFT = ["b1", "b2"];

/** A fresh page (`text` engraved), closed over `notes` (a tied note's later piece with its note) in the stretch [start, end). */
function close(notes, { start = 0, end = 3840, text = svg, page = parse(text), on = timeline } = {}) {
    const ids = new Set(notes);
    const onset = (id) => [...on.spans, ...on.rests].find((span) => span.id === id)?.onset;
    const count = closeNotes([{ svg: page, read: readPage(text, 1) }], notes === null ? null : {
        hides: (id) => ids.has(id) || ids.has(id.replace(/-\d+$/, "")),
        within: (id) => onset(id) !== undefined && onset(id) >= start && onset(id) < end,
        label: "Ноты закрыты",
    });
    const hidden = (element) => element.classList.contains(CLOSED);
    const part = (id, name) => page.byId(id).children.find((child) => child.classList.contains(name));
    return { page, count, hidden, part, mark: (name) => page.all(name)[0] };
}

test("every note closed: heads, accidentals, stems, beams, tuplets, ledger lines, rests and every mark on the notes vanish; the staff stays", () => {
    const { page, count, hidden, part, mark } = close([...RIGHT, ...LEFT]);
    assert.equal(count, 11, "a1–a7, b1, b2 and the tied pieces a6-2, a7-2");
    for (const id of [...RIGHT, ...LEFT]) {
        assert.ok(hidden(part(id, "notehead")), `${id}'s head`);
    }
    assert.ok(hidden(part("a2", "accid")) && hidden(part("a1", "dots")) && hidden(part("a1", "stem")) && hidden(part("a5", "artic")));
    assert.ok(hidden(part("c_a6", "stem")), "the chord's own stem");
    assert.ok(page.all("beam")[0].children.filter((child) => child.tagName === "polygon").every(hidden), "the beam");
    assert.ok(hidden(page.all("tupletNum")[0]) && hidden(page.all("tupletBracket")[0]));
    assert.ok(page.all("ledgerLines").flatMap((group) => group.children).every(hidden), "every ledger line's dash");
    assert.ok(page.all("rest").every(hidden) && page.all("mRest").every(hidden), "the rests in the stretch");
    for (const name of ["slur", "tie", "dynam", "hairpin", "fermata", "pedal", "fing"]) {
        assert.ok(hidden(mark(name)), name);
    }
    for (const name of ["clef", "meterSig", "barLine", "staff", "measure"]) {
        assert.ok(page.all(name).every((element) => !hidden(element)), `${name} stays`);
    }
    assert.ok(page.all("staff").flatMap((staff) => staff.children.filter((child) => child.tagName === "path")).every((line) => !hidden(line)), "the staff lines");
    assert.ok(page.all("measure").every((bar) => bar.getAttribute("role") === "img" && bar.getAttribute("aria-label") === "Ноты закрыты"), "E-closed-15");
});

test("the right hand closed: the left hand's notes, ledger lines, rest and pedal stay, and a dynamic between the staves too (E-closed-3)", () => {
    const { hidden, part, mark, page } = close(RIGHT);
    assert.ok(RIGHT.every((id) => hidden(part(id, "notehead"))));
    assert.ok(LEFT.every((id) => !hidden(part(id, "notehead")) && !hidden(part(id, "stem"))));
    assert.ok(page.all("ledgerLines")[0].children.every(hidden), "above the treble staff");
    assert.ok(page.all("ledgerLines")[1].children.every((dash) => !hidden(dash)), "below the bass staff");
    assert.ok(!hidden(page.byId("r1")) && !hidden(page.byId("r2")), "the left hand's rests");
    assert.ok(!hidden(mark("pedal")) && !hidden(mark("dynam")) && !hidden(mark("hairpin")));
    assert.ok(hidden(mark("slur")) && hidden(mark("tie")) && hidden(mark("fermata")) && hidden(mark("fing")));
});

test("the left hand closed: the right hand reads whole, the pedal goes", () => {
    const { hidden, part, mark, page } = close(LEFT);
    assert.ok(RIGHT.every((id) => !hidden(part(id, "notehead"))));
    assert.ok(hidden(part("b1", "notehead")) && hidden(part("b2", "notehead")) && hidden(page.byId("r1")));
    assert.ok(hidden(mark("pedal")));
    for (const name of ["slur", "tie", "dynam", "fermata", "fing"]) {
        assert.ok(!hidden(mark(name)), name);
    }
});

test("a stretch from the middle of a bar: a slur that starts before it stays, a tie that starts in it goes (E-closed-4)", () => {
    const { hidden, part, mark } = close(["a3", "a4", "a5", "a6", "a7", "b2"], { start: 480 });
    assert.ok(!hidden(part("a1", "notehead")) && !hidden(mark("slur")));
    assert.ok(hidden(part("a3", "notehead")) && hidden(mark("tie")));
    assert.ok(!hidden(part("b1", "notehead")) && !hidden(mark("pedal")));
});

test("a beam only partly closed stays, with the stems of its closed notes under it; their heads go (E-closed-2)", () => {
    const { page, hidden, part } = close(["a2"], { start: 360, end: 480 });
    assert.ok(hidden(part("a2", "notehead")) && hidden(part("a2", "accid")));
    assert.ok(!hidden(part("a2", "stem")));
    assert.ok(page.all("beam")[0].children.filter((child) => child.tagName === "polygon").every((bar) => !hidden(bar)));
    const first = close(["a1"], { start: 0, end: 360 });
    assert.ok(!first.hidden(first.part("a1", "stem")) && first.hidden(first.part("a1", "dots")), "the stem stays, the dot by the head goes");
});

test("nothing closed shows every part again and takes the bars' label away", () => {
    const { page } = close([...RIGHT, ...LEFT]);
    const { count } = close(null, { page });
    assert.equal(count, 0);
    const walk = (element) => [element, ...element.children.flatMap(walk)];
    assert.ok(walk(page).every((element) => !element.classList.contains(CLOSED)));
    assert.ok(page.all("measure").every((bar) => bar.getAttribute("aria-label") === null && bar.getAttribute("role") === null));
});

test("Für Elise's first page as the app engraves it: every note closed, every head hidden, and the staves, clefs and barlines stay", () => {
    const fixture = JSON.parse(readFileSync(new URL("tests/contracts/page-scenarios/fixtures/fur-elise-score.json", root), "utf8"));
    const page = parse(fixture.pages[0]);
    const notes = page.all("note").map((note) => note.id);
    const { count, hidden } = close(notes, { text: fixture.pages[0], page, end: Infinity, on: ScoreTimeline.fromTimemap(fixture.timemap) });
    assert.equal(count, notes.length);
    assert.ok(page.all("notehead").every(hidden) && page.all("rest").every(hidden));
    assert.ok(["clef", "keySig", "barLine", "staff"].every((name) => page.all(name).every((element) => !hidden(element))));
});
