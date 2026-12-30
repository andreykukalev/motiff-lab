// Where the falling notes are in time (brief 4.4.9): the player says its place about thirty times a second, and the lanes
// must move at every frame between. SoundClock goes on from the last place at the pace of the last words, and a small
// difference to the next one is taken up over a moment, so the lanes never jump or run back while the sound goes on. Where
// the sound repeats a stretch the clock goes round it, always forward, and one that sounds once it never passes the end of; outside the stretch it goes straight on, as the sound does. Pure; the times are the caller's, so Node tests it.

import type { Span } from "../playback/playback-model.js";

/** What the player said: its tick, whether it plays, and its own time as it said so, in ms. */
export interface Heard {
    tick: number;
    playing: boolean;
    at: number;
}

/** A difference to the player's place larger than this is a jump (a place chosen), shown at once: a semiquaver's ticks. */
const JUMP_TICKS = 120;
/** How fast a smaller difference is taken up, in ms. */
const SETTLE_MS = 150;
/** How long the clock goes on without a word from the player, in ms: a page held up must not run away from the sound. */
const ALONE_MS = 250;
/** Words closer together than this say nothing of the pace: Play is told as two at once, the old place and the new one. */
const PACE_MS = 15;

export class SoundClock {
    private last: Heard = { tick: 0, playing: false, at: 0 };
    /** When the last word came, on the page's clock. */
    private came = 0;
    /** Ticks in a ms. */
    private pace = 0;
    /** The word the pace is measured from. */
    private measured: Heard = this.last;
    /** How far the place shown was from the player's as the last word came. */
    private drift = 0;
    private span: Span = { start: 0, end: 0 };
    /** Where a stretch that sounds once ends, and the sound with it. */
    private end = Infinity;
    /** The sound has just come into the stretch, and the place shown is still on its way there. */
    private entering = false;

    get playing(): boolean {
        return this.last.playing;
    }

    /** The stretch that sounds, round and round or `once`, up to its end; none (null). */
    keepTo(span: Span | null, once: boolean): void {
        this.span = span === null || once ? { start: 0, end: 0 } : span;
        this.end = span !== null && once ? span.end : Infinity;
        this.drift = 0;
    }

    /** The player's word, which came at `now` on the page's clock. */
    hear(word: Heard, now: number): void {
        const shown = this.at(now);
        const on = word.playing && this.last.playing;
        const apart = this.holds(shown) && this.holds(word.tick) ? this.apart(shown, word.tick) : shown - word.tick;
        this.entering = !this.holds(shown);
        const near = on && Math.abs(apart) < JUMP_TICKS;
        this.drift = near ? apart : 0;
        this.measure(word, on, near);
        this.last = word;
        this.came = now;
    }

    /** The tick at the line at `now`: the cursor's in the notes, outside the stretch too (E-fall-1). */
    at(now: number): number {
        if (!this.last.playing) {
            return this.last.tick;
        }
        const since = Math.max(0, now - this.came);
        const tick = this.wrap(this.last.tick + this.pace * Math.min(since, ALONE_MS) + this.drift * Math.exp(-since / SETTLE_MS));
        return this.last.tick <= this.end ? Math.min(tick, this.end) : tick;
    }

    /** The pace from the word it is measured from to this one; a jump, a lap's end and a place said again keep the last. */
    private measure(word: Heard, on: boolean, near: boolean): void {
        const moved = word.tick - this.measured.tick;
        const took = word.at - this.measured.at;
        if (!on) {
            this.pace = 0;
        } else if (near && moved > 0) {
            if (took < PACE_MS) {
                return;
            }
            this.pace = moved / took;
        }
        this.measured = word;
    }

    /** Whether the stretch that repeats holds the tick. */
    private holds(tick: number): boolean {
        return tick >= this.span.start && tick < this.span.end;
    }

    /** A tick past the stretch's end in its next lap; where the sound is outside the stretch, as it is. */
    private wrap(tick: number): number {
        const length = this.span.end - this.span.start;
        if (length <= 0 || !this.holds(this.last.tick) || (this.entering && tick < this.span.start)) {
            return tick;
        }
        return this.span.start + (((tick - this.span.start) % length) + length) % length;
    }

    /** How far `shown` is ahead of `heard`, the shorter way round. */
    private apart(shown: number, heard: number): number {
        const length = this.span.end - this.span.start;
        const plain = shown - heard;
        if (length <= 0 || Math.abs(plain) <= length / 2) {
            return plain;
        }
        return plain - Math.sign(plain) * length;
    }
}
