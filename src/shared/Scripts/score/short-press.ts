// Whether the press just lifted was a short tap of one finger (kit «Полка», «Скрыть панели», «Жесты»): the empty paper
// answers only that (sheet-taps.ts), never a swipe, a pinch, a hold or a drag, though a browser may send a click after
// some of them, and never the stylus, which writes there (ST-01). The score's page and the lanes' (../roll) each have one.

import { token } from "../layout/tokens.js";
import { HOLD_MS, HOLD_SLOP } from "../selection/selection-gesture.js";

/** How far a finger may move and still tap, in pixels: the kit's `tap-slop`. */
export function tapSlop(): number {
    return parseFloat(token("polka-behavior-tap-slop")) || HOLD_SLOP;
}

/** What it reads of a pointer event. */
export interface PressEvent {
    isPrimary: boolean;
    pointerType: string;
    pointerId: number;
    clientX: number;
    clientY: number;
    timeStamp: number;
}

export class ShortPress {
    private from: PressEvent | null = null;
    private short = false;

    /** @param slop how far the finger may move, in pixels, at the time it is asked (`tap-slop`). */
    constructor(private readonly slop: () => number) {}

    /** Follows every pointer over `surface`, before whoever else listens there. */
    follow(surface: Document | HTMLElement): void {
        surface.addEventListener("pointerdown", (event) => this.down(event as PointerEvent), true);
        surface.addEventListener("pointermove", (event) => this.moved(event as PointerEvent), { capture: true, passive: true });
        surface.addEventListener("pointerup", (event) => this.lifted(event as PointerEvent), true);
        surface.addEventListener("pointercancel", () => this.cancelled(), true);
    }

    /** A pointer came down: a finger or a mouse begins a press, a second beside it (a pinch) makes it no tap. */
    down(event: PressEvent): void {
        if (event.isPrimary) {
            this.from = event;
        }
        this.short = event.isPrimary && event.pointerType !== "pen";
    }

    moved(event: PressEvent): void {
        this.short &&= this.another(event) || this.near(event);
    }

    lifted(event: PressEvent): void {
        this.short &&= this.another(event) || (this.near(event) && event.timeStamp - (this.from?.timeStamp ?? 0) < HOLD_MS);
    }

    /** The browser took the press for a scroll or a zoom. */
    cancelled(): void {
        this.short = false;
    }

    /** Whether the last press was a short tap of one finger. */
    wasTap(): boolean {
        return this.short;
    }

    /**
     * Whether `event` is of another pointer than the one that came down: it says nothing of this press. WebKit tells a click
     * as a finger's press and, as it lifts, a mouse's lift that never came down.
     */
    private another({ pointerId }: PressEvent): boolean {
        return this.from?.pointerId !== pointerId;
    }

    /** Whether `event` is less than the slop from where the pointer came down. */
    private near({ clientX, clientY }: PressEvent): boolean {
        const from = this.from;
        return from !== null && Math.hypot(clientX - from.clientX, clientY - from.clientY) < this.slop();
    }
}
