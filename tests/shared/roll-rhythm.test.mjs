// The rhythm of two hands as one strip (brief 4.4.13, canvas B-42; Scripts/roll/roll-rhythm.ts): how its bars are laid
// in rows, where a tick is and which tick a tap names, and what it draws over the fake page's recording canvas: the right
// hand in the kit's ink, the left in brass, the sound's cursor in the one `playhead` red. Run in Node on the compiled output:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import test from "node:test";
import { fakePage } from "./roll-fake-dom.mjs";

const page = fakePage({ width: 800 });
const { RollRhythm, rhythmRows, tickAt, xOfTick } = await import("../../src/shared/wwwroot/js/roll/roll-rhythm.js");

const bars = [1, 2, 3, 4, 5].map((number) => ({ number, onset: (number - 1) * 1920, end: number * 1920 }));

test("the bars go in rows of as many as keep a bar four touch targets wide", () => {
    const wide = rhythmRows(bars, 1500, 44, 80);
    assert.deepEqual(wide.rows.map((row) => row.bars.map((bar) => bar.number)), [[1, 2, 3, 4, 5]], "eight would fit: one row");
    const narrow = rhythmRows(bars, 500, 44, 80);
    assert.deepEqual(narrow.rows.map((row) => row.bars.map((bar) => bar.number)), [[1, 2], [3, 4], [5]]);
    assert.equal(narrow.rows[1].top, narrow.rowHeight);
    assert.equal(narrow.height, narrow.rowHeight * 3);
    assert.equal(rhythmRows(bars, 200, 44, 80).rows.length, 5, "a narrow window: a bar a row");
    assert.equal(rhythmRows([], 500, 44, 80).rows.length, 0);
});

test("a tick is across the bar that holds it, and a tap names the tick under it", () => {
    const layout = rhythmRows(bars, 500, 44, 80);
    const [first, second] = layout.rows;
    assert.equal(xOfTick(layout, first, 0), 80);
    assert.equal(xOfTick(layout, first, 1920), 80 + layout.barWidth);
    assert.equal(xOfTick(layout, first, 3840), 80 + layout.barWidth * 2, "the row's end is its last bar's");
    assert.equal(xOfTick(layout, second, 0), undefined, "another row's tick");
    assert.equal(tickAt(layout, 80 + layout.barWidth / 2, 10), 960);
    assert.equal(tickAt(layout, 80 + layout.barWidth * 1.25, layout.rowHeight + 10), 3840 + 1920 + 480);
    assert.equal(tickAt(layout, 40, 10), undefined, "the hands' names take no tap");
    assert.equal(tickAt(layout, 80 + layout.barWidth * 1.5, layout.rowHeight * 2 + 10), undefined, "beside the last row's one bar");
});

test("the strip draws the right hand in ink, the left in brass and the cursor in the playhead's red, and a tap seeks", () => {
    const sought = [];
    const strip = new RollRhythm(page.host, (tick) => sought.push(tick));
    const scroller = page.host.children.at(-1);
    const canvas = scroller.children[0];
    assert.equal(scroller.hidden, true, "nothing shown before a rhythm is given");
    scroller.clientWidth = 800;
    const hands = { bars: bars.slice(0, 2), beats: [0, 480, 960, 1440, 1920, 2400, 2880, 3360], right: [{ onset: 0, end: 480 }, { onset: 1920, end: 2880 }], left: [{ onset: 0, end: 960 }], together: [0] };
    strip.show(hands, { right: "правая", left: "левая", aria: "ритм двух рук" });
    assert.equal(strip.shown, true);
    assert.equal(scroller.hidden, false);
    assert.equal(canvas.getAttribute("aria-label"), "ритм двух рук");
    const fills = (colour) => canvas.log.filter((line) => line === `fillStyle="${colour}"`).length;
    assert.ok(fills("#16140f") >= 2, "the right hand and the meeting in ink");
    assert.equal(fills("#e3b65b"), 1, "the left hand's one stroke in brass");
    assert.ok(canvas.log.some((line) => line.startsWith('fillText "правая"')) && canvas.log.some((line) => line.startsWith('fillText "левая"')));
    assert.equal(fills("#d2381c"), 1, "the cursor at the start");

    canvas.log.length = 0;
    strip.position(0);
    assert.equal(canvas.log.length, 0, "the cursor where it was draws nothing again");
    strip.position(480);
    assert.equal(fills("#d2381c"), 1);

    canvas.dispatch("click", { clientX: 5, clientY: 60 });
    assert.deepEqual(sought, [], "a tap on a hand's name seeks nowhere");
    canvas.dispatch("click", { clientX: 700, clientY: 60 });
    assert.equal(sought.length, 1);
    assert.ok(sought[0] > 1920 && sought[0] < 3840, "a tap in the second bar seeks inside it");
    strip.show(null);
    assert.equal(scroller.hidden, true);
    assert.equal(strip.shown, false);
});
