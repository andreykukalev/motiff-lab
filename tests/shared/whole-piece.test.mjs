// «Вся пьеса» (whole-piece.ts): where the bars of the whole piece engraved small lie, and how the
// time of each goes across it, on Für Elise laid out as PolkaWholeEngraving lays it out for an 11-inch iPad.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { wholePiece } from "../../src/shared/wwwroot/js/score/whole-piece.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

const FUR_ELISE = readFileSync(new URL("../contracts/elise.musicxml", import.meta.url), "utf8");
const SMALL = {
    font: "Leland", scale: 18, pageWidth: 6278, pageHeight: 60000, adjustPageHeight: true, pageMarginLeft: 32, pageMarginRight: 0,
    pageMarginTop: 160, pageMarginBottom: 40, spacingSystem: 18, breaks: "auto", header: "none", footer: "none", svgViewBox: true, expandNever: true,
};
const WIDTH = 1130;

async function whole(music = FUR_ELISE) {
    const toolkit = new VerovioToolkit(await createVerovioModule());
    toolkit.setOptions(SMALL);
    assert.ok(toolkit.loadData(music));
    assert.equal(toolkit.getPageCount(), 1);
    return wholePiece(toolkit.renderToSVG(1), toolkit.renderToTimemap({ includeRests: true, includeMeasures: true }), WIDTH);
}

test("every bar of the whole piece lies in the picture, one after another in time and along its line", async () => {
    const { height, bars } = await whole();
    assert.equal(bars.length, 97);
    assert.equal(bars[0].tick, 0);
    for (const [index, bar] of bars.entries()) {
        assert.ok(bar.left >= 0 && bar.right <= WIDTH + 1 && bar.left < bar.right, `bar ${index} across`);
        assert.ok(bar.top >= 0 && bar.bottom <= height && bar.above <= bar.top && bar.top < bar.bottom && bar.bottom <= bar.below, `bar ${index} down`);
        assert.ok(bar.end > bar.tick && Number.isFinite(bar.end), `bar ${index} in time`);
        const before = bars[index - 1];
        if (before === undefined) {
            continue;
        }
        assert.equal(before.end, bar.tick);
        if (before.system === bar.system) {
            assert.ok(bar.left >= before.right - 1, `bar ${index} after the one before it`);
        } else {
            assert.equal(bar.system, before.system + 1);
            assert.ok(bar.top > before.bottom, `the line of bar ${index} under the one before it`);
        }
    }
});

/** The whole time of each of `bars` goes across it, from its start to its end, and from left to right. */
function goAcross(bars) {
    for (const { tick, end, left, right, times } of bars) {
        assert.equal(times[0].tick, tick);
        assert.deepEqual(times.at(-1), { tick: end, x: right });
        assert.ok(times[0].x >= left);
        times.slice(1).forEach((moment, index) => assert.ok(moment.tick > times[index].tick && moment.x >= times[index].x));
    }
}

test("a bar's time goes across it from its start through its notes to its end", async () => {
    const { bars } = await whole();
    goAcross(bars);
    assert.ok(bars.every((bar) => bar.times.length > 2), "its notes too");
});

test("a bar of rests is crossed evenly, and one that starts with a rest from before its first note, as in the notes (placeInBar)", async () => {
    const staff = '<staffDef n="1" lines="5" clef.shape="G" clef.line="2" meter.count="4" meter.unit="4"/>';
    const bar = (n, inside) => `<measure n="${n}"><staff n="1"><layer n="1">${inside}</layer></staff></measure>`;
    const note = (id) => `<note xml:id="${id}" dur="4" pname="c" oct="5"/>`;
    const { bars } = await whole(`<?xml version="1.0" encoding="UTF-8"?>
<mei xmlns="http://www.music-encoding.org/ns/mei" meiversion="5.0"><meiHead><fileDesc><titleStmt><title>t</title></titleStmt><pubStmt/></fileDesc></meiHead>
<music><body><mdiv><score><scoreDef><staffGrp>${staff}</staffGrp></scoreDef><section>
${bar(1, note("a1") + note("a2") + note("a3") + note("a4"))}${bar(2, "<mRest/>")}${bar(3, `<rest dur="2"/>${note("c1")}${note("c2")}`)}
</section></score></mdiv></body></music></mei>`);
    goAcross(bars);
    const [, rests, later] = bars;
    assert.deepEqual(rests.times.map((moment) => moment.x), [rests.left, rests.right]);
    assert.ok(later.times[0].x < later.times[1].x, "the sound moves while the rest lasts");
    assert.equal(later.times.length, 4);
});
