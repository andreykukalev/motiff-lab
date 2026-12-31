// The sound's place between the player's words (Scripts/roll/fall-clock.ts), run in Node on the compiled module:
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { test } from "node:test";

import { SoundClock } from "../../src/shared/wwwroot/js/roll/fall-clock.js";

/** A player at one tick a ms that tells its place every 33 ms, each word `late` ms on its way. */
function playing(clock, { from = 0, until, late = () => 0, span }) {
    const seen = [];
    let word = 0;
    for (let now = 0; now <= until; now += 8) {
        while (word * 33 + late(word) <= now) {
            const at = word * 33;
            const length = span ? span.end - span.start : Infinity;
            clock.hear({ tick: span ? span.start + ((from + at - span.start) % length) : from + at, playing: true, at }, now);
            word++;
        }
        seen.push({ now, tick: clock.at(now) });
    }
    return seen;
}

test("between two words the place goes on at the player's pace", () => {
    const seen = playing(new SoundClock(), { until: 1000 });
    for (const { now, tick } of seen.filter((each) => each.now > 300)) {
        assert.ok(Math.abs(tick - now) < 16, `${tick} at ${now}`);
    }
});

test("words that come late now and then never make it jump or run back", () => {
    const seen = playing(new SoundClock(), { until: 2000, late: (word) => (word * 7) % 25 });
    for (let i = 20; i < seen.length; i++) {
        const step = seen[i].tick - seen[i - 1].tick;
        assert.ok(step > 0 && step < 24, `${step} ticks in 8 ms at ${seen[i].now}`);
    }
});

test("the end of the place goes over into its start without a stop or a step back through it", () => {
    const span = { start: 1000, end: 1500 };
    const clock = new SoundClock();
    clock.keepTo(span, false);
    const seen = playing(clock, { from: 1000, until: 2600, span });
    for (let i = 20; i < seen.length; i++) {
        const forward = (seen[i].tick - seen[i - 1].tick + 500) % 500;
        assert.ok(forward > 0 && forward < 40, `${forward} at ${seen[i].now}`);
        assert.ok(seen[i].tick >= span.start && seen[i].tick < span.end);
    }
});

test("paused it stands where the player said, and a place chosen shows at once", () => {
    const clock = new SoundClock();
    clock.hear({ tick: 480, playing: false, at: 0 }, 0);
    assert.equal(clock.at(5000), 480);
    clock.hear({ tick: 480, playing: true, at: 5000 }, 5000);
    clock.hear({ tick: 513, playing: true, at: 5033 }, 5033);
    clock.hear({ tick: 1920, playing: true, at: 5066 }, 5066);
    assert.equal(clock.at(5066), 1920, "no gliding over the music between");
    assert.ok(clock.at(5082) < 1960 && clock.at(5082) >= 1920, "and the jump is not taken for the pace");
    clock.hear({ tick: 1953, playing: true, at: 5099 }, 5099);
    assert.ok(Math.abs(clock.at(5115) - 1969) < 8);
});

test("Play told as two words at once does not throw the lanes ahead", () => {
    const clock = new SoundClock();
    clock.hear({ tick: 1000, playing: false, at: 0 }, 0);
    clock.hear({ tick: 1000, playing: true, at: 100 }, 100);
    clock.hear({ tick: 1012, playing: true, at: 100.05 }, 100);
    for (const now of [108, 116, 132]) {
        assert.ok(clock.at(now) >= 1000 && clock.at(now) < 1050, `${clock.at(now)} at ${now}`);
    }
    clock.hear({ tick: 1045, playing: true, at: 133 }, 133);
    assert.ok(Math.abs(clock.at(149) - 1061) < 40, "and takes the small lag up over a moment");
});

test("a sound outside the place is where the cursor in the notes is, and goes on straight as it plays (E-fall-1)", () => {
    const clock = new SoundClock();
    clock.keepTo({ start: 1920, end: 3840 }, false);
    for (const playing of [false, true]) {
        for (const tick of [480, 3840, 5000]) {
            clock.hear({ tick, playing, at: 0 }, 0);
            assert.equal(clock.at(16), tick, `${tick}, playing: ${playing}`);
        }
    }
    for (const from of [480, 5000]) {
        const seen = playing(clock, { from, until: 1000 });
        for (const { now, tick } of seen.filter((each) => each.now > 300)) {
            assert.ok(Math.abs(tick - from - now) < 16, `${tick} at ${now}`);
        }
    }
});

test("a player gone silent does not let the notes run on", () => {
    const clock = new SoundClock();
    clock.hear({ tick: 0, playing: true, at: 0 }, 0);
    clock.hear({ tick: 33, playing: true, at: 33 }, 33);
    assert.ok(clock.at(5000) <= 33 + 250);
});

test("the lanes a little behind as the sound comes into the place come to its start, not to its end", () => {
    const clock = new SoundClock();
    clock.keepTo({ start: 1920, end: 3840 }, false);
    [1860, 1875, 1890].forEach((tick, word) => clock.hear({ tick, playing: true, at: word * 33 }, word * 33));
    clock.hear({ tick: 1924, playing: true, at: 99 }, 80);
    assert.ok(clock.at(80) < 1930, String(clock.at(80)));
});

test("a place that sounds once is never passed between two words, but the sound already past it goes on (E-large-9)", () => {
    const clock = new SoundClock();
    clock.keepTo({ start: 0, end: 1000 }, true);
    playing(clock, { until: 990 });
    assert.ok(clock.at(996) > 960);
    assert.equal(clock.at(1030), 1000);
    clock.hear({ tick: 1100, playing: true, at: 1100 }, 1100);
    clock.hear({ tick: 1133, playing: true, at: 1133 }, 1133);
    assert.ok(clock.at(1149) > clock.at(1141) && clock.at(1141) > 1000);
});

test("other notes in place of those that play: the place told with their stretch is shown at once, at the old pace (E-draft-compare-5)", () => {
    const clock = new SoundClock();
    clock.keepTo({ start: 0, end: 21600 }, false);
    [12240, 12256, 12272].forEach((tick, word) => clock.hear({ tick, playing: true, at: word * 33 }, word * 33));
    clock.keepTo({ start: 0, end: 10800 }, false);
    clock.hear({ tick: 1737, playing: true, at: 80 }, 80);
    assert.equal(clock.at(80), 1737);
    assert.ok(clock.at(113) > 1750 && clock.at(113) < 1756, String(clock.at(113)));
});
