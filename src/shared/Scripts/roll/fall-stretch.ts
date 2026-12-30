// The stretch that falls (brief 4.4.9): a place, round and round or `once`, or the piece where none is chosen. FallStretch is the one owner
// of which it is, of what falls with the sound inside and outside it, and of the notes the keys are to hold. Pure; the times
// are the caller's.

import type { Span } from "../playback/playback-model.js";
import { type Course, courseOf, isPast } from "./fall-scene.js";
import type { Place } from "./fall-zoom.js";
import type { RollModel } from "./roll-model.js";

/** By when the player has told where the sound stands after another stretch was chosen, in ms: until then its place is the one before. */
export const TOLD_MS = 150;

/** The lowest and the highest pitch of notes; middle C where there are none. */
function ends(notes: readonly { pitch: number }[]): [number, number] {
    const pitches = notes.map((note) => note.pitch);
    return pitches.length > 0 ? [Math.min(...pitches), Math.max(...pitches)] : [60, 60];
}

export class FallStretch {
    span: Span | null = null;
    private once = false;
    /** Where the place chosen begins: the bar that sounds before it is no part of it («+1 перед местом»). */
    private from = 0;
    /** When the stretch came. */
    private came = 0;
    /** The keys are to hold the whole piece's notes, the sound being outside the place. */
    private wide = false;

    constructor(private readonly model: () => RollModel) {}

    /** Another stretch, or none, chosen at `now`. */
    take(span: Span | null, once: boolean, from: number, now: number): void {
        this.span = span;
        this.once = once;
        this.from = from;
        this.came = now;
        this.wide = false;
    }

    /** Whether the place chosen holds a note's start. */
    holds(tick: number): boolean {
        return this.span !== null && tick >= this.from && tick < this.span.end;
    }

    /** The sound stands at `tick` at `now`: whether other keys are to be shown for it, outside the place the piece's (E-fall-19). */
    widens(tick: number, now: number): boolean {
        const { span, wide } = this;
        if (span !== null && now - this.came >= TOLD_MS) {
            this.wide = tick < span.start || isPast(span, tick, this.once);
        }
        return this.wide !== wide;
    }

    /** The place in the notes, for the zoom; the pitches of those that fall. */
    place(): Place | null {
        const { span } = this;
        if (span === null || span.end <= span.start) {
            return null;
        }
        const model = this.model();
        const inside = model.inRange(span.start, span.end).map((index) => model.notes[index]).filter((note) => note.onset >= span.start);
        const [ownLowest, ownHighest] = ends(inside);
        const [lowest, highest] = this.wide ? ends(model.notes) : [ownLowest, ownHighest];
        const bars = model.bars.filter((bar) => bar.end > span.start && bar.onset < span.end);
        return {
            span,
            barTicks: Math.max(1, ...bars.map((bar) => bar.end - bar.onset)),
            lowest,
            highest,
            ownLowest,
            ownHighest,
            whole: this.isPiece(span),
        };
    }

    /** What falls with the sound at `tick`; none with no stretch. */
    course(tick: number): Course | null {
        const { span, once } = this;
        return span && courseOf(span, tick, this.piece() ?? span, once);
    }

    /** From the piece's first bar to its last one's end; null before its notes have come. */
    private piece(): Span | null {
        const { bars } = this.model();
        return bars.length === 0 ? null : { start: bars[0].onset, end: bars[bars.length - 1].end };
    }

    /** Whether the stretch is the whole piece, falling once: no place is chosen. */
    private isPiece(span: Span): boolean {
        const piece = this.piece();
        return this.once && (piece === null || (span.start <= piece.start && span.end >= piece.end));
    }
}
