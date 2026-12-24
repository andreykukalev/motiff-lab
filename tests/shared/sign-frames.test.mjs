// «Знаки в тактах» (2.0 stage 3; Scripts/score/sign-frames.ts): which engraved element a kind of sign music-core lists is,
// so the page frames the sign the musician chose. Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { isOver, showsSign, signLook } from "../../src/shared/wwwroot/js/score/sign-frames.js";

test("a clef, a key signature and a time signature are looked for where the line starts too; a sign in a bar only there", () => {
    assert.deepEqual(signLook("bass"), { classes: ["clef"], glyphs: ["E062"], startsLine: true });
    assert.equal(signLook("keySignature").startsLine, true);
    assert.equal(signLook("timeSignature").startsLine, true);
    assert.deepEqual(signLook("sharp"), { classes: ["accid"], glyphs: ["E262"] });
    assert.deepEqual(signLook("rest").classes, ["rest", "mRest"]);
});

test("a tuplet of any count is the tuplet's number; a kind with no element of its own frames nothing", () => {
    assert.deepEqual(signLook("tuplet5"), signLook("triplet"));
    assert.equal(signLook("grace"), null);
    assert.equal(signLook("tablature"), null);
    assert.equal(signLook("toString"), null, "an inherited name is no kind");
});

test("an accidental or a clef is told by its glyph, a sign with one look by its class alone", () => {
    assert.equal(showsSign(signLook("sharp"), drawn({ hrefs: ["#E262-abc"] })), true);
    assert.equal(showsSign(signLook("sharp"), drawn({ hrefs: ["#E261-abc"] })), false, "a natural is no sharp");
    assert.equal(showsSign(signLook("treble"), drawn({ hrefs: ["E050-1"] })), true);
    assert.equal(showsSign(signLook("slur"), drawn({})), true);
});

/** What the page reads of an engraved element, with nothing but what a test names. */
function drawn(read) {
    return { hrefs: [], text: "", points: [], left: 0, lines: [], ...read };
}

/** The first of a bar's elements that is the sign of `kind`, as the page looks for it. */
function framed(kind, bar) {
    const index = bar.findIndex((element) => showsSign(signLook(kind), element));
    return index < 0 ? null : index;
}

test("of two articulations in a bar the accent is framed, never the staccato dot before it", () => {
    const bar = [drawn({ hrefs: ["#E4A2-s1"] }), drawn({ hrefs: ["#E4A0-s1"] })];
    assert.equal(framed("accent", bar), 1);
    assert.equal(framed("accent", [drawn({ hrefs: ["#E4A1-s1"] })]), 0, "the accent under the note too");
    assert.equal(framed("accent", [bar[0], drawn({ hrefs: ["#E4A3-s1"] }), drawn({ hrefs: ["#E4AC-s1"] })]), null, "staccato and marcato alone: nothing");
});

test("of two hairpins in a bar each explanation frames its own, by the way it opens", () => {
    const louder = drawn({ points: [900, 100, 300, 160, 900, 220] });
    const softer = drawn({ points: [1000, 100, 1600, 160, 1000, 220] });
    assert.equal(framed("crescendo", [softer, louder]), 1);
    assert.equal(framed("diminuendo", [louder, softer]), 1);
    assert.equal(framed("diminuendo", [louder]), null);
    assert.equal(framed("crescendo", [drawn({ points: [300, 100, 900, 100] })]), null, "a hairpin cut by the line's end does not tell: nothing");
});

test("of two words in a bar each explanation frames its own", () => {
    const bar = [drawn({ text: "\n  rit.\n" }), drawn({ text: "a tempo" }), drawn({ text: "cresc." })];
    assert.equal(framed("ritardando", bar), 0);
    assert.equal(framed("aTempo", bar), 1);
    assert.equal(framed("crescendoWord", bar), 2);
    assert.equal(framed("diminuendoWord", bar), null);
    assert.equal(framed("accelerando", [drawn({ text: "dolce" })]), null, "another word is no sign of these");
});

test("a repeat's start and its end are told by the bar line each is, also in a line's first bar after its clef and key", () => {
    // A short first bar as Verovio engraves it: the start stands past the bar's middle (1404 of 0-2808), after the clef.
    const dots = ["#E044-s1"];
    const start = drawn({ hrefs: dots, left: 1794, lines: [1794, 2700] });
    const end = drawn({ hrefs: dots, left: 2700, lines: [1794, 2700] });
    assert.equal(framed("repeatStart", [start, end]), 0);
    assert.equal(framed("repeatEnd", [start, end]), 1, "a bar repeated alone has both");
    assert.equal(framed("repeatEnd", [start, drawn({ left: 2700, lines: [1794, 2700] })]), null, "a plain bar line is no repeat");
    assert.equal(framed("finalLine", [start, drawn({ left: 2700, lines: [1794, 2700] })]), 1, "a double or final line is the bar's last");
    assert.equal(framed("repeatStart", [drawn({ hrefs: dots, left: 900, lines: [900] })]), null, "a start drawn in the bar before, as one sign with its end: nothing");
});

test("an ending is framed from any bar under its bracket, never from its neighbours", () => {
    assert.equal(signLook("ending").overBars, true);
    const bracket = { left: 180, right: 490 };
    assert.equal(isOver(bracket, { left: 0, right: 300 }), true, "a line's first bar, its clef before the bracket");
    assert.equal(isOver(bracket, { left: 300, right: 400 }), true, "in the middle");
    assert.equal(isOver(bracket, { left: 400, right: 497 }), true, "the last, the bracket's end a little short of the line");
    assert.equal(isOver({ left: 0, right: 83 }, { left: 0, right: 100 }), true, "a short bar, the bracket stopped before the repeat's dots");
    assert.equal(isOver(bracket, { left: 497, right: 600 }), false, "the bar after");
    assert.equal(isOver(bracket, { left: 488, right: 600 }), false, "the bar after, its box a little over the line");
    assert.equal(isOver({ left: 300, right: 490 }, { left: 0, right: 300 }), false, "the bar before");
});

test("the classes and glyphs are the ones Verovio engraves «К Элизе» with", () => {
    const fixture = readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8");
    for (const kind of ["treble", "bass", "sharp", "natural", "timeSignature", "rest", "repeatStart", "repeatEnd", "ending"]) {
        const look = signLook(kind);
        assert.ok(look.classes.some((name) => fixture.includes(`class=\\"${name}`)), `${kind}: its class`);
        assert.ok(look.glyphs === undefined || look.glyphs.some((glyph) => fixture.includes(`#${glyph}`)), `${kind}: its glyph`);
    }
});
