// The rhythm of two hands as one running strip (canvas IN-10; Scripts/roll/roll-rhythm.ts, rhythm-layout.ts): where its bars and
// strokes are for the moment at the line, what has sounded before it, and what a finger does on it. Run in Node on the compiled output over the fake page's recording canvas:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import test from "node:test";
import { fakePage } from "./roll-fake-dom.mjs";

const page = fakePage({ width: 1000, height: 200 });
const { RollRhythm } = await import("../../src/shared/wwwroot/js/roll/roll-rhythm.js");
const { rhythmScene } = await import("../../src/shared/wwwroot/js/roll/rhythm-layout.js");
const { RhythmPast } = await import("../../src/shared/wwwroot/js/roll/rhythm-past.js");
const { courseOf } = await import("../../src/shared/wwwroot/js/roll/fall-scene.js");
const { SoundLine } = await import("../../src/shared/wwwroot/js/roll/sound-line.js");
const { RollModel } = await import("../../src/shared/wwwroot/js/roll/roll-model.js");

const bars = [1, 2, 3, 4].map((number) => ({ number, onset: (number - 1) * 1920, end: number * 1920 }));
const DATA = {
    bars,
    right: [{ onset: 0, end: 480 }, { onset: 1920, end: 2880 }, { onset: 5760, end: 9000 }], left: [{ onset: 0, end: 960 }],
};
const PLACE = { start: 0, end: 7680 };

test("time goes to the left past the line, and after the place its start comes again", () => {
    const view = { tick: 1920, line: 240, scale: 0.1, width: 1000 };
    const scene = rhythmScene(DATA, { span: PLACE, once: false, from: 0, laps: 0 }, view);
    assert.deepEqual(scene.bars.map(({ x, number }) => [x, number]), [[48, 1], [240, 2], [432, 3], [624, 4], [816, 1]]);
    assert.deepEqual(scene.right.map(({ start, left, right }) => [start, left, right]),
        [[0, 48, 96], [1920, 240, 336], [5760, 624, 816], [7680, 816, 864]], "a stroke held past the place is cut at its end");
    assert.deepEqual(rhythmScene(DATA, { span: PLACE, once: true, from: 0, laps: 0 }, view).bars.length, 4, "once it does not come again");
});

test("taken away and shown again at the place's start, the strip has nothing left of the line", () => {
    const { strip, sound, canvas } = opened();
    const drawn = (tick) => {
        sound.hear({ tick, playing: false, at: 0 });
        canvas.log.length = 0;
        strip.wake();
        page.frame();
        return canvas.log.filter((each) => /^fillText "\d/.test(each)).map((each) => each.split(" ")[1]);
    };
    strip.show(DATA);
    drawn(7600);
    assert.equal(drawn(0)[0], '"3"', "the end of the time before");
    strip.show(null);
    strip.show(DATA);
    assert.equal(drawn(0)[0], '"1"');
});

/** The bars up to the line, by their place and number, as the sound of `place` stands at one tick after another. */
function followed(place) {
    const past = new RhythmPast();
    return (tick, once = false) => {
        const scene = rhythmScene(DATA, past.follow(courseOf(place, tick, PLACE, once), tick), { tick, line: 240, scale: 0.05, width: 1000 });
        return [scene.bars.filter(({ x }) => x < 240.5).map(({ x, number }) => [Math.round(x), number]), scene];
    };
}

test("as the place begins again, what has sounded goes on past the line and is not cut off there", () => {
    const at = followed({ start: 1920, end: 5760 });
    assert.deepEqual(at(1920)[0], [[240, 2]], "before its first sound nothing stands (IN-10)");
    assert.deepEqual(at(4000)[0], [[136, 2], [232, 3]]);
    assert.deepEqual(at(5740)[0], [[49, 2], [145, 3]]);
    const [again, { bars: seen }] = at(1920);
    assert.deepEqual(again, [[48, 2], [144, 3], [240, 2]], "one picture as it begins again");
    assert.equal(seen.length, 10, "and on to the right, time after time");
    const [turned, { bars: shown }] = at(1930, true);
    assert.deepEqual(turned, [[48, 2], [144, 3], [240, 2]], "the repeat turned off, what has sounded stays");
    assert.deepEqual(shown.map(({ number }) => number), [2, 3, 2, 3], "and the place that sounds is there to its end");
    assert.deepEqual(at(3000)[0].at(-1), [186, 2], "sent elsewhere, it is no new time round");
});

test("the bars played into a place from go on past the line as it begins, and before its first time round after that", () => {
    for (const once of [false, true]) {
        const [at, led] = [followed({ start: 3840, end: 5760 }), [[48, 1], [144, 2], [240, 3]]];
        assert.deepEqual(at(3839, once)[0], led);
        assert.deepEqual(at(3840, once)[0], led, "nothing goes as the line comes to the place");
        at(4700, once);
        assert.deepEqual(at(5740, once)[0], [[-47, 1], [49, 2], [145, 3]]);
        assert.deepEqual(at(3840, once)[0], once ? led : [[-48, 1], [48, 2], [144, 3], [240, 3]], once ? "played once, it is back at its start" : "nor as it begins again");
    }
});

test("the strip's scale counts the bars of the place, not longer ones that led into it", () => {
    const { strip, sound } = opened();
    sound.take({ start: 1920, end: 5760 }, false, 1920);
    strip.show(DATA);
    const { scale } = strip;
    strip.show({ ...DATA, bars: [{ number: 1, onset: -1920, end: 1920 }, ...bars.slice(1)] });
    assert.equal(strip.scale, scale);
});

/** The strip over the place at its start, standing; what it told, and its canvas to press. */
function opened() {
    globalThis.matchMedia = () => ({ matches: true });
    page.host.replaceChildren();
    const told = [];
    const sound = new SoundLine((message) => told.push(["drag", message.phase, message.tick]), () => RollModel.of([], []));
    const strip = new RollRhythm(page.host, {
        seek: (tick) => told.push(["seek", tick]), paper: () => told.push(["paper"]), zoom: ({ bars: shown }) => told.push(["zoom", shown]),
    }, sound);
    const [canvas] = page.host.children;
    sound.take(PLACE, false, 0);
    sound.hear({ tick: 0, playing: false, at: 0 });
    const send = (type, clientX, clientY, pointerId = 1) =>
        canvas.dispatch(type, { pointerId, clientX, clientY, pointerType: "touch", isPrimary: pointerId === 1, timeStamp: page.now });
    return { strip, sound, canvas, told, send };
}

test("the strip draws the right hand in ink, the left in brass, one red line that stands still, and the hands' names", () => {
    const { strip, sound, canvas, told } = opened();
    assert.equal(canvas.hidden, true, "nothing shown before a rhythm is given");
    strip.show(DATA, { strip: "ритм двух рук", right: "правая", left: "левая" });
    assert.equal(canvas.getAttribute("aria-label"), "ритм двух рук");
    assert.deepEqual(told, [["zoom", 5]]);
    const line = () => canvas.log.filter((each, at) => canvas.log[at - 1] === 'fillStyle="#d2381c"');
    assert.deepEqual(line(), ["fillRect 238.5 28 3 164"]);
    assert.ok(canvas.log.includes('fillStyle="#b5832a"'), "the left hand in brass");
    assert.ok(canvas.log.some((each) => each.startsWith('fillText "правая"')));
    canvas.log.length = 0;
    page.frame();
    assert.deepEqual(canvas.log, [], "standing, nothing is drawn again");
    sound.hear({ tick: 480, playing: true, at: 0 });
    strip.wake();
    page.frame();
    assert.deepEqual(line(), ["fillRect 238.5 28 3 164"], "the strokes go, the line does not");
    strip.show(null);
    assert.deepEqual([canvas.hidden, strip.shown], [true, false]);
});

test("a tap on a hand's name is the empty paper's, though strokes that have sounded lie under it, and another place lets go of a finger", () => {
    const { strip, sound, told, send } = opened();
    strip.show(DATA, { strip: "", right: "правая", left: "левая" });
    sound.hear({ tick: 1920 + 1200, playing: false, at: 0 });
    told.length = 0;
    send("pointerdown", 20, 66);
    send("pointerup", 20, 66);
    assert.deepEqual(told, [["paper"]]);
    told.length = 0;
    send("pointerdown", 600, 60);
    send("pointermove", 590, 60);
    send("pointermove", 500, 60);
    sound.take({ start: 1920, end: 3840 }, false, 1920);
    assert.deepEqual(told.at(-1), ["drag", "release", undefined]);
    const before = told.length;
    send("pointermove", 400, 60);
    assert.equal(told.length, before, "it leads nothing more");
});

test("while the cursor is scrolled out of sight the strip stands at the line on the screen, its own line grey till the sound goes on or is led", () => {
    const { strip, sound, canvas, told, send } = opened();
    strip.show(DATA);
    const drawn = () => {
        canvas.log.length = 0;
        strip.wake();
        page.frame();
        return [sound.tick(), canvas.log.includes('fillStyle="#d2381c"')];
    };
    sound.look(960);
    assert.deepEqual(drawn(), [960, false]);
    sound.hear({ tick: 480, playing: true, at: 0 });
    assert.equal(drawn()[1], true, "the music plays from the cursor");
    sound.hear({ tick: 480, playing: false, at: 0 });
    sound.look(null);
    assert.deepEqual(drawn(), [480, true], "the cursor in sight again");
    sound.look(960);
    told.length = 0;
    send("pointerdown", 600, 60);
    assert.deepEqual(drawn(), [960, false], "taken, not led yet");
    send("pointermove", 590, 60);
    send("pointermove", 590 - 240 * strip.scale, 60);
    assert.deepEqual(drawn(), [1200, true]);
    assert.deepEqual(told.at(-1), ["drag", "move", 1200], "led from what the lanes show");
});

test("a finger leads the strip to the left forward and to the right back, and it stays where it is let go", () => {
    const { strip, told, send } = opened();
    strip.show(DATA);
    told.length = 0;
    send("pointerdown", 600, 60);
    send("pointermove", 591, 60);
    assert.deepEqual(told, [], "a tremble leads nothing");
    send("pointermove", 590, 60);
    send("pointermove", 590 - 480 * strip.scale, 60);
    page.frame();
    send("pointermove", 590 - 240 * strip.scale, 60);
    page.frame();
    send("pointerup", 590 - 240 * strip.scale, 60);
    assert.deepEqual(told, [["drag", "grab", undefined], ["drag", "move", 480], ["drag", "move", 240], ["drag", "release", undefined]]);
});

test("a tap on a stroke goes to its start, one beside them all is the empty paper's, and two fingers show more bars", () => {
    const { strip, told, send } = opened();
    strip.show(DATA);
    told.length = 0;
    const tap = (x, y) => {
        send("pointerdown", x, y);
        send("pointerup", x, y);
    };
    tap(240 + 2400 * strip.scale, 66);
    tap(240 + 2400 * strip.scale, 144);
    assert.deepEqual(told, [["seek", 1920], ["paper"]]);
    told.length = 0;
    send("pointerdown", 400, 60);
    send("pointerdown", 800, 60, 2);
    send("pointermove", 600, 60, 2);
    send("pointerup", 600, 60, 2);
    send("pointerup", 400, 60);
    assert.deepEqual(told, [["zoom", 8]]);
    strip.closed();
    strip.show(null);
    strip.show(DATA);
    assert.deepEqual(told.at(-1), ["zoom", 5], "the next opening begins anew");
});
