// The rhythm of two hands as one strip (brief 4.4.13, canvas B-42; Scripts/roll/roll-rhythm.ts): how its bars are laid
// in rows, where a tick is and which tick a tap names, and what it draws over the fake page's recording canvas: the right
// hand in the kit's ink, the left in brass; the sound's cursor is an element of its own over them, moved alone, and the
// row it comes to is scrolled into view. Run in Node on the compiled output:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import test from "node:test";
import { fakePage } from "./roll-fake-dom.mjs";

const page = fakePage({ width: 800 });
const { RollRhythm, rhythmRows, rowOfTick, scrollToRow, tickAt, xOfTick } = await import("../../src/shared/wwwroot/js/roll/roll-rhythm.js");

const bars = [1, 2, 3, 4, 5].map((number) => ({ number, onset: (number - 1) * 1920, end: number * 1920 }));

test("the bars go in rows of as many as they are given", () => {
    const wide = rhythmRows(bars, 1500, 44, 80, 5);
    assert.deepEqual(wide.rows.map((row) => row.bars.map((bar) => bar.number)), [[1, 2, 3, 4, 5]]);
    const narrow = rhythmRows(bars, 500, 44, 80, 2);
    assert.deepEqual(narrow.rows.map((row) => row.bars.map((bar) => bar.number)), [[1, 2], [3, 4], [5]]);
    assert.equal(narrow.rows[1].top, narrow.rowHeight);
    assert.equal(narrow.height, narrow.rowHeight * 3);
    assert.equal(rhythmRows([], 500, 44, 80, 1).rows.length, 0);
});

test("a tick is across the bar that holds it, and a tap names the tick under it", () => {
    const layout = rhythmRows(bars, 500, 44, 80, 2);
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

test("the row that holds the sound is scrolled into view when it is not wholly seen", () => {
    const layout = rhythmRows(bars, 500, 44, 80, 2);
    assert.deepEqual([0, 1919, 3840, 7680, 9600].map((tick) => rowOfTick(layout, tick)), [0, 0, 1, 2, 2], "the last bar's end is its row's");
    assert.equal(rowOfTick(layout, -1), -1);
    assert.equal(rowOfTick(layout, 9601), -1, "past the place: no row");
    const view = layout.rowHeight + 20;
    assert.equal(scrollToRow(layout, 0, 0, view), undefined, "the first row is seen");
    assert.equal(scrollToRow(layout, 1, 0, view), layout.rowHeight, "the second is cut by the foot: it comes to the top");
    assert.equal(scrollToRow(layout, 2, layout.rowHeight, view), layout.rowHeight * 2);
    assert.equal(scrollToRow(layout, 0, layout.rowHeight, view), 0, "back at the start of a lap");
    assert.equal(scrollToRow(layout, 1, layout.rowHeight - 10, view), undefined, "wholly seen: the strip stays");
    assert.equal(scrollToRow(layout, 9, 0, view), undefined);
});

test("the sound moving moves the cursor alone and brings its row into view", () => {
    const told = [];
    const strip = new RollRhythm(page.host, { seek() {}, paper() {}, zoom: (report) => told.push(report) });
    const scroller = page.host.children.at(-1);
    const [canvas, cursor] = scroller.children[0].children;
    scroller.clientWidth = 500;
    scroller.clientHeight = 200;
    scroller.scrollTop = 0;
    strip.show({ bars, beats: [], right: [{ onset: 0, end: 480 }], left: [], together: [] }, { right: "правая", left: "левая", aria: "ритм" });
    const layout = rhythmRows(bars, 500, 44, 80, 2);
    assert.equal(cursor.hidden, false);
    assert.equal(scroller.scrollTop, 0);
    canvas.log.length = 0;
    const sizes = [canvas.width, canvas.height];
    strip.position(960);
    strip.position(4000);
    assert.equal(canvas.log.length, 0, "the strokes are not drawn again as the sound goes");
    assert.deepEqual([canvas.width, canvas.height], sizes, "and the canvas is not sized again");
    assert.equal(scroller.scrollTop, layout.rowHeight, "the sound came to the second row, which was out of view");
    assert.ok(cursor.style.transform.includes(`${layout.rows[1].top + layout.lane - 8}px)`), cursor.style.transform);
    scroller.scrollTop = 0;
    strip.position(4400);
    assert.equal(scroller.scrollTop, 0, "the same row: what the musician scrolled to stays");
    strip.position(99_999);
    assert.equal(cursor.hidden, true, "outside the place: no cursor");
    assert.deepEqual(told.map(({ bars: shown, auto }) => [shown, auto]), [[2, true]], "how much a row holds, once");
    strip.step("timeIn");
    assert.deepEqual(told.slice(1).map(({ bars: shown, auto }) => [shown, auto]), [[1, false]]);
    assert.equal(canvas.style.height, `${layout.rowHeight * 5}px`, "a bar a row");
    strip.show(null);
});

test("the strip draws the right hand in ink, the left in brass and the cursor over them, and a tap seeks", () => {
    const sought = [];
    let papers = 0;
    const strip = new RollRhythm(page.host, { seek: (tick) => sought.push(tick), paper: () => papers++, zoom() {} });
    const scroller = page.host.children.at(-1);
    const [canvas, cursor] = scroller.children[0].children;
    assert.equal(scroller.hidden, true, "nothing shown before a rhythm is given");
    scroller.clientWidth = 800;
    const hands = { bars: bars.slice(0, 2), beats: [0, 480, 960, 1440, 1920, 2400, 2880, 3360], right: [{ onset: 0, end: 480 }, { onset: 1920, end: 2880 }], left: [{ onset: 0, end: 960 }], together: [0] };
    strip.show(hands, { right: "правая", left: "левая", aria: "ритм двух рук" });
    assert.equal(strip.shown, true);
    assert.equal(scroller.hidden, false);
    assert.equal(canvas.getAttribute("aria-label"), "ритм двух рук");
    const fills = (colour) => canvas.log.filter((line) => line === `fillStyle="${colour}"`).length;
    assert.ok(fills("#16140f") >= 2, "the right hand and the meeting in ink");
    assert.equal(fills("#b5832a"), 1, "the left hand's one stroke in brass");
    assert.ok(canvas.log.some((line) => line.startsWith('fillText "правая"')) && canvas.log.some((line) => line.startsWith('fillText "левая"')));
    assert.equal(fills("#d2381c"), 0, "the cursor is no part of the strokes' canvas");
    assert.equal(cursor.hidden, false, "the cursor at the start");
    const start = cursor.style.transform;
    assert.match(start, /^translate\(\d+px, 36px\)$/, "two knob radii over the right hand's lane");

    canvas.log.length = 0;
    strip.position(480);
    assert.equal(canvas.log.length, 0, "the cursor moved draws nothing again");
    assert.notEqual(cursor.style.transform, start);

    const tap = (clientX, clientY, held = 50) => {
        const event = { clientX, clientY, pointerId: 1, pointerType: "touch", isPrimary: true, timeStamp: 1000 };
        for (const [type, timeStamp] of [["pointerdown", 1000], ["pointerup", 1000 + held], ["click", 1000 + held]]) {
            scroller.dispatch(type, { ...event, timeStamp });
        }
    };
    tap(5, 60);
    tap(700, 60, 600);
    sought.length = 0;
    tap(5, 60, 600);
    assert.deepEqual([sought, papers], [[], 1], "beside the bars it is the empty paper's, and a hold there is nothing");
    tap(700, 60);
    assert.equal(sought.length, 1);
    assert.ok(sought[0] > 1920 && sought[0] < 3840, "a tap in the second bar seeks inside it");
    strip.show(null);
    assert.equal(scroller.hidden, true);
    assert.equal(strip.shown, false);
});
