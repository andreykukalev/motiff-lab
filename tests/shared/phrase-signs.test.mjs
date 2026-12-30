// The signs of the musician's own phrases over the notes and the pencil's boundary tool (kit «Полка», «Знак своей фразы»
// and «Части фразы»; canvas F-01…F-13, B-17; brief 4.3.9, 4.3.11, 4.3.19): Scripts/score/phrase-signs.ts.
import assert from "node:assert/strict";
import { test } from "node:test";

import {
    boundaryCaption, boundaryDrop, boundaryStops, boundaryTap, clearOf, divideStop, nearestStop, phraseBoundaries, placeSign, splitTargets, stopIn, targetOver,
} from "../../src/shared/wwwroot/js/score/phrase-signs.js";

const sizes = { numberRight: 12, numberAbove: 50, commaLeft: 19, commaAbove: 27, partLeft: 7, partAbove: 24, gap: 8, target: 44 };
const anchor = { system: 0, x: 100, staffTop: 300, limit: 400 };

test("a number stands 12 right of its barline, its top 50 above the top line", () => {
    const placed = placeSign(anchor, { number: 14, letter: 0, name: 0, height: 28, nameHeight: 22 }, [], sizes);
    assert.deepEqual(placed, { top: 250, number: 112, letter: null, flag: null, name: null, nameWidth: 0, right: 126 });
});

test("the first part's letter comes right after the number, the name after both", () => {
    const placed = placeSign(anchor, { number: 14, letter: 10, name: 40, height: 28, nameHeight: 22 }, [], sizes);
    assert.equal(placed.letter, 112 + 14 + 8);
    assert.equal(placed.name, 112 + 14 + 8 + 10 + 8);
    assert.equal(placed.right, 112 + 14 + 8 + 10 + 8 + 40);
});

test("a bookmark's flag stands after the number and the letter, before the name, and moves with them", () => {
    const ink = { number: 14, letter: 0, flag: 20, name: 40, height: 28, nameHeight: 22 };
    const placed = placeSign(anchor, ink, [], sizes);
    assert.deepEqual([placed.flag, placed.name, placed.right], [134, 162, 202]);
    const lettered = placeSign(anchor, { ...ink, letter: 10 }, [], sizes);
    assert.deepEqual([lettered.letter, lettered.flag, lettered.name], [134, 152, 180]);
    // The flag itself never lies on what is printed either: the number leaves it room.
    const volta = { left: 140, top: 255, right: 150, bottom: 270 };
    assert.deepEqual([placeSign(anchor, { ...ink, name: 0 }, [volta], sizes).number, placeSign(anchor, { ...ink, name: 0 }, [volta], sizes).flag], [158, 180]);
    assert.equal(placeSign(anchor, { ...ink, flag: 0 }, [], sizes).flag, null);
});

test("a number never lies on a printed mark: it moves right past it", () => {
    const volta = { left: 105, top: 255, right: 130, bottom: 270 };
    const placed = placeSign(anchor, { number: 14, letter: 0, name: 0, height: 28, nameHeight: 22 }, [volta], sizes);
    assert.equal(placed.number, 138);
});

test("a number moves past every printed mark in its way, one after another", () => {
    const printed = [{ left: 105, top: 255, right: 130, bottom: 270 }, { left: 140, top: 240, right: 160, bottom: 260 }];
    assert.equal(clearOf({ left: 112, top: 250, right: 126, bottom: 278 }, printed, 8, 400), 168);
});

test("a printed mark above or below the number does not move it", () => {
    const high = { left: 105, top: 200, right: 130, bottom: 249 };
    assert.equal(placeSign(anchor, { number: 14, letter: 0, name: 0, height: 28, nameHeight: 22 }, [high], sizes).number, 112);
});

test("with no room left in its bar the number stands over what is printed there", () => {
    const wide = { left: 105, top: 255, right: 395, bottom: 270 };
    assert.equal(clearOf({ left: 112, top: 250, right: 126, bottom: 278 }, [wide], 8, 400), null);
    const placed = placeSign(anchor, { number: 14, letter: 0, name: 0, height: 28, nameHeight: 22 }, [wide], sizes);
    assert.deepEqual([placed.number, placed.top], [112, 255 - 8 - 28]);
});

test("over one bar a label is the nearest to the notes and the number stands over it, name and all", () => {
    const ink = { number: 14, letter: 0, name: 60, height: 28, nameHeight: 22 };
    const label = { left: 112, top: 230, right: 232, bottom: 274 };
    const placed = placeSign(anchor, ink, [], sizes, 400, [label]);
    assert.deepEqual([placed.number, placed.name, placed.top], [112, 134, 230 - 28]);
    const second = { ...label, top: 186, bottom: 230 };
    assert.equal(placeSign(anchor, ink, [], sizes, 400, [label, second]).top, 186 - 28, "over every label there");
    const mark = { left: 105, top: 190, right: 130, bottom: 215 };
    assert.equal(placeSign(anchor, ink, [mark], sizes, 400, [label]).number, 138, "and past what is printed up there");
    assert.equal(placeSign(anchor, ink, [], sizes, 400, [{ ...label, left: 260, right: 380 }]).top, 250, "a label further on leaves it at the kit's height");
    assert.equal(placeSign(anchor, { ...ink, name: 160 }, [], sizes, 400, [{ ...label, left: 260, right: 380 }]).top, 202, "unless its name would lie on it");
});

test("a number stands over the labels of its bar however high they are, where it would lie on none of them too", () => {
    const ink = { number: 14, letter: 0, name: 0, height: 28, nameHeight: 0 };
    const raised = { left: 112, top: 200, right: 232, bottom: 244 };
    assert.equal(placeSign(anchor, ink, [], sizes, 400, [raised]).top, 250, "one of another bar leaves it");
    assert.equal(placeSign({ ...anchor, foot: 200 }, ink, [], sizes, 400, [raised]).top, 200 - 28);
    assert.equal(placeSign({ ...anchor, foot: 290 }, ink, [], sizes).top, 250, "never lower than the kit's height");
});

test("a name longer than the room before the next sign is cut there; one with room for no letter is not drawn", () => {
    const ink = { number: 14, letter: 0, name: 200, height: 28, nameHeight: 22 };
    const cut = placeSign(anchor, ink, [], sizes, 260);
    assert.deepEqual([cut.number, cut.name, cut.nameWidth, cut.right], [112, 134, 126, 260]);
    assert.deepEqual([placeSign(anchor, ink, [], sizes, 360).nameWidth, placeSign(anchor, ink, [], sizes, 150).name], [200, null]);
    assert.equal(placeSign(anchor, { ...ink, name: 12 }, [], sizes, 150).nameWidth, 12, "a short name whole");
});

test("a name may leave its number's bar as long as the number stays in it", () => {
    const ink = { number: 14, letter: 0, name: 200, height: 28, nameHeight: 22 };
    const bar = { ...anchor, limit: 200 };
    const tempo = { left: 105, top: 255, right: 150, bottom: 270 };
    assert.deepEqual([placeSign(bar, ink, [tempo], sizes, 600).number, placeSign(bar, ink, [tempo], sizes, 600).nameWidth], [158, 200]);
    const slur = { left: 105, top: 255, right: 190, bottom: 270 };
    assert.equal(placeSign(bar, ink, [slur], sizes, 600).number, 112, "past the slur it would leave its bar: it stands over it");
});

test("a name never lies on a printed mark: it is cut before it, from the number's place with the most room", () => {
    const ink = { number: 14, letter: 0, name: 200, height: 28, nameHeight: 22 };
    const tuplet = { left: 250, top: 255, right: 300, bottom: 270 };
    const kept = placeSign({ ...anchor, limit: 200 }, ink, [tuplet], sizes, 600);
    assert.deepEqual([kept.number, kept.name, kept.right], [112, 134, 242], "the number stays in its bar, the name ends before the mark");
    const low = { ...tuplet, top: 276, bottom: 290 };
    assert.equal(placeSign(anchor, ink, [low], sizes, 600).nameWidth, 200, "a mark under the name's own row does not cut it");
    const near = { left: 150, top: 255, right: 170, bottom: 270 };
    const moved = placeSign(anchor, ink, [near], sizes, 380);
    assert.deepEqual([moved.number, moved.name, moved.right], [178, 200, 380], "past the mark there is more room");
    const over = { left: 105, top: 255, right: 395, bottom: 270 };
    const lifted = placeSign(anchor, ink, [over], sizes, 600);
    assert.deepEqual([lifted.number, lifted.name, lifted.right, lifted.top], [112, 134, 334, 219], "with none beside the number both stand over the mark");
    const next = { ...over, left: 130, right: 590 };
    assert.deepEqual([placeSign({ ...anchor, limit: 130 }, ink, [next], sizes, 700).name, placeSign({ ...anchor, limit: 130 }, ink, [next], sizes, 600).name], [598, null], "past a mark that only the name would lie on, or not at all");
});

test("a touch target is 44 at least, centred on its word", () => {
    assert.deepEqual(targetOver(112, 14, 264, 44), { left: 97, right: 141, top: 242, bottom: 286 });
    assert.deepEqual(targetOver(100, 60, 264, 44), { left: 100, right: 160, top: 242, bottom: 286 });
});

test("a number and the letter right after it share the room between them", () => {
    const targets = [
        { rect: targetOver(134, 10, 264, 44), system: 0 },
        { rect: targetOver(112, 14, 264, 44), system: 0 },
    ];
    splitTargets(targets);
    assert.equal(targets[1].rect.right, targets[0].rect.left);
    assert.equal(targets[1].rect.right, (119 + 139) / 2);
});

test("targets on different systems keep their room", () => {
    const targets = [{ rect: targetOver(112, 14, 264, 44), system: 0 }, { rect: targetOver(120, 14, 264, 44), system: 1 }];
    splitTargets(targets);
    assert.equal(targets[0].rect.right, 141);
    assert.equal(targets[1].rect.left, 105);
});

test("a boundary may stand at a bar's barlines and at its notes between them", () => {
    assert.deepEqual(boundaryStops({ tick: 1920, end: 3840 }, [1920, 2400, 2400, 2880, 3840, 4000]), [1920, 2400, 2880, 3840]);
});

test("the nearest stop takes the tap, the earlier of two as near", () => {
    assert.equal(nearestStop([1920, 2400, 2880], 2500), 2400);
    assert.equal(nearestStop([1920, 2400], 2160), 1920);
    assert.equal(nearestStop([], 5), undefined);
});

// Andrei's answer of 22.12 (brief 4.3.11): the musician closes the last phrase with a boundary at the piece's end, so
// the tool offers the last barline: past the last note a tap lands there.
test("in the piece's last bar a tap past the last note lands at the piece's end", () => {
    const last = { left: 100, right: 200, top: 0, bottom: 50, tick: 960, end: 1440 };
    const notes = [{ tick: 960, x: 110 }, { tick: 1200, x: 150 }];
    assert.equal(stopIn(last, notes, 190), 1440);
    assert.equal(stopIn(last, notes, 160), 1200);
    assert.equal(stopIn(last, notes, 104), 960);
    // A bar of rests is crossed evenly, so its right half is the end's.
    assert.equal(stopIn(last, [], 180), 1440);
    // While the page does not know where the piece ends, the last bar has no right stop.
    assert.equal(stopIn({ ...last, end: Infinity }, notes, 190), 1200);
});

test("a tap of the boundary tool sets a boundary, and takes away the one that stands there", () => {
    assert.deepEqual(boundaryTap([1920, 3840], 2880), { set: 2880 });
    assert.deepEqual(boundaryTap([1920, 3840], 3840), { remove: 3840 });
});

test("no boundary at the piece's start: the first phrase starts there", () => {
    assert.equal(boundaryTap([1920], 0), null);
});

test("«Разделить здесь» divides at the cursor's note or the next one, and only where two phrases come of one (#1446)", () => {
    const phrases = [{ number: 1, tick: 0, end: 2880, label: "" }, { number: 2, tick: 3840, end: 5760, label: "" }];
    const onsets = [0, 480, 1680, 1920, 2400, 2880, 3360, 3840];
    const at = (tick) => divideStop(phrases, (end) => onsets.filter((onset) => onset < end), tick);
    assert.equal(at(1920), 1920, "at a note: that note opens the new phrase");
    assert.equal(at(2000), 2400, "between two: the next one");
    assert.equal(at(600), 1680, "past a bar's last note: the next bar's first, which a rest or a held note comes before");
    assert.equal(at(1440), 1680, "at such a bar's start");
    assert.equal(at(0), null, "at a phrase's first note");
    assert.equal(at(2500), null, "past a phrase's last note");
    assert.equal(at(4320), null, "a held bar at a phrase's end");
    assert.equal(at(3360), null, "in music no phrase holds");
});

const phrase = (number, tick, end, parts = []) => ({ number, tick, end, label: "", parts: parts.map((at, index) => ({ index, letter: "", tick: at, label: "" })) });
/** The boundary at `at` of the phrases, its place in the piece `end` long. */
const boundaryAt = (phrases, at, end = 15360) => phraseBoundaries(phrases, end).find((boundary) => boundary.at === at);

test("two phrases that touch share one boundary, and a part's stands between its phrase's", () => {
    const phrases = [phrase(1, 0, 3840, [0, 1920]), phrase(2, 3840, 7680)];
    assert.deepEqual(phraseBoundaries(phrases, 15360), [
        { at: 3840, before: 0, after: 7680, low: 1, high: 7679 },
        { at: 7680, before: 3840, after: null, low: 3841, high: 15360 },
        { at: 1920, before: 0, after: 3840, low: 1, high: 3839 },
    ]);
});

test("with music no phrase holds between them each phrase has its own start and end, which may come to touch the next", () => {
    const phrases = [phrase(1, 1920, 3840), phrase(2, 7680, 9600)];
    assert.deepEqual(phraseBoundaries(phrases, 15360), [
        { at: 1920, before: null, after: 3840, low: 0, high: 3839 },
        { at: 3840, before: 1920, after: null, low: 1921, high: 7680 },
        { at: 7680, before: null, after: 9600, low: 3840, high: 9599 },
        { at: 9600, before: 7680, after: null, low: 7681, high: 15360 },
    ]);
    assert.deepEqual(phraseBoundaries([], 15360), []);
});

test("a dragged boundary goes only where music-core moves it", () => {
    const touching = boundaryAt([phrase(1, 0, 1920), phrase(2, 1920, 3840)], 1920);
    assert.equal(boundaryDrop(touching, 2880), 2880);
    assert.equal(boundaryDrop(touching, 3840), null);
    assert.equal(boundaryDrop(touching, 0), null);
    assert.equal(boundaryDrop(touching, 1920), null, "where it stands already");
    assert.equal(boundaryDrop(touching, undefined), null);
    const apart = [phrase(1, 0, 1920), phrase(2, 3840, 7680)];
    assert.equal(boundaryDrop(boundaryAt(apart, 1920), 3840), 3840, "a free end comes to touch the next phrase");
    assert.equal(boundaryDrop(boundaryAt(apart, 1920), 4320), null, "and never goes over it");
    assert.equal(boundaryDrop(boundaryAt(apart, 3840), 1920), 1920);
    assert.equal(boundaryDrop(boundaryAt(apart, 7680, 7680), 9600), null, "nothing goes past the piece's end");
});

test("a dragged boundary names what it would end and start by their bars", () => {
    const bars = [1, 2, 3, 4, 5, 6, 7, 8].map((bar) => ({ at: (bar - 1) * 1920, bar, beat: 480, lead: 0 }));
    const caption = (phrases, at, to) => boundaryCaption(bars, boundaryAt(phrases, at), to, 15360);
    assert.equal(caption([phrase(1, 0, 5760), phrase(2, 5760, 15360)], 5760, 7680), "1–4 · 5–8");
    assert.equal(caption([phrase(1, 0, 2880), phrase(2, 2880, 3840)], 2880, 1920), "1. · 2.", "one bar is its number with a point (kit, «Такты числами»)");
    // No phrase holds the music on the other side: the one phrase alone.
    assert.equal(caption([phrase(1, 7680, 9600)], 9600, 11520), "5–6");
    assert.equal(caption([phrase(1, 7680, 11520)], 7680, 5760), "4–6");
    assert.equal(boundaryCaption([], boundaryAt([phrase(1, 0, 3840)], 3840), 1920, 15360), "");
});

test("a boundary dragged inside a bar names both phrases by the beat it stands at", () => {
    // «К Элизе»: a pickup of one eighth in 3/8 is bar 0 and starts on beat 3 (Andrei, 23.12: «0.3–4.2 · 4.3–8»).
    const bars = Array.from({ length: 9 }, (_, bar) => ({ at: bar === 0 ? 0 : 240 + (bar - 1) * 720, bar, beat: 240, lead: bar === 0 ? 480 : 0 }));
    const caption = (to, end) => boundaryCaption(bars, { before: 0, after: end }, to, 6000);
    assert.equal(caption(2880, 6000), "0.3–4.2 · 4.3–8");
    assert.equal(caption(2760, 6000), "0.3–4.2½ · 4.2½–8", "a sixteenth inside beat 2");
    assert.equal(caption(240 + 4 * 720, 240 + 5 * 720), "0.3–4 · 5.");
    assert.equal(caption(240, 240 + 720), "0. · 1.", "the pickup alone is its bar");
});
