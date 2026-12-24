// «Вся пьеса» (whole-piece.ts): where the bars of the whole piece engraved small lie, and when each of
// their notes sounds, on Für Elise laid out as PolkaWholeEngraving lays it out for an 11-inch iPad.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { wholePiece } from "../../src/shared/wwwroot/js/score/whole-piece.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

const FUR_ELISE = readFileSync(new URL("../contracts/elise.musicxml", import.meta.url), "utf8");
const SMALL = {
    font: "Leland", scale: 18, pageWidth: 6278, pageHeight: 60000, adjustPageHeight: true, pageMarginLeft: 0, pageMarginRight: 0,
    pageMarginTop: 160, pageMarginBottom: 40, spacingSystem: 18, breaks: "auto", header: "none", footer: "none", svgViewBox: true, expandNever: true,
};
const WIDTH = 1130;

async function whole() {
    const toolkit = new VerovioToolkit(await createVerovioModule());
    toolkit.setOptions(SMALL);
    assert.ok(toolkit.loadData(FUR_ELISE));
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

test("a bar's onsets stand in it from its start to its end, in time and from left to right", async () => {
    const { bars } = await whole();
    for (const bar of bars) {
        assert.ok(bar.onsets.length > 0);
        bar.onsets.forEach(({ tick, x }, index) => {
            assert.ok(tick >= bar.tick && tick < bar.end && x >= bar.left && x <= bar.right);
            assert.ok(index === 0 || (tick > bar.onsets[index - 1].tick && x >= bar.onsets[index - 1].x));
        });
    }
});
