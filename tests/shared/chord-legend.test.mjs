// The guitar view's chord legend (version 1.9, и-1; Scripts/score/chord-legend.ts): laid out as large as its room allows,
// drawn as SVG, and given its room by Verovio under the first page's title (Engraver.guitar's `legendRoom`), checked on
// music-core's guitar.view answer for Für Elise (tests/contracts/facade-answers/guitar.view.json).
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { legendLayout, legendSvg } from "../../src/shared/wwwroot/js/score/chord-legend.js";
import { A4_LAYOUT } from "../../src/shared/wwwroot/js/score/score-page.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

const root = new URL("../../", import.meta.url);
const answer = JSON.parse(readFileSync(new URL("tests/contracts/facade-answers/guitar.view.json", root), "utf8")).answers[0].answer;
const engraver = readFileSync(new URL("src/ipad/App/MotiffLab/Platform/Engraver.swift", root), "utf8");
const legendRoom = Number(/static let legendRoom = (\d+)/.exec(engraver)?.[1]);

/** The first staff's top line and the staff space on page 1 of the guitar version laid out with `room` under the title. */
async function firstStaff(room) {
    const toolkit = new VerovioToolkit(await createVerovioModule());
    toolkit.setOptions({ ...A4_LAYOUT, justifyVertically: false, bottomMarginHeader: room });
    assert.ok(toolkit.loadData(answer.mei));
    const lines = [...toolkit.renderToSVG(1).matchAll(/<path d="M\d+ (\d+) L\d+ \d+" stroke-width="13"/g)].map((line) => Number(line[1]));
    return { top: lines[0], space: lines[1] - lines[0] };
}

test("Verovio leaves room under the title for a row of diagrams with the caption", async () => {
    assert.ok(legendRoom > A4_LAYOUT.bottomMarginHeader, "Engraver.swift names the legend's room");
    const plain = await firstStaff(A4_LAYOUT.bottomMarginHeader);
    const roomy = await firstStaff(legendRoom);
    const added = (roomy.top - plain.top) / plain.space;
    // Seventeen shapes, Für Elise's at «Мелодия и аккорды», across the A4 page's 100 staff spaces, in the room less the half
    // staff space page-guitar.ts keeps above and below: in one row, as large as the width allows (one shape's cell in a
    // seventeenth of it), the height no limit.
    const fit = legendLayout(17, false, 100, added - 1);
    assert.equal(fit.rows, 1);
    assert.equal(fit.scale, legendLayout(1, false, 100 / 17, Infinity).scale, `the room added (${added} staff spaces) is not what shrinks the legend`);
    assert.ok(fit.scale > 0.8, "and the diagrams stay near a staff space");
});

test("the legend shrinks into more rows rather than past its box, never larger than a staff space", () => {
    assert.deepEqual(legendLayout(3, false, 100, 30), { perRow: 3, rows: 1, scale: 1 });
    const narrow = legendLayout(17, false, 40, 30);
    assert.ok(narrow.rows > 1, "a narrow page takes more rows");
    assert.ok(narrow.scale <= 1 && narrow.scale > 0.5);
    assert.deepEqual(legendLayout(0, false, 100, 10), { perRow: 0, rows: 0, scale: 0 });
});

test("a diagram starts where music-core says: the nut drawn thick, another fret named at its left", () => {
    const at = (shape) => legendSvg({ caption: "", shapes: [shape] }, { x: 0, y: 0, width: 18000, height: 1700, space: 180 });
    const nut = at({ name: "Am", frets: [null, 0, 2, 2, 1, 0], baseFret: 1 });
    assert.match(nut, /legend-fret nut/);
    const high = at({ name: "D", frets: [null, 5, 7, 7, 7, 5], baseFret: 5 });
    assert.doesNotMatch(high, /legend-fret nut/);
    assert.match(high, /text-anchor="end" font-size="0.8">5</);
    assert.equal(answer.shapes.every((shape) => shape.baseFret === 1), true, "Für Elise's open shapes start at the nut");
});

test("the SVG names each shape once, marks open and muted strings, and says what a shape sounds under a capo", () => {
    const shapes = answer.shapes.map((shape) => ({ name: shape.name, frets: shape.frets, baseFret: shape.baseFret }));
    const svg = legendSvg({ caption: "Chords found from the notes · no capo", shapes }, { x: 0, y: 0, width: 18000, height: 1700, space: 180 });
    assert.match(svg, /^<g class="chord-legend" transform="translate\(0 0\) scale\(180\)">/);
    assert.equal((svg.match(/class="legend-name"/g) ?? []).length, shapes.length);
    assert.match(svg, />Am</);
    assert.equal((svg.match(/class="legend-mark"[^>]*>×/g) ?? []).length, 1, "Am leaves string 6 out");
    assert.doesNotMatch(svg, /legend-sounds/, "no capo, nothing sounds otherwise");

    const capo = legendSvg({ caption: "Capo 2 & <more>", shapes: [{ name: "Am", frets: [null, 0, 2, 2, 1, 0], baseFret: 1, sounds: "Bm" }] }, { x: 0, y: 0, width: 18000, height: 1700, space: 180 });
    assert.match(capo, /class="legend-sounds"[^>]*>= Bm</);
    assert.match(capo, /Capo 2 &amp; &lt;more&gt;/);
    assert.equal(legendSvg({ caption: "", shapes }, { x: 0, y: 0, width: 18000, height: 0, space: 180 }), "");

    const alone = legendSvg({ caption: "Capo on fret 3", shapes: [] }, { x: 10, y: 20, width: 18000, height: 1700, space: 180 });
    assert.match(alone, /^<g class="chord-legend" transform="translate\(10 20\) scale\(180\)"><text class="legend-caption"[^>]*>Capo on fret 3<\/text><\/g>$/);
    assert.equal(legendSvg({ caption: "Capo on fret 3", shapes: [] }, { x: 0, y: 0, width: 18000, height: 100, space: 180 }), "", "no room, nothing");
});
