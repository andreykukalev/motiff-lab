// Whether the press just lifted was a short tap of one finger (kit «Полка», «Скрыть панели», «Жесты»): the empty paper
// answers only that (sheet-taps.ts), never a swipe, a pinch, a hold or a drag, though a browser may send a click after
// some of them. Where the stylus writes its tap acts on nothing (page-taps.ts). The score's page and the lanes' (../roll) each have one.

import { token } from "../layout/tokens.js";
import { HOLD_MS, HOLD_SLOP } from "../selection/selection-gesture.js";

/** How far a finger or the stylus may move and still tap, in pixels: `drag-start` (tools/polka/kit-measures.json). */
export function tapSlop(): number {
    return parseFloat(token("polka-measure-drag-start")) || HOLD_SLOP;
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
    /** A finger or the stylus lifted, and what it did was no short tap: a click may still come of it (`lateClick`). */
    private late = false;
    /** The pointers on the surface now. */
    private readonly held = new Set<number>();

    /** @param slop how far the finger may move, in pixels, at the time it is asked (`tapSlop`). */
    constructor(private readonly slop: () => number) {}

    /** Follows every pointer over `surface`, before whoever else listens there. */
    follow(surface: Document | HTMLElement): void {
        surface.addEventListener("pointerdown", (event) => this.down(event as PointerEvent), true);
        surface.addEventListener("pointermove", (event) => this.moved(event as PointerEvent), { capture: true, passive: true });
        surface.addEventListener("pointerup", (event) => this.lifted(event as PointerEvent), true);
        surface.addEventListener("pointercancel", (event) => this.cancelled(event as PointerEvent), true);
    }

    /** A pointer came down: it begins a press, a second beside it (a pinch) makes it no tap. */
    down(event: PressEvent): void {
        if (event.isPrimary) {
            this.from = event;
        }
        this.short = event.isPrimary;
        this.late = false;
        this.held.add(event.pointerId);
    }

    moved(event: PressEvent): void {
        this.short &&= this.near(event) || !this.held.has(event.pointerId);
    }

    /**
     * A pointer lifted; one that never came down says nothing of the press: WebKit tells a click as a finger's press and, as
     * it lifts, a mouse's lift alone.
     */
    lifted(event: PressEvent): void {
        if (this.held.delete(event.pointerId)) {
            this.short &&= this.near(event) && event.timeStamp - (this.from?.timeStamp ?? 0) < HOLD_MS;
            this.late = !this.short && event.pointerType !== "mouse";
        }
    }

    /** The browser took the press for a scroll or a zoom. */
    cancelled({ pointerId }: PressEvent): void {
        this.held.delete(pointerId);
        this.short = false;
        this.late = false;
    }

    /** Whether the last press was a short tap of one finger. */
    wasTap(): boolean {
        return this.short;
    }

    /** When the last press came down, on the clock of its events; undefined before any. */
    get pressedAt(): number | undefined {
        return this.from?.timeStamp;
    }

    /** Whether a pointer is on the surface now. */
    get holding(): boolean {
        return this.held.size > 0;
    }

    /** The app, which knows how the finger went, takes the press for a tap. */
    forgive(): void {
        this.short = true;
    }

    /** Whether the click that came now is of a finger or the stylus that slipped or was held; asked once, it forgets it. */
    lateClick(): boolean {
        const late = this.late;
        this.late = false;
        return late;
    }

    /** Whether `event` is the press's own pointer less than the slop from where it came down. */
    private near({ pointerId, clientX, clientY }: PressEvent): boolean {
        const from = this.from;
        return from !== null && from.pointerId === pointerId && Math.hypot(clientX - from.clientX, clientY - from.clientY) < this.slop();
    }
}
