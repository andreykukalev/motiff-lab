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
import { parse, svg, timemap, withBeam } from "./closed-page.mjs";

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

/** The bars of a page's first beam: hidden or not, and from where to where across each piece of it goes. */
function beamBars({ page, hidden }) {
    return page.all("beam")[0].children.filter((child) => child.tagName === "polygon").map((bar) => {
        const points = bar.getAttribute("points").split(" ").map((point) => point.split(",").map(Number));
        return { hidden: hidden(bar), from: Math.min(...points.map(([x]) => x)), to: Math.max(...points.map(([x]) => x)), points };
    });
}

/** Where a note's stem is across. */
const stemX = ({ part }, id) => Number(part(id, "stem").children[0].getAttribute("d").match(/M([\d.]+)/)[1]);

test("a beam only partly closed is cut to its open note, whose stem stays; nothing of it tells the closed one (E-closed-2)", () => {
    const whole = beamBars(close(null));
    const last = close(["a2"], { start: 360, end: 480 });
    assert.ok(last.hidden(last.part("a2", "notehead")) && last.hidden(last.part("a2", "accid")) && last.hidden(last.part("a2", "stem")));
    assert.ok(!last.hidden(last.part("a1", "stem")));
    const middle = (stemX(last, "a1") + stemX(last, "a2")) / 2;
    const [eighth, sixteenth] = beamBars(last);
    assert.deepEqual([eighth.hidden, eighth.from, eighth.to], [false, whole[0].from, middle], "the eighth's bar ends halfway");
    assert.ok(sixteenth.hidden, "the sixteenth's own bar goes");
    const slope = (bar) => (bar.points[1][1] - bar.points[0][1]) / (bar.points[1][0] - bar.points[0][0]);
    assert.ok(Math.abs(slope(eighth) - slope(whole[0])) < 0.001, "as slanted as it was");

    const first = close(["a1"], { start: 0, end: 360 });
    assert.ok(first.hidden(first.part("a1", "stem")) && first.hidden(first.part("a1", "dots")) && !first.hidden(first.part("a2", "stem")));
    assert.deepEqual(beamBars(first).map((bar) => [bar.hidden, bar.from, bar.to]),
        [[false, middle, whole[0].to], [false, Math.max(middle, whole[1].from), whole[1].to]], "the open sixteenth has both bars");
});

test("a closed sixteenth's own short bar goes with it, also where it reaches past the middle; the open note has the bars it had", () => {
    const note = (id, more) => `<note xml:id="${id}" pname="c" oct="6" ${more}/>`;
    const dotted = close(["a1"], { text: withBeam(note("a1", 'dur="16"') + note("a2", 'dur="8" dots="1"')), end: 120 });
    const [eighths, short] = beamBars(dotted);
    assert.deepEqual([eighths.hidden, eighths.from], [false, (stemX(dotted, "a1") + stemX(dotted, "a2")) / 2]);
    assert.ok(short.to > eighths.from, "Verovio's short bar reaches past the middle");
    assert.ok(short.hidden, "«16, dotted 8»: the open eighth has one bar");

    const syncopated = close(["a1"], { text: withBeam(note("a1", 'dur="16"') + note("a2", 'dur="8"') + note("a8", 'dur="16"')), end: 120 });
    const shown = beamBars(syncopated).filter((bar) => !bar.hidden);
    const stems = ["a2", "a8"].map((id) => stemX(syncopated, id));
    assert.equal(shown.length, 2, "«16, 8, 16»: the eighths' bar and the last sixteenth's own");
    assert.ok(shown.every((bar) => stems.some((x) => x >= bar.from && x <= bar.to)), "each stands on an open stem");
});

test("a beam closed in its middle keeps an end over the open notes at both sides, and is whole again once nothing is closed", () => {
    const fixture = JSON.parse(readFileSync(new URL("tests/contracts/page-scenarios/fixtures/fur-elise-score.json", root), "utf8"));
    const page = parse(fixture.pages[0]);
    const beam = page.all("beam").find((one) => one.all("note").length === 6);
    const notes = beam.all("note").map((note) => note.id);
    const bars = () => beam.children.filter((child) => child.tagName === "polygon");
    const before = bars().map((bar) => bar.getAttribute("points"));
    const on = ScoreTimeline.fromTimemap(fixture.timemap);
    const middle = close(notes.slice(2, 4), { text: fixture.pages[0], page, end: Infinity, on });
    const stems = notes.map((id) => stemX(middle, id));
    const xs = bars().filter((bar) => !middle.hidden(bar)).flatMap((bar) => bar.getAttribute("points").split(" ").map((point) => Number(point.split(",")[0])));
    assert.ok(xs.some((x) => x < stems[1]) && xs.some((x) => x > stems[4]), "it stays over the open notes");
    assert.ok(xs.every((x) => x <= (stems[1] + stems[2]) / 2 || x >= (stems[3] + stems[4]) / 2), "no corner over the closed notes");
    close(null, { text: fixture.pages[0], page });
    assert.deepEqual(bars().map((bar) => bar.getAttribute("points")), before);
    assert.ok(bars().every((bar) => bar.getAttribute("data-whole") === null));
});

test("nothing closed shows every part again and takes the bars' label away", () => {
    const { page } = close([...RIGHT, ...LEFT]);
    const { count } = close(null, { page });
    assert.equal(count, 0);
    const walk = (element) => [element, ...element.children.flatMap(walk)];
    assert.ok(walk(page).every((element) => !element.classList.contains(CLOSED)));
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
