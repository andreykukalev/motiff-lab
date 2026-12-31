// The notes and bars the falling notes show: a piece packed by music-core, read into notes on the canonical timeline.
// Kept free of the DOM so Node can test it.

/** The hand that takes a note; none for MIDI, or a part without a grand staff. */
export const HAND_NONE = 0;
export const HAND_LEFT = 1;
export const HAND_RIGHT = 2;

/** Fields per note in RollPayload.notes. */
export const NOTE_FIELDS = 7;

/** Fields per bar in RollPayload.bars. */
export const BAR_FIELDS = 4;

/**
 * A piece packed into flat arrays by music-core (Playback/PianoRollData.cs). Each note is onset, duration, pitch,
 * track, voice (0 when the source has none), hand and flags; each bar is onset, duration, beat
 * length and number.
 */
export interface RollPayload {
    ids: string[];
    notes: number[];
    bars: number[];
    /** Each note's name without its octave, as the score spells it (NoteNames.cs). */
    names: string[];
}

export interface RollNote {
    id: string;
    name: string;
    onset: number;
    end: number;
    pitch: number;
    hand: number;
}

export interface RollBar {
    number: number;
    onset: number;
    end: number;
    /** The ticks of a beat of its meter. */
    beat: number;
}

export const LOWEST_KEY = 21;
export const HIGHEST_KEY = 108;

const BLACK = [false, true, false, true, false, false, true, false, true, false, true, false];

export function isBlackKey(pitch: number): boolean {
    return BLACK[((pitch % 12) + 12) % 12];
}

export class RollModel {
    /** Ordered by onset, then pitch, then id. */
    readonly notes: readonly RollNote[];
    readonly bars: readonly RollBar[];
    private readonly longest: number;

    private constructor(notes: RollNote[], bars: RollBar[]) {
        notes.sort((a, b) => a.onset - b.onset || a.pitch - b.pitch || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
        this.notes = notes;
        this.bars = bars;
        this.longest = notes.reduce((longest, note) => Math.max(longest, note.end - note.onset), 0);
    }

    static fromPayload(payload: RollPayload): RollModel {
        const notes = payload.ids.map((id, index): RollNote => {
            const at = index * NOTE_FIELDS;
            const onset = payload.notes[at];
            return { id, name: payload.names[index] ?? "", onset, end: onset + payload.notes[at + 1], pitch: payload.notes[at + 2], hand: payload.notes[at + 5] };
        });
        const bars: RollBar[] = [];
        for (let at = 0; at + BAR_FIELDS <= payload.bars.length; at += BAR_FIELDS) {
            bars.push({ onset: payload.bars[at], end: payload.bars[at] + payload.bars[at + 1], beat: payload.bars[at + 2], number: payload.bars[at + 3] });
        }
        return new RollModel(notes, bars);
    }

    /** Where the last bar ends. */
    get end(): number {
        return this.bars[this.bars.length - 1]?.end ?? 0;
    }

    /** Notes and bars of the app's own, as they fall. */
    static of(notes: readonly RollNote[], bars: readonly RollBar[]): RollModel {
        return new RollModel([...notes], [...bars]);
    }

    /** The same music with the note of `note`'s id as `note` is. */
    withNote(note: RollNote): RollModel {
        return RollModel.of(this.notes.map((each) => each.id === note.id ? note : each), this.bars);
    }

    has(id: string): boolean {
        return this.notes.some((note) => note.id === id);
    }

    /** Indexes of the notes that overlap [from, to), for drawing what is in view. */
    inRange(from: number, to: number): number[] {
        const found: number[] = [];
        for (let i = this.firstFrom(to) - 1; i >= 0 && this.notes[i].onset > from - this.longest; i--) {
            if (this.notes[i].end > from) {
                found.push(i);
            }
        }
        return found.reverse();
    }

    /** The index of the first note that starts at `tick` or after it. */
    private firstFrom(tick: number): number {
        let low = 0;
        let high = this.notes.length;
        while (low < high) {
            const middle = (low + high) >>> 1;
            if (this.notes[middle].onset < tick) {
                low = middle + 1;
            } else {
                high = middle;
            }
        }
        return low;
    }
}
