// What a finger, the Pencil or a mouse does on the falling notes (brief 4.4.9, 6.8.4 item 10): dragging the lanes leads the
// sound, down forward and up back; a tap is the view's to answer (a lane's or the paper's); two fingers spread along the time or along the keys
// change how much is in view, and moved together sideways take the keys along; a key pressed sounds while it is held, and
// a finger slid along the keyboard plays the keys it comes to. The view answers through LaneTarget; the arithmetic of the
// place and the zoom is there. Pointers come in as numbers, so Node tests this without a page.

import type { KeyRange } from "./fall-keys.js";
import { OCTAVE, whitesOf } from "./fall-keys.js";

/** A pointer on the view, in the view's own pixels. */
export interface Pointer {
    id: number;
    x: number;
    y: number;
}

export interface LaneTarget {
    /** Whether a point is on the keyboard, under the line of the sound. */
    onKeys(y: number): boolean;
    keyAt(x: number, y: number): number | undefined;
    key(pitch: number, down: boolean): void;
    /** The lanes taken by a pointer, led `down` pixels from where they were taken, and let go. */
    grab(pointer: number): void;
    lead(pointer: number, down: number): void;
    release(pointer: number): void;
    tap(x: number, y: number): void;
    /** A finger this far from where it went down leads the lanes; nearer, it is a tap. */
    readonly slop: number;
    readonly scale: number;
    readonly range: KeyRange;
    /** A white key's width. */
    readonly white: number;
    /** The pinch's new scale, or its keys: about how many octaves of them and how far moved from `from`, in white keys; and its end. */
    pinchTime(scale: number): void;
    pinchKeys(from: KeyRange, octaves: number, by: number): void;
    pinched(): void;
}

/** What hears the pointers of a view. */
export interface Hears {
    down(pointer: Pointer): void;
    move(pointer: Pointer): void;
    up(pointer: Pointer, cancelled: boolean): void;
}

/** The pointers on `surface`, each kept by it from where it came down, told in its own pixels. */
export function listen(surface: HTMLElement, hears: Hears): void {
    const at = (event: PointerEvent): Pointer => {
        const box = surface.getBoundingClientRect();
        return { id: event.pointerId, x: event.clientX - box.left, y: event.clientY - box.top };
    };
    surface.addEventListener("pointerdown", (event) => {
        surface.setPointerCapture(event.pointerId);
        hears.down(at(event));
    });
    surface.addEventListener("pointermove", (event) => hears.move(at(event)));
    surface.addEventListener("pointerup", (event) => hears.up(at(event), false));
    surface.addEventListener("pointercancel", (event) => hears.up(at(event), true));
}

/** Two fingers nearer than this are read as this far apart, so that a pinch from close together is no leap. */
const NEAREST_FINGERS = 40;

interface Pinch {
    along: "time" | "keys";
    apart: number;
    middle: number;
    scale: number;
    range: KeyRange;
    white: number;
}

export class FallInput {
    /** The pointers on the lanes, where each is now. */
    private readonly lanes = new Map<number, Pointer>();
    /** The key each pointer on the keyboard holds. */
    private readonly keys = new Map<number, number | undefined>();
    /** The one pointer that may lead or tap: where it went down, and once it leads, where that began. */
    private single: { id: number; x: number; y: number; from: number | null } | null = null;
    private pinch: Pinch | null = null;

    constructor(private readonly target: LaneTarget) {}

    /** Whether no finger is on the lanes. */
    get free(): boolean {
        return this.lanes.size === 0;
    }

    down(pointer: Pointer): void {
        if (this.target.onKeys(pointer.y)) {
            this.keys.set(pointer.id, undefined);
            this.press(pointer);
            return;
        }
        this.lanes.set(pointer.id, pointer);
        if (this.lanes.size === 1) {
            this.single = { id: pointer.id, x: pointer.x, y: pointer.y, from: null };
        } else {
            this.letGo();
            this.endPinch();
            this.pinch = this.lanes.size === 2 ? this.startPinch() : null;
        }
    }

    move(pointer: Pointer): void {
        if (this.keys.has(pointer.id)) {
            this.press(pointer);
            return;
        }
        if (!this.lanes.has(pointer.id)) {
            return;
        }
        this.lanes.set(pointer.id, pointer);
        if (this.pinch !== null) {
            this.spread(this.pinch);
        } else {
            this.lead(pointer);
        }
    }

    /** A pointer lifted; `cancelled` when the system took it, which is no tap. */
    up(pointer: Pointer, cancelled = false): void {
        if (this.keys.has(pointer.id)) {
            this.hold(pointer.id, undefined);
            this.keys.delete(pointer.id);
            return;
        }
        if (!this.lanes.delete(pointer.id)) {
            return;
        }
        const tapped = this.single?.id === pointer.id && this.single.from === null && !cancelled;
        this.letGo();
        this.endPinch();
        if (tapped) {
            this.target.tap(pointer.x, pointer.y);
        }
    }

    /** Everything held is let go: the view is going, or shows another piece. */
    cancel(): void {
        for (const id of this.keys.keys()) {
            this.hold(id, undefined);
        }
        this.keys.clear();
        this.lanes.clear();
        this.letGo();
        this.endPinch();
    }

    private lead(pointer: Pointer): void {
        const single = this.single;
        if (single === null || single.id !== pointer.id) {
            return;
        }
        if (single.from === null) {
            if (Math.hypot(pointer.x - single.x, pointer.y - single.y) < this.target.slop) {
                return;
            }
            single.from = pointer.y;
            this.target.grab(pointer.id);
        }
        this.target.lead(pointer.id, pointer.y - single.from);
    }

    private letGo(): void {
        const single = this.single;
        this.single = null;
        if (single !== null && single.from !== null) {
            this.target.release(single.id);
        }
    }

    private press(pointer: Pointer): void {
        this.hold(pointer.id, this.target.keyAt(pointer.x, pointer.y));
    }

    /** The key a pointer holds is now this one; one held by two fingers sounds until both leave it. */
    private hold(id: number, pitch: number | undefined): void {
        const before = this.keys.get(id);
        if (before === pitch) {
            return;
        }
        const held = (key: number): boolean => [...this.keys].some(([other, down]) => other !== id && down === key);
        if (before !== undefined && !held(before)) {
            this.target.key(before, false);
        }
        this.keys.set(id, pitch);
        if (pitch !== undefined && !held(pitch)) {
            this.target.key(pitch, true);
        }
    }

    private endPinch(): void {
        if (this.pinch !== null) {
            this.pinch = null;
            this.target.pinched();
        }
    }

    private startPinch(): Pinch {
        const [a, b] = [...this.lanes.values()];
        const along = Math.abs(a.y - b.y) >= Math.abs(a.x - b.x) ? "time" : "keys";
        const { scale, range, white } = this.target;
        return { along, apart: this.apart(along), middle: (a.x + b.x) / 2, scale, range, white };
    }

    private spread(pinch: Pinch): void {
        const factor = this.apart(pinch.along) / pinch.apart;
        if (pinch.along === "time") {
            this.target.pinchTime(pinch.scale * factor);
            return;
        }
        const [a, b] = [...this.lanes.values()];
        const octaves = whitesOf(pinch.range) / factor / OCTAVE;
        this.target.pinchKeys(pinch.range, octaves, Math.round((pinch.middle - (a.x + b.x) / 2) / pinch.white));
    }

    private apart(along: "time" | "keys"): number {
        const [a, b] = [...this.lanes.values()];
        return Math.max(NEAREST_FINGERS, along === "time" ? Math.abs(a.y - b.y) : Math.abs(a.x - b.x));
    }
}
