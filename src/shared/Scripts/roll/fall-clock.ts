// Where the falling notes are in time (brief 4.4.9): the player says its place about thirty times a second, and the lanes
// must move at every frame between. SoundClock goes on from the last place at the pace of the last two, and a small
// difference to the next one is taken up over a moment, so the lanes never jump or run back while the sound goes on. Where
// the sound repeats a stretch the clock goes round it, always forward. Pure; the times are the caller's, so Node tests it.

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

export class SoundClock {
    private last: Heard = { tick: 0, playing: false, at: 0 };
    /** When the last word came, on the page's clock. */
    private came = 0;
    /** Ticks in a ms. */
    private pace = 0;
    /** How far the place shown was from the player's as the last word came. */
    private drift = 0;
    private span: Span = { start: 0, end: 0 };

    get playing(): boolean {
        return this.last.playing;
    }

    /** The stretch that sounds round and round. */
    repeat(span: Span): void {
        this.span = span;
        this.drift = 0;
    }

    /** The player's word, which came at `now` on the page's clock. */
    hear(word: Heard, now: number): void {
        const shown = this.at(now);
        const on = word.playing && this.last.playing;
        const moved = word.tick - this.last.tick;
        const took = word.at - this.last.at;
        if (!on) {
            this.pace = 0;
        } else if (moved > 0 && took > 0) {
            // A lap's end and a word that repeats the last place say nothing of the pace.
            this.pace = moved / took;
        }
        const apart = this.apart(shown, word.tick);
        this.drift = on && Math.abs(apart) < JUMP_TICKS ? apart : 0;
        this.last = word;
        this.came = now;
    }

    /** The tick at the line at `now`. */
    at(now: number): number {
        if (!this.last.playing) {
            return this.last.tick;
        }
        const since = Math.max(0, now - this.came);
        return this.wrap(this.last.tick + this.pace * Math.min(since, ALONE_MS) + this.drift * Math.exp(-since / SETTLE_MS));
    }

    private wrap(tick: number): number {
        const length = this.span.end - this.span.start;
        if (length <= 0) {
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
