// «Править ноты руками» on the falling notes (canvas B-31; brief 4.10.6): the note chosen taken by a finger or the Pencil,
// sideways to another key, up and down in time, by its ends longer and shorter, always onto the step's lines. LaneEditor
// owns what the finger does to the note until music-core has changed it; which note is chosen and what was written are the
// app's, told whole. Pointers and lanes come in as numbers, so Node tests this without a page.

import type { Pointer } from "./fall-input.js";
import type { KeyLayout } from "./fall-keys.js";
import { type Lane, linesOf } from "./fall-scene.js";
import { HAND_NONE, type RollBar, RollModel, type RollNote } from "./roll-model.js";

/** A note as it was before the musician changed it; its name as the score writes it. */
export interface WrittenNote {
    pitch: number;
    onset: number;
    length: number;
    name: string;
}

/** What the app tells of the notes being changed. */
export interface LaneEdit {
    /** The step the notes are moved by, in ticks. */
    step: number;
    selected: string | null;
    /** The notes changed by hand; one added has nothing written before it, one taken out is in the lanes no more. */
    changed: { id: string; was: WrittenNote | null }[];
    /** Every key's name, by its pitch, for a note on its way to another key. */
    names: string[];
    /** What stands before the name of the note written: «написано». */
    written: string;
    /** A change asked for has not come yet: the note stays where the finger left it. */
    waits: boolean;
}

/** A note asked for: where the finger left it. */
export interface NoteAsked {
    id: string;
    pitch: number;
    onset: number;
    length: number;
}

/** The lanes under the finger as it comes down. */
export interface EditView {
    lanes: readonly Lane[];
    keys: KeyLayout;
    scale: number;
    /** The line of the sound: what is under it is not to be taken. */
    line: number;
    slop: number;
    /** What a finger needs. */
    touch: number;
}

/** Of the lane: its whole, or the end the note stops at (the upper) or starts at. */
type Part = "whole" | "end" | "start";

interface Held {
    pointer: Pointer;
    part: Part;
    note: RollNote;
    /** What was asked before and has not come yet. */
    before: RollNote | null;
    view: EditView;
    /** Which way it goes, once it has gone further than a tap. */
    way: "key" | "time" | null;
}

/** An end's touch reaches this far into its lane, but no further than a third of it: the middle stays the lane's. */
const HANDLE_INSIDE = 10;

export class LaneEditor {
    /** What the app told last; null while the notes are only played. */
    told: LaneEdit | null = null;
    private held: Held | null = null;
    /** The note as the finger has it, until the notes come changed. */
    private asked: RollNote | null = null;
    private shown: { of: RollModel; asked: RollNote; model: RollModel } | null = null;

    /** What each note changed was; null for one added. */
    was: ReadonlyMap<string, WrittenNote | null> = new Map();
    private ghosts: { bars: readonly RollBar[]; model: RollModel } | null = null;

    /** Another word of the app. The finger keeps the note chosen; once nothing `waits`, what was asked before has come or is refused, and is let go. */
    tell(told: LaneEdit | null): void {
        this.told = told;
        this.was = new Map(told?.changed.map(({ id, was }) => [id, was]));
        this.ghosts = null;
        const held = this.held?.note.id === told?.selected ? this.held : null;
        this.held = held;
        if (told?.waits === true) {
            return;
        }
        if (held === null || this.asked === held.before) {
            this.asked = null;
        }
        if (held !== null) {
            held.before = null;
        }
    }

    /** The notes changed as they were written, over the same `bars`. */
    written(bars: readonly RollBar[]): RollModel {
        if (this.ghosts?.bars !== bars) {
            const notes = [...this.was].flatMap(([id, was]): RollNote[] =>
                was === null ? [] : [{ id, name: was.name, onset: was.onset, end: was.onset + was.length, pitch: was.pitch, hand: HAND_NONE }]);
            this.ghosts = { bars, model: RollModel.of(notes, bars) };
        }
        return this.ghosts.model;
    }

    /** The notes came anew: one no longer among them is not held. */
    came(model: RollModel): void {
        if (this.held !== null && !model.has(this.held.note.id)) {
            this.held = null;
        }
        if (this.asked !== null && !model.has(this.asked.id)) {
            this.asked = null;
        }
    }

    /** The pointer that holds the note; null when none does. */
    get pointer(): number | null {
        return this.held?.pointer.id ?? null;
    }

    /** Whether the pointer that holds the note leads it already. */
    get leads(): boolean {
        return this.held !== null && this.held.way !== null;
    }

    /** The key the note held is over; null when it is not held or goes along the time. */
    get key(): number | null {
        return this.held?.way === "key" ? this.asked?.pitch ?? this.held.note.pitch : null;
    }

    /** The notes with the one held where the finger has it. */
    notes(model: RollModel): RollModel {
        const { asked } = this;
        if (asked === null) {
            return model;
        }
        if (this.shown?.of !== model || this.shown.asked !== asked) {
            this.shown = { of: model, asked, model: model.withNote(asked) };
        }
        return this.shown.model;
    }

    /** The note chosen taken by a pointer on its lane; false where the pointer is not on it. */
    down(pointer: Pointer, view: EditView): boolean {
        const { told } = this;
        if (told === null || told.selected === null || this.held !== null) {
            return false;
        }
        for (const lane of view.lanes.filter((each) => each.note.id === told.selected)) {
            const part = partAt(lane, pointer, view);
            if (part !== null) {
                this.held = { pointer, part, note: lane.note, before: this.asked?.id === lane.note.id ? this.asked : null, view, way: null };
                return true;
            }
        }
        return false;
    }

    /** The pointer that holds the note moved; `bars` have the step's lines, `end` is where the music ends. */
    move(pointer: Pointer, bars: readonly RollBar[], end: number): void {
        const { held, told } = this;
        if (held === null || told === null || held.pointer.id !== pointer.id) {
            return;
        }
        const across = pointer.x - held.pointer.x;
        const down = pointer.y - held.pointer.y;
        if (held.way === null) {
            if (Math.hypot(across, down) < held.view.slop) {
                return;
            }
            held.way = Math.abs(across) > Math.abs(down) ? "key" : "time";
        }
        const { note, view } = held;
        const now = held.way === "key" ? { ...note, pitch: view.keys.nearest(view.keys.centre(note.pitch) + across) }
            : inTime(note, held.part, -down / view.scale, { bars, end, step: told.step });
        const name = now.pitch === note.pitch ? note.name : told.names[now.pitch] ?? "";
        this.asked = same(now, note) ? held.before : { ...now, name };
    }

    /** A second finger came before the first led the note: the first one's pointer, given back for the two to be a pinch; null once it leads. */
    giveBack(): Pointer | null {
        const { held } = this;
        if (held === null || held.way !== null) {
            return null;
        }
        this.held = null;
        return held.pointer;
    }

    /** The pointer lifted: the note asked for, which stays shown until the notes come; null when it is where it was or the system took the pointer. */
    up(cancelled: boolean): NoteAsked | null {
        const before = this.held?.before ?? null;
        this.held = null;
        if (cancelled) {
            this.asked = before;
        }
        const { asked } = this;
        return asked === null || asked === before ? null : { id: asked.id, pitch: asked.pitch, onset: asked.onset, length: asked.end - asked.onset };
    }
}

/** Which part of the lane a point is on; its ends' touch lies outside it, as their circles do. */
function partAt(lane: Lane, { x, y }: Pointer, { line, touch }: EditView): Part | null {
    if (y >= line || Math.abs(x - lane.left - lane.width / 2) > Math.max(touch, lane.width) / 2) {
        return null;
    }
    const inside = Math.min(HANDLE_INSIDE, (lane.bottom - lane.top) / 3);
    const outside = touch - inside;
    if (y < lane.top + inside) {
        return y >= lane.top - outside ? "end" : null;
    }
    if (y > lane.bottom - inside) {
        return y <= lane.bottom + outside ? "start" : null;
    }
    return "whole";
}

/** The note moved, or one end of it, by `ticks`: onto the nearest line of the step or back where it was, inside the music, never shorter than a step or than it was. */
function inTime(note: RollNote, part: Part, ticks: number, place: { bars: readonly RollBar[]; end: number; step: number }): RollNote {
    const length = note.end - note.onset;
    const shortest = Math.min(place.step, length);
    const on = (at: number, was: number, from: number, to: number): number => {
        const inside = Math.min(Math.max(at, from), to);
        return stepNear(inside, was, place.bars, place.step, from, to);
    };
    switch (part) {
        case "end":
            return { ...note, end: on(note.end + ticks, note.end, note.onset + shortest, Math.max(place.end, note.end)) };
        case "start":
            return { ...note, onset: on(note.onset + ticks, note.onset, 0, note.end - shortest) };
        case "whole": {
            const onset = on(note.onset + ticks, note.onset, 0, Math.max(place.end - length, note.onset));
            return { ...note, onset, end: onset + length };
        }
    }
}

/** The step's line nearest to `at` from `from` to `to`, or `was`, whichever is nearer: a note between the lines can be put back. */
export function stepNear(at: number, was: number, bars: readonly RollBar[], step: number, from = 0, to = Infinity): number {
    const places = bars.filter((bar) => bar.end >= at - step && bar.onset <= at + step).flatMap((bar) => [bar.onset, ...linesOf(bar, step), bar.end]);
    return places.filter((place) => place >= from && place <= to).reduce((near, place) => Math.abs(place - at) < Math.abs(near - at) ? place : near, was);
}

function same(one: RollNote, other: RollNote): boolean {
    return one.pitch === other.pitch && one.onset === other.onset && one.end === other.end;
}
