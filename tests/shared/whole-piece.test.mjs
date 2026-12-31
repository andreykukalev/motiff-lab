// «Вся пьеса» (whole-piece.ts): the lines of the notes' own pages stand in columns, one after another, and the time of
// each bar goes across it, on Für Elise as the app engraves it.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { readPage } from "../../src/shared/wwwroot/js/score/page-reader.js";
import { A4_LAYOUT } from "../../src/shared/wwwroot/js/score/score-page.js";
import { ScoreTimeline } from "../../src/shared/wwwroot/js/score/score-timeline.js";
import { wholePiece } from "../../src/shared/wwwroot/js/score/whole-piece.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

const FUR_ELISE = readFileSync(new URL("../contracts/elise.musicxml", import.meta.url), "utf8");
const SHEET = { page: 300, columns: 3, gap: 28, between: 12, over: 12, under: 8, above: 16 };
/** The ink of a line beyond its staves, in the page's units. */
const INK = 200;

/** The piece on its pages, small on `sheet`; `lines` of it on each page are the pages' own. */
async function whole(music = FUR_ELISE, sheet = SHEET) {
    const toolkit = new VerovioToolkit(await createVerovioModule());
    toolkit.setOptions({ ...A4_LAYOUT });
    assert.ok(toolkit.loadData(music));
    const pages = Array.from({ length: toolkit.getPageCount() }, (_, index) => readPage(toolkit.renderToSVG(index + 1), index + 1));
    const timeline = ScoreTimeline.fromTimemap(toolkit.renderToTimemap({ includeRests: true, includeMeasures: true }));
    const inkOf = (bar) => {
        const page = pages[bar.page - 1];
        const line = page.systems.find((system) => system.bars.some((index) => page.bars[index].id === bar.id));
        const box = { left: line.left - INK, top: line.top - INK, right: line.right, bottom: line.bottom + INK };
        return { box, numbers: [{ left: line.left - INK, top: line.top - INK, right: line.left, bottom: line.top }] };
    };
    return { ...wholePiece(pages, timeline, inkOf, sheet), pages };
}

test("the lines are the pages' own, in three columns or in two, and only the columns differ", async () => {
    const firsts = [];
    for (const columns of [3, 2]) {
        const { width, height, bars, lines, pages } = await whole(FUR_ELISE, { ...SHEET, columns });
        assert.equal(bars.length, 97);
        assert.equal(lines.length, pages.flatMap((page) => page.systems).length);
        assert.deepEqual(lines.map((line) => line.page), pages.flatMap((page) => page.systems.map(() => page.number)));
        const inColumn = Math.ceil(lines.length / columns);
        const across = (width - SHEET.gap * (columns - 1)) / columns;
        bars.forEach((bar, index) => {
            const left = Math.floor(bar.system / inColumn) * (across + SHEET.gap);
            assert.ok(bar.left >= left && bar.right <= left + across && bar.left < bar.right, `bar ${index} in its column`);
            assert.ok(bar.above >= SHEET.over + SHEET.above - 0.001 && bar.bottom + SHEET.under <= height + 0.001 && bar.above <= bar.top && bar.bottom <= bar.below, `bar ${index} down`);
            const before = bars[index - 1];
            if (before !== undefined) {
                assert.equal(before.end, bar.tick);
                assert.equal(bar.system, before.system + (bar.left < before.right - 1 || bar.top !== before.top ? 1 : 0));
            }
        });
        lines.slice(1).forEach((line, index) => {
            const above = lines[index];
            if ((index + 1) % inColumn !== 0) {
                assert.ok(line.top >= above.top + above.from.bottom - above.from.top + SHEET.between - 0.001, `line ${index + 2} under the one before it`);
            }
        });
        firsts.push(lines.map((_, system) => bars.find((bar) => bar.system === system).tick));
    }
    assert.deepEqual(firsts[0], firsts[1]);
});

test("the number of a line's first bar goes with its line into its column", async () => {
    const { bars, numbers, lines } = await whole();
    assert.equal(numbers.length, lines.length);
    lines.forEach((line, system) => {
        const first = bars.find((bar) => bar.system === system);
        const near = (one, other) => assert.ok(Math.abs(one - other) < 0.01, `${one} ${other}, line ${system}`);
        near(numbers[system].right, first.left);
        near(numbers[system].bottom, first.top);
        near(numbers[system].left - 1, line.left);
    });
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
