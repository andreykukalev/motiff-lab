// «Знаки в тактах» (2.0 stage 3; Scripts/score/sign-frames.ts): which engraved element a kind of sign music-core lists is,
// so the page frames the sign the musician chose. Run in Node on the compiled modules:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { showsGlyph, signLook } from "../../src/shared/wwwroot/js/score/sign-frames.js";

test("a clef, a key signature and a time signature are looked for where the line starts too; a sign in a bar only there", () => {
    assert.deepEqual(signLook("bass"), { classes: ["clef"], glyph: "E062", startsLine: true });
    assert.equal(signLook("keySignature").startsLine, true);
    assert.equal(signLook("timeSignature").startsLine, true);
    assert.deepEqual(signLook("sharp"), { classes: ["accid"], glyph: "E262" });
    assert.deepEqual(signLook("rest").classes, ["rest", "mRest"]);
});

test("a tuplet of any count is the tuplet's number; a kind with no element of its own frames nothing", () => {
    assert.deepEqual(signLook("tuplet5"), signLook("triplet"));
    assert.equal(signLook("grace"), null);
    assert.equal(signLook("tablature"), null);
    assert.equal(signLook("toString"), null, "an inherited name is no kind");
});

test("an accidental or a clef is told by its glyph, a sign with one look by its class alone", () => {
    assert.equal(showsGlyph(signLook("sharp"), ["#E262-abc"]), true);
    assert.equal(showsGlyph(signLook("sharp"), ["#E261-abc"]), false, "a natural is no sharp");
    assert.equal(showsGlyph(signLook("treble"), ["E050-1"]), true);
    assert.equal(showsGlyph(signLook("slur"), []), true);
});

test("the classes and glyphs are the ones Verovio engraves «К Элизе» with", () => {
    const fixture = readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8");
    for (const kind of ["treble", "bass", "sharp", "natural", "timeSignature", "rest"]) {
        const look = signLook(kind);
        assert.ok(look.classes.some((name) => fixture.includes(`class=\\"${name}`)), `${kind}: its class`);
        assert.ok(look.glyph === undefined || fixture.includes(`#${look.glyph}`), `${kind}: its glyph`);
    }
});
