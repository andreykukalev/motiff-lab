// Whose a short tap on the sheet is (Scripts/score/sheet-taps.ts; kit «Полка», PS-15): every point of the sheet is asked,
// on Für Elise engraved as the app does, in the two appearances a page has: two pages side by side, whose gaps between the
// systems are too narrow to be paper, and one page across the width, whose gaps are paper. Then what wins over what where
// two zones meet, on a small sheet; and which press is a short tap (short-press.ts).
//   dotnet build src/shared && node --test tests/shared
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { ShortPress } from "../../src/shared/wwwroot/js/score/short-press.js";
import { tapOwner } from "../../src/shared/wwwroot/js/score/sheet-taps.js";
import { readPage } from "../../src/shared/wwwroot/js/score/page-reader.js";
import { ScoreGeometry } from "../../src/shared/wwwroot/js/score/score-geometry.js";
import { A4_LAYOUT, NOTE_SPACING } from "../../src/shared/wwwroot/js/score/score-page.js";
import { ScoreTimeline } from "../../src/shared/wwwroot/js/score/score-timeline.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

/** The kit's zones, by the tokens' names. */
const { size } = JSON.parse(readFileSync(new URL("../../design/polka/tokens.json", import.meta.url), "utf8"));
const px = (name) => Number.parseFloat(size[name].$value);
const ZONES = { paper: px("paper-margin"), edge: px("hit-place-edge"), cursor: px("hit-cursor"), staff: px("hit-staff"), head: px("hit-notehead") };

/** A sheet `width` × `height` in view, with the pages at `places` (left, top and width), as score.css lays them. */
async function engraved(width, height, places) {
    const toolkit = new VerovioToolkit(await createVerovioModule());
    toolkit.setOptions({ ...A4_LAYOUT, ...NOTE_SPACING });
    toolkit.loadData(readFileSync(new URL("../contracts/elise.musicxml", import.meta.url), "utf8"));
    const pages = places.map((_, index) => readPage(toolkit.renderToSVG(index + 1), index + 1));
    const timeline = ScoreTimeline.fromTimemap(toolkit.renderToTimemap({ includeRests: true, includeMeasures: true }));
    toolkit.destroy?.();
    const placed = places.map((place, index) => ({ left: place.left, top: place.top, scale: place.width / pages[index].width }));
    return { width, height, geometry: new ScoreGeometry(pages, placed, (id) => timeline.measureOnset(id)) };
}

/** iPad 11″ with the panels' room taken off: two pages side by side, and one across the width, its foot below the view. */
const landscape = () => engraved(1194, 618, [{ left: 151, top: 16, width: 415 }, { left: 628, top: 16, width: 415 }]);
const portrait = () => engraved(834, 978, [{ left: 16, top: 16, width: 802 }]);

const bare = (width) => ({ view: { left: 0, right: width }, place: [], rings: [], cursor: null });
const away = (box, x, y) => Math.max(box.left - x, x - box.right, box.top - y, y - box.bottom);

/** Asks every fourth point of the sheet, `told` of each with its owner. */
function sweep({ width, height, geometry }, sheet, told) {
    const counts = { notes: 0, paper: 0, neither: 0 };
    for (let y = 2; y < height; y += 4) {
        for (let x = 2; x < width; x += 4) {
            const owner = tapOwner(geometry, sheet, ZONES, x, y);
            counts[owner]++;
            told(x, y, owner);
        }
    }
    return counts;
}

for (const [name, sheet, gapsArePaper] of [["two pages side by side", landscape, false], ["one page across the width", portrait, true]]) {
    test(`every point of the sheet, ${name}: the staves and the slack round them are the notes', the margins paper`, async () => {
        const page = await sheet();
        const { width, geometry } = page;
        const counts = sweep(page, bare(width), (x, y, owner) => {
            const at = `${owner} at ${x}, ${y}`;
            const margin = x < ZONES.paper || x > width - ZONES.paper;
            const staff = Math.min(...geometry.systems.map((system) => away(system, x, y)));
            const head = Math.min(...geometry.notes.map((note) => away(note, x, y)));
            if (staff <= 0 || head <= 0 || (!margin && (staff <= ZONES.staff || head <= ZONES.head))) {
                assert.equal(owner, "notes", at);
            } else if (margin) {
                assert.equal(owner, "paper", at);
            } else {
                assert.notEqual(owner, "notes", at);
            }
        });
        assert.equal(counts.neither > 0, !gapsArePaper, "a narrow gap answers nothing; a wide one is paper");
        assert.ok(counts.paper > 0);
    });

    test(`the gaps between the systems, ${name}: ${gapsArePaper ? "paper" : "too narrow to be paper"}`, async () => {
        const { width, geometry } = await sheet();
        const [first, second] = geometry.systems;
        const x = first.right - 1;
        const y = (first.bottom + second.top) / 2;
        assert.equal(second.top - first.bottom - 2 * ZONES.staff >= ZONES.paper, gapsArePaper);
        assert.equal(tapOwner(geometry, bare(width), ZONES, x, y), gapsArePaper ? "paper" : "neither");
        assert.equal(tapOwner(geometry, bare(width), ZONES, x, first.top - 60), "paper", "over the first system");
    });

    test(`what the musician works with, ${name}: its zones take the tap over the paper and change nothing beside them`, async () => {
        const page = await sheet();
        const { width, geometry } = page;
        const [run] = geometry.band(geometry.bars[0].tick, geometry.bars[1].end);
        const worked = { ...bare(width), place: [run], rings: [{ x: run.left, y: run.bottom + 10 }, { x: run.right, y: run.bottom + 10 }], cursor: { x: run.left, top: run.top + 8, bottom: run.bottom - 8 } };
        sweep(page, worked, (x, y, owner) => {
            const zoned = (Math.min(Math.abs(x - run.left), Math.abs(x - run.right)) <= ZONES.edge / 2 && y >= run.top - ZONES.edge / 2 && y <= run.bottom + 10 + ZONES.edge / 2)
                || away(run, x, y) <= 0;
            assert.equal(owner, zoned ? "notes" : tapOwner(geometry, bare(width), ZONES, x, y), `${owner} at ${x}, ${y}`);
        });
    });
}

/** Two systems a little gap apart, their staves 30 from the view's left and right; one note on ledger lines under the first. */
const small = (gap) => ({ systems: [{ left: 30, right: 370, top: 100, bottom: 200 }, { left: 30, right: 370, top: 200 + gap, bottom: 300 + gap }], notes: [{ left: 200, right: 210, top: 215, bottom: 223 }] });
const asks = (sheet, gap = 100) => (x, y) => tapOwner(small(gap), { ...bare(400), ...sheet }, ZONES, x, y);

test("the margin is 44 wide at any height: the slack gives way to it, the staves themselves do not", () => {
    const at = asks({});
    assert.equal(at(1, 150), "paper", "the very edge of the screen");
    assert.equal(at(29, 150), "paper", "in the slack of the staves");
    assert.equal(at(31, 150), "notes", "on the staves, which reach into the margin");
    assert.equal(at(35, 210), "paper", "under the staves' end, in the slack");
    assert.equal(at(45, 210), "notes", "the same height past the margin");
});

test("a gap is paper from 44 between the slack of the two systems", () => {
    assert.equal(asks({}, 72)(100, 236), "paper");
    assert.equal(asks({}, 71)(100, 235.5), "neither");
    assert.equal(asks({}, 71)(10, 235.5), "paper", "the margin beside it stays paper");
    assert.equal(asks({}, 71)(205, 240), "notes", "a note on ledger lines keeps its own slack in it");
    assert.equal(asks({}, 71)(100, 60), "paper", "over the first system");
    assert.equal(asks({}, 71)(100, 400), "paper", "under the last");
});

test("the place's edge, the cursor and the empty part of the place win over the margin and the gap", () => {
    const place = { place: [{ left: 30, right: 200, top: 92, bottom: 208 }], rings: [{ x: 30, y: 218 }, { x: 200, y: 218 }] };
    assert.equal(asks(place)(8, 150), "notes", "the start edge's zone in the margin");
    assert.equal(asks(place)(4, 150), "paper", "past it");
    assert.equal(asks(place)(200, 241), "notes", "the end's ring under the place");
    assert.equal(asks(place)(200, 246), "paper");
    const cursor = { cursor: { x: 32, top: 100, bottom: 200 } };
    assert.equal(asks(cursor)(9, 150), "notes", "24 beside the cursor's line, on its system's height");
    assert.equal(asks(cursor)(9, 90), "paper", "over its system");
    assert.equal(asks(cursor)(7, 150), "paper");
});

test("only a short tap of one finger is a tap of the paper", () => {
    const at = (clientX, timeStamp, more = {}) => ({ isPrimary: true, pointerType: "touch", pointerId: 1, clientX, clientY: 50, timeStamp, ...more });
    const press = (...steps) => {
        const short = new ShortPress(() => 10);
        for (const [name, event] of steps) {
            short[name](event);
        }
        return short.wasTap();
    };
    assert.equal(press(["down", at(5, 0)], ["moved", at(14, 40)], ["lifted", at(14, 90)]), true, "a finger that trembles still taps");
    assert.equal(press(["down", at(5, 0)], ["moved", at(15, 40)], ["lifted", at(5, 90)]), false, "a drag that came back");
    assert.equal(press(["down", at(5, 0)], ["lifted", at(5, 2000)]), false, "a hold");
    assert.equal(press(["down", at(5, 0)], ["cancelled", at(5, 20)]), false, "a swipe the browser took");
    const second = { isPrimary: false, pointerId: 2 };
    assert.equal(press(["down", at(5, 0)], ["down", at(80, 10, second)], ["lifted", at(80, 60, second)], ["lifted", at(5, 90)]), false, "two fingers");
    assert.equal(press(["down", at(5, 0)], ["cancelled", at(5, 20)], ["down", at(5, 900)], ["lifted", at(5, 960)]), true, "the next press is its own");
    const mouse = { pointerType: "mouse", pointerId: 3 };
    assert.equal(press(["down", at(5, 0)], ["lifted", at(5, 52)], ["lifted", at(5, 52, mouse)]), true, "a click as WebKit tells it: a finger's press, and a mouse lifted that never came down");
    assert.equal(press(["down", at(5, 0)], ["moved", at(300, 20, mouse)], ["lifted", at(5, 52)]), true, "a mouse resting elsewhere");
    const pen = { pointerType: "pen" };
    assert.equal(press(["down", at(5, 0, pen)], ["lifted", at(5, 90, pen)]), true, "the stylus as a finger; where it writes the page's rules leave its tap alone");
    const writing = { ...pen, pointerId: 4 };
    assert.equal(press(["down", at(200, 0, writing)], ["down", at(5, 10)], ["moved", at(230, 40, writing)], ["lifted", at(5, 90)]), false, "a palm beside the stylus that writes");
});

test("a click that comes of a finger that slipped or was held is told once, and none of a mouse's or of the next press", () => {
    const at = (clientX, timeStamp, more = {}) => ({ isPrimary: true, pointerType: "touch", pointerId: 1, clientX, clientY: 50, timeStamp, ...more });
    const late = (...steps) => {
        const short = new ShortPress(() => 10);
        for (const [name, event] of steps) {
            short[name](event);
        }
        return [short.lateClick(), short.lateClick()];
    };
    const slipped = [["down", at(5, 0)], ["moved", at(20, 40)], ["lifted", at(20, 90)]];
    assert.deepEqual(late(...slipped), [true, false]);
    assert.deepEqual(late(["down", at(5, 0)], ["lifted", at(5, 900)]), [true, false], "held");
    const pen = { pointerType: "pen" };
    assert.deepEqual(late(["down", at(5, 0, pen)], ["lifted", at(5, 900, pen)]), [true, false], "the stylus held");
    assert.deepEqual(late(["down", at(5, 0)], ["lifted", at(5, 90)]), [false, false], "a short tap's own");
    assert.deepEqual(late(...slipped, ["down", at(5, 500)], ["lifted", at(5, 560)]), [false, false], "the next press's own");
    assert.deepEqual(late(["down", at(5, 0)], ["cancelled", at(20, 90)]), [false, false], "a scroll brings no click: one after it is VoiceOver's");
    const mouse = { pointerType: "mouse" };
    assert.deepEqual(late(["down", at(5, 0, mouse)], ["lifted", at(90, 90, mouse)]), [false, false]);
});
