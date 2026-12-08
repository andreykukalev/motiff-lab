// Closed notes (v1.18 «Сначала сам», plan items 2 and 4; Scripts/score/closed-notes.ts, ipad-page/page-closed.ts): on
// pages Verovio engraves as the app does, the notes of a closed stretch vanish with their accidentals, ledger lines, stems,
// beams, rests, slurs, ties, dynamics, pedal and fingering, one hand alone where only it is closed, and the staves, clefs,
// signatures and barlines stay; the hint «Ритм» puts the rhythm back without the heads; nothing closed shows everything.
// Run in Node on the compiled modules, after `dotnet build src/shared`:
//   node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { CLOSED, CLOSED_BAR, closeNotes } from "../../src/shared/wwwroot/js/score/closed-notes.js";
import { A4_LAYOUT, NOTE_SPACING } from "../../src/shared/wwwroot/js/score/score-page.js";
import { ScoreTimeline } from "../../src/shared/wwwroot/js/score/score-timeline.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

const root = new URL("../../", import.meta.url);

/** An SVG element as the rule reads it: its tag, attributes, children and classes. */
class Element {
    constructor(tagName, attributes) {
        this.tagName = tagName;
        this.attributes = attributes;
        this.children = [];
        const names = new Set((attributes.get("class") ?? "").split(/\s+/).filter(Boolean));
        this.classList = {
            contains: (name) => names.has(name),
            toggle: (name, on) => {
                const now = on ?? !names.has(name);
                if (now) names.add(name);
                else names.delete(name);
                return now;
            },
        };
    }

    get id() {
        return this.attributes.get("id") ?? "";
    }

    getAttribute(name) {
        return this.attributes.get(name) ?? null;
    }

    setAttribute(name, value) {
        this.attributes.set(name, value);
    }

    removeAttribute(name) {
        this.attributes.delete(name);
    }

    /** Every element below this one with the class `name`, in document order. */
    all(name) {
        return this.children.flatMap((child) => [...(child.classList.contains(name) ? [child] : []), ...child.all(name)]);
    }

    byId(id) {
        return this.id === id ? this : this.children.map((child) => child.byId(id)).find(Boolean) ?? null;
    }
}

/** Verovio's SVG read into elements (it is well-formed XML: tags and attributes are all the rule reads). */
function parse(svg) {
    const top = new Element("#document", new Map());
    const open = [top];
    for (const [, closing, name, attributes, empty] of svg.matchAll(/<(\/?)([\w:-]+)([^>]*?)(\/?)>/g)) {
        if (closing) {
            open.pop();
            continue;
        }
        const element = new Element(name, new Map([...attributes.matchAll(/([\w:-]+)="([^"]*)"/g)].map((match) => [match[1], match[2]])));
        open.at(-1).children.push(element);
        if (!empty) open.push(element);
    }
    return top.children.find((child) => child.tagName === "svg");
}

const MEI = `<?xml version="1.0" encoding="UTF-8"?>
<mei xmlns="http://www.music-encoding.org/ns/mei" meiversion="5.0"><meiHead><fileDesc><titleStmt><title>t</title></titleStmt><pubStmt/></fileDesc></meiHead>
<music><body><mdiv><score><scoreDef><staffGrp symbol="brace" bar.thru="true">
<staffDef n="1" lines="5" clef.shape="G" clef.line="2" meter.count="4" meter.unit="4"/>
<staffDef n="2" lines="5" clef.shape="F" clef.line="4" meter.count="4" meter.unit="4"/></staffGrp></scoreDef>
<section>
<measure n="1"><staff n="1"><layer n="1">
<beam><note xml:id="a1" dur="8" pname="c" oct="6" dots="1"/><note xml:id="a2" dur="16" pname="a" oct="5" accid="s"/></beam>
<tuplet num="3" numbase="2" num.format="count"><note xml:id="a3" dur="8" pname="e" oct="5"/><note xml:id="a4" dur="8" pname="f" oct="5"/><note xml:id="a5" dur="8" pname="g" oct="5"><artic artic="acc"/></note></tuplet>
<chord xml:id="c_a6" dur="2"><note xml:id="a6" pname="c" oct="5" tie="i"/><note xml:id="a7" pname="e" oct="5"/></chord>
</layer></staff>
<staff n="2"><layer n="1"><note xml:id="b1" dur="4" pname="c" oct="2"/><rest xml:id="r1" dur="4"/><note xml:id="b2" dur="2" pname="e" oct="2"/></layer></staff>
<dynam xml:id="dyn" staff="1" place="below" tstamp="1">p</dynam>
<hairpin xml:id="cresc" form="cres" staff="1" place="below" tstamp="2" tstamp2="0m+4"/>
<slur xml:id="slur" staff="1" startid="#a1" endid="#a5"/>
<fermata xml:id="ferm" staff="1" place="above" tstamp="3"/>
<pedal xml:id="ped" staff="2" place="below" tstamp="1" dir="down"/>
<fing xml:id="fing-a1" startid="#a1" staff="1" place="above">3</fing>
</measure>
<measure n="2"><staff n="1"><layer n="1"><chord xml:id="c_a6-2" dur="1"><note xml:id="a6-2" pname="c" oct="5" tie="t"/><note xml:id="a7-2" pname="e" oct="5"/></chord></layer></staff>
<staff n="2"><layer n="1"><mRest xml:id="r2"/></layer></staff></measure>
</section></score></mdiv></body></music></mei>`;

const toolkit = new VerovioToolkit(await createVerovioModule());
toolkit.setOptions({ ...A4_LAYOUT, ...NOTE_SPACING, xmlIdSeed: 1 });
assert.ok(toolkit.loadData(MEI), toolkit.getLog());
const svg = toolkit.renderToSVG(1);
const timeline = ScoreTimeline.fromTimemap(toolkit.renderToTimemap({ includeRests: true, includeMeasures: true }));

const RIGHT = ["a1", "a2", "a3", "a4", "a5", "a6", "a7"];
const LEFT = ["b1", "b2"];

/** A fresh page, closed over `notes` (a tied note's later piece with its note) from tick `start` on, with or without the rhythm. */
function close(notes, { start = 0, end = 3840, rhythm = false, page = parse(svg), on = timeline } = {}) {
    const ids = new Set(notes);
    const onset = (id) => [...on.spans, ...on.rests].find((span) => span.id === id)?.onset;
    const count = closeNotes([page], notes === null ? null : {
        hides: (id) => ids.has(id) || ids.has(id.replace(/-\d+$/, "")),
        within: (id) => onset(id) !== undefined && onset(id) >= start && onset(id) < end,
        rhythm,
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
    assert.ok(page.all("measure").every((bar) => bar.classList.contains(CLOSED_BAR) && bar.getAttribute("aria-label") === "Ноты закрыты"));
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

test("«Ритм» puts back stems, flags, beams, dots, tuplets, ties and rests; heads, accidentals, ledger lines, slurs and dynamics stay hidden", () => {
    const { page, hidden, part, mark } = close([...RIGHT, ...LEFT], { rhythm: true });
    assert.ok([...RIGHT, ...LEFT].every((id) => hidden(part(id, "notehead"))));
    assert.ok(hidden(part("a2", "accid")) && hidden(part("a5", "artic")));
    assert.ok(!hidden(part("a1", "stem")) && !hidden(part("a1", "dots")) && !hidden(part("c_a6", "stem")));
    assert.ok(page.all("beam")[0].children.filter((child) => child.tagName === "polygon").every((bar) => !hidden(bar)));
    assert.ok(!hidden(page.all("tupletNum")[0]) && !hidden(page.byId("r1")) && !hidden(mark("tie")));
    assert.ok(page.all("ledgerLines").flatMap((group) => group.children).every(hidden));
    assert.ok(hidden(mark("slur")) && hidden(mark("dynam")) && hidden(mark("pedal")));
});

test("nothing closed shows every part again and takes the bars' label away", () => {
    const { page } = close([...RIGHT, ...LEFT]);
    const { count } = close(null, { page });
    assert.equal(count, 0);
    const walk = (element) => [element, ...element.children.flatMap(walk)];
    assert.ok(walk(page).every((element) => !element.classList.contains(CLOSED)));
    assert.ok(page.all("measure").every((bar) => !bar.classList.contains(CLOSED_BAR) && bar.getAttribute("aria-label") === null && bar.getAttribute("role") === null));
});

test("Für Elise's first page as the app engraves it: every note closed, every head hidden, and the staves, clefs and barlines stay", () => {
    const fixture = JSON.parse(readFileSync(new URL("tests/contracts/page-scenarios/fixtures/fur-elise-score.json", root), "utf8"));
    const page = parse(fixture.pages[0]);
    const notes = page.all("note").map((note) => note.id);
    const { count, hidden } = close(notes, { page, end: Infinity, on: ScoreTimeline.fromTimemap(fixture.timemap) });
    assert.equal(count, notes.length);
    assert.ok(page.all("notehead").every(hidden) && page.all("rest").every(hidden));
    assert.ok(["clef", "keySig", "barLine", "staff"].every((name) => page.all(name).every((element) => !hidden(element))));
});
