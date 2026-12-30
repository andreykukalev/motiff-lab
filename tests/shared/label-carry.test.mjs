// Where a label led to another place goes (behavior.md, «Метка: перенести»; #1434): Scripts/score/label-carry.ts, the bar a
// word is over and the place as long as the old one from there. In Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { test } from "node:test";

const { barUnderWord, carriedPlace } = await import("../../src/shared/wwwroot/js/score/label-carry.js");

/** Bars of the lengths given, in quarters. */
function barsOf(...quarters) {
    let tick = 0;
    return quarters.map((length) => ({ tick, end: (tick += length * 480) }));
}

const span = (start, end) => ({ start: start * 480, end: end * 480 });

test("a place keeps its length in bars, and where in them it starts and ends", () => {
    const bars = barsOf(4, 4, 4, 4, 4, 4);
    assert.deepEqual(carriedPlace(bars, span(0, 8), 3), span(12, 20));
    assert.deepEqual(carriedPlace(bars, span(1, 6), 2), span(9, 14), "«1.2–2.2» goes to «3.2–4.2»");
    assert.deepEqual(carriedPlace(bars, span(0, 8), 5), span(16, 24), "no further than the last bar");
    assert.deepEqual(carriedPlace(bars, span(8, 16), 2), span(8, 16), "to its own bar: the same place");
    assert.deepEqual(carriedPlace(bars, span(12, 20), 0), span(0, 8));
});

test("a pickup counts from the bar it ends, and a bar of another meter takes what it has", () => {
    const bars = barsOf(1, 3, 3, 3, 2, 3);
    assert.deepEqual(carriedPlace(bars, span(0, 4), 2), span(6, 10), "from the pickup's beat 3 on");
    assert.deepEqual(carriedPlace(bars, span(4, 7), 0), span(0, 1), "a whole bar onto the pickup is the pickup");
    assert.deepEqual(carriedPlace(bars, span(1, 4), 4), span(10, 12), "a bar of three onto one of two");
    assert.deepEqual(carriedPlace(bars, span(3, 4), 4), span(10, 12), "the third beat of a bar of two: the bar");
    assert.equal(carriedPlace([...bars.slice(0, 5), { tick: 12 * 480, end: Infinity }], span(1, 4), 5), null, "while the piece's end is not known");
    assert.equal(carriedPlace(bars, span(20, 24), 1), null, "a place past the bars");
});

test("a word is over the bars under it: most of the gap between two lines is the lower one's", () => {
    const line = (top, index) => ({ left: 0, right: 200, top, bottom: top + 100, bars: [index, index + 1] });
    const bar = (index, left) => ({ index, left, right: left + 100 });
    const geometry = { systems: [line(100, 0), line(300, 2)], bars: [bar(0, 0), bar(1, 100), bar(2, 0), bar(3, 100)] };
    const over = (x, y) => barUnderWord(geometry, x, y)?.index;
    assert.deepEqual([over(50, 10), over(150, 150), over(50, 220), over(50, 230), over(150, 350), over(500, 900), over(-20, 150)], [0, 1, 0, 2, 3, 3, 0]);
    assert.equal(barUnderWord({ systems: [], bars: [] }, 0, 0), undefined);
});
