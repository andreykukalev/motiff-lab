// Selection by the place of the touch on the score (v0.6.2, #601, the selection study's section D; once the experiment
// `experimental.placeSelection`; only the iPad turns it on, in Select). The rule is selection/selection-places.ts; this layer
// takes the presses while the host says the rule is on, shows what a gesture would do and hands the result to the owner:
// an edge's grip moves its edge, with pale target ticks where it can stop; a move from inside extends the selection, the
// addition dashed; a move from outside draws a new passage (by beats, or bars) on both staves,
// the old selection dashed until it is let go; a tap selects the bar or the note head under it, a tap on
// the page's margin clears, a double tap inside zooms to the selection. Near the top or the bottom of the view the page
// scrolls by itself; a finger beside the stylus scrolls freely meanwhile. The band itself is the selection layer's
// (`showPlaced`); the edges here replace its dot handles. Since v0.6.3 (#608, the approved mockup) a new passage is drawn
// with a thin dashed rectangle from the press to the stylus, from anywhere outside the selection, the margin included, and
// selects what the rectangle covers (selection-rect.ts); the stylus never moves the page while the rule is on. What it
// shows is drawn by selection-place-draw.ts.

import type { ScoreGeometry } from "./score-geometry.js";
import type { ScoreBeats } from "./selection-beats.js";
import { barLines, keyLines } from "./selection-beats.js";
import { MUSIC_REACH, bandBoxes } from "./selection-boxes.js";
import { HOLD_MS, HOLD_SLOP, type SelectionChange, type TickRange, extendedRange, nextGestureId, staleGesture } from "../selection/selection-gesture.js";
import { barlines, tickAt } from "./selection-handles.js";
import {
    type PlaceEnd,
    type PlaceRule,
    type Tap,
    doubleTap,
    headAt,
    movedEdge,
    placeChange,
    placeEnded,
    placeHeld,
    placeMoved,
    placePress,
} from "../selection/selection-places.js";
import { type RectSystem, rectPassage } from "../selection/selection-rect.js";
import { EdgeScroll } from "./edge-scroll.js";
import { tapSlop } from "./short-press.js";
import { type PlacePress, PlaceTouches } from "./selection-place-touches.js";
import { clearOverlays, drawEdges, drawOverlays, edgeRings } from "./selection-place-draw.js";
import { type PlaceDrag, type PressHost, type PressPoint, ownTarget, pressedPlace, ringAt } from "./selection-place-press.js";

/** What the layer needs from the page. */
export interface PlaceHost extends PressHost {
    geometry(): ScoreGeometry | null;
    readonly beats: ScoreBeats;
    /** Whether the rule takes the presses now: the switch on, in Select. */
    on(): boolean;
    /** How a press of this pointer starts a selection: at once, a finger beside the stylus after the hold, or not. */
    rule(pointerType: string): PlaceRule | "none";
    /** The selection now; null for none. */
    selection(): TickRange | null;
    /** What the band shows while a gesture runs; null for the selection again. */
    show(range: TickRange | null): void;
    /** A passage chosen (an edge moved, extended, drawn, a bar), and how the selection changed; `led` by the app's own pointer (`lead`). */
    chosen(range: TickRange, how: SelectionChange, gesture: string, led: boolean): void;
    /** An edge of the place was touched, or is moved now. */
    edge?(): void;
    /** A note head tapped: the note's engraved id. */
    picked(id: string, how: SelectionChange, gesture: string): void;
    /** A tap on the page's margin took the selection away; never by the kit's gestures (`onNotes`). */
    cleared(gesture: string): void;
    /** A double tap inside the selection: zoom to it, or back. */
    zoom(): void;
    /**
     * A tap that is the page's own (the kit's `touch` rule) and brings no click, since this layer kept its touch from WebKit
     * (selection-place-touches.ts): the host acts on it as on a click at its point.
     */
    tapped?(event: Pick<PointerEvent, "target" | "clientX" | "clientY">): void;
    /** The part of the window the score shows, top to bottom in window pixels, for the autoscroll; the whole window without it. */
    view?(): { top: number; bottom: number };
    /**
     * The lines the edges stop at (v0.6.4, selection-grid.ts: every sixteenth from each bar's start, a tuplet one block);
     * without it, or while it gives none, the beats and the barlines while selecting by beats, else the barlines.
     */
    grid?(geometry: ScoreGeometry): readonly number[] | null;
    /** Whether the layer draws the selection's edges; false for the stylus' filled bars (page-colouring.ts), which has no selection. */
    readonly edges?: boolean;
}

/** The pointer of `lead`, no browser's. */
const LED_POINTER = -1;

export class PlaceLayer {
    private drag: PlaceDrag | null = null;
    /**
     * A passage let go and handed to the owner, until the owner's selection comes back (`settle`): the band shows it, and a
     * press meanwhile reads it as the selection, so an edge taken again at once is the edge where it now stands (v0.6.4).
     */
    private placed: TickRange | null = null;
    private lastTap: Tap | null = null;
    private swallowNextClick = false;
    /** The touches kept from WebKit: the stylus', and a finger's on an edge. */
    private readonly touches: PlaceTouches;
    private readonly scroll = new EdgeScroll(
        () => (this.drag !== null && this.active() ? { y: this.drag.clientY, from: this.drag.pressY } : null),
        () => this.host.view?.() ?? { top: 0, bottom: window.innerHeight },
    );

    constructor(
        private readonly root: HTMLElement,
        private readonly host: PlaceHost,
    ) {
        root.addEventListener("pointerdown", this.onDown);
        root.addEventListener("pointermove", this.onMove);
        root.addEventListener("pointerup", this.onUp);
        root.addEventListener("pointercancel", this.onCancel);
        const stylusAsFinger = (): boolean => host.rule("pen") === "touch";
        this.touches = new PlaceTouches(root, {
            stylusAsFinger, on: () => host.on(), takesStylus: () => host.on() && host.rule("pen") !== "none", own: ownTarget, onEdge: (x, y) => this.onEdge(x, y), pressed: (touch) => host.tapped?.(touch),
            fingerHolds: () => this.active() && (this.drag?.pointerType === "touch" || stylusAsFinger()),
        });
        window.addEventListener("scroll", this.onScroll, { passive: true });
    }

    /** The owner's selection arrived (or was put back): the passage let go is no longer read in its place. */
    settle(): void {
        this.placed = null;
    }

    /** The selection a press reads: the passage just let go while the owner has not answered yet, else the owner's. */
    private selection(): TickRange | null {
        return this.placed ?? this.host.selection();
    }

    /** Whether the click the browser sends now ends a gesture of this layer, and is no tap on the page. */
    swallowsClick(): boolean {
        const swallow = this.swallowNextClick;
        this.swallowNextClick = false;
        return swallow;
    }

    /**
     * Whether a press at a point of the window lands on a handle of the selection's edges, its ring (`ringAt`): there the
     * edge wins over a playhead's handle under it, so the host leaves the press to this layer; elsewhere on the edge the
     * playhead is taken first (Andrei, 2026-11-18, answer 3 on finding 1 of the 0.8 test; before, the whole edge won).
     */
    handleAt(event: PointerEvent): boolean {
        const rule = this.host.rule(event.pointerType);
        if (!this.host.on() || (rule !== "now" && rule !== "touch") || this.selection() === null) {
            return false;
        }
        return ringAt(this.root, this.host, this.point(event.clientX, event.clientY)) !== undefined;
    }

    /**
     * A press another layer took and let go where it was taken (the black playhead's line, a strip a fingertip wide, v1.11
     * E-shelf-5), or that slipped (page-touch.ts): this layer's tap at its point, as if the press had come here at `pressed`; its click is swallowed as a tap's is.
     */
    tapped(event: PlacePress, pressed = event.timeStamp): void {
        this.press(event, false, pressed);
        this.onUp(event);
    }

    /**
     * A step of the app's own pointer, the stylus on an edge's ring where it writes, whose touches the page never hears
     * (ipad-page/page-lead.ts): the edge moves as by a finger; a layer without edges is led from anywhere, and so is a new place,
     * `anew`: a tap takes the one bar. Whether it has something.
     */
    lead(step: "down" | "move" | "up" | "cancel", at: Pick<PointerEvent, "clientX" | "clientY">, anew = false): boolean {
        const event = { pointerId: LED_POINTER, pointerType: "touch", isPrimary: true, button: 0, timeStamp: performance.now(), target: this.root, ...at };
        if (step === "down") {
            this.end();
            if (!anew && this.host.edges !== false && ringAt(this.root, this.host, this.point(at.clientX, at.clientY)) === undefined) {
                return false;
            }
            this.press(event, anew);
        } else if (this.drag?.pointerId !== LED_POINTER) {
            return false;
        } else if (step === "move") {
            this.onMove(event);
        } else if (step === "up") {
            this.onUp(event);
        } else {
            this.end();
        }
        return true;
    }

    /** Where the edges' rings are now, in content pixels; none while they do not show. */
    rings(): PressPoint[] {
        return this.root.querySelector(":scope > .sel-edge:not(.plain)") === null ? [] : edgeRings(this.root, bandBoxes(this.root)).rings;
    }

    /** Whether a gesture of this layer holds the pointer now. */
    active(): boolean {
        const phase = this.drag?.gesture.phase;
        return phase === "edge" || phase === "extend" || phase === "draw" || phase === "bar";
    }

    /**
     * Draws the selection's edges over the band the selection layer drew: the band's height at its start and its end
     * (where a press takes the edge), each with the kit's bracket and, while the host shows the handles, its ring at
     * its foot (`edgeHandles`, score.css `.sel-edge`); none
     * while the rule is off, or while a new passage is drawn, and never for a host without edges (the stylus' filled bars).
     */
    decorate(): void {
        if (this.host.edges === false) {
            return;
        }
        const shown = this.host.on() && this.drag?.gesture.phase !== "draw";
        drawEdges(this.root, shown ? bandBoxes(this.root) : [], this.active() ? this.drag?.gesture.place : undefined, this.host.handles?.() !== false);
    }

    dispose(): void {
        this.root.removeEventListener("pointerdown", this.onDown);
        this.root.removeEventListener("pointermove", this.onMove);
        this.root.removeEventListener("pointerup", this.onUp);
        this.root.removeEventListener("pointercancel", this.onCancel);
        this.touches.dispose();
        window.removeEventListener("scroll", this.onScroll);
        this.end();
    }

    private point(clientX: number, clientY: number): { x: number; y: number } {
        const view = this.root.getBoundingClientRect();
        return { x: clientX - view.left + this.root.scrollLeft, y: clientY - view.top + this.root.scrollTop };
    }

    /** The lines an edge stops at: the host's grid; else the beats and the barlines while selecting by beats, else the barlines. */
    private lines(geometry: ScoreGeometry): number[] {
        const grid = this.host.grid?.(geometry) ?? null;
        if (grid !== null && grid.length > 0) {
            return [...grid];
        }
        const beats = this.host.beats.lines();
        return beats !== null ? keyLines(beats, geometry.bars) : barlines(geometry.bars);
    }

    private readonly onDown = (event: PlacePress): void => this.press(event, false);

    private press(event: PlacePress, anew: boolean, pressed = event.timeStamp): void {
        // A click that comes after this press is this press's own, never the last gesture's.
        this.swallowNextClick = false;
        if (this.drag !== null && staleGesture(this.drag, event)) {
            this.end();
        }
        const rule = anew ? "now" : this.host.rule(event.pointerType);
        const geometry = this.host.geometry();
        if (this.drag !== null || !this.host.on() || rule === "none" || geometry === null || (event.pointerType === "mouse" && event.button !== 0)) {
            return;
        }
        // A playhead's handle that takes the press stops it before it gets here; one it leaves (an edge's handle over it) is a place.
        if (ownTarget(event.target)) {
            return;
        }
        const at = this.point(event.clientX, event.clientY);
        const selection = this.selection();
        const place = pressedPlace(this.root, this.host, geometry, anew ? null : selection, at, rule);
        const drag: PlaceDrag = {
            pointerId: event.pointerId, pointerType: event.pointerType, pressed, x: at.x, y: at.y, pressY: event.clientY, clientX: event.clientX, clientY: event.clientY,
            gesture: placePress(place, rule), slop: rule === "touch" ? tapSlop() : HOLD_SLOP, id: nextGestureId(), selection, pressTick: tickAt(geometry, at.x, at.y), bar: geometry.barNear(at.x, at.y), anew, preview: null, timer: 0,
        };
        if (rule === "longPress" || rule === "touch") {
            drag.timer = window.setTimeout(() => this.step(drag, placeHeld(drag.gesture)), HOLD_MS);
        }
        this.drag = drag;
    }

    private readonly onMove = (event: PlacePress): void => {
        const drag = this.drag;
        if (drag === null || event.pointerId !== drag.pointerId) {
            return;
        }
        drag.clientX = event.clientX;
        drag.clientY = event.clientY;
        const at = this.point(event.clientX, event.clientY);
        this.step(drag, placeMoved(drag.gesture, Math.hypot(at.x - drag.x, at.y - drag.y), drag.slop));
        if (this.drag === drag && this.active()) {
            this.follow(drag);
            this.scroll.follow();
        }
    };

    /** Does what a step of the gesture asks: a finger that scrolls lets go; a gesture that takes the pointer holds it. */
    private step(drag: PlaceDrag, step: ReturnType<typeof placeMoved>): void {
        if (this.drag !== drag || step === "none") {
            return;
        }
        if (step === "pass") {
            this.end();
            return;
        }
        clearTimeout(drag.timer);
        try {
            this.root.setPointerCapture(drag.pointerId);
        } catch {
            // The pointer is gone already; the gesture ends with it.
        }
        this.follow(drag);
        if (step === "edge") {
            this.host.edge?.();
        }
    }

    /** What the gesture would select with the pointer where it is now, shown on the score. */
    private follow(drag: PlaceDrag): void {
        const geometry = this.host.geometry();
        if (geometry === null) {
            return;
        }
        const at = this.point(drag.clientX, drag.clientY);
        drag.preview = this.previewAt(geometry, drag, at);
        this.host.show(drag.gesture.phase === "extend" ? null : drag.preview);
        drawOverlays(this.root, geometry, {
            selection: drag.selection, preview: drag.preview, phase: drag.gesture.phase, from: { x: drag.x, y: drag.y }, at,
            lines: () => this.lines(geometry), lineX: (bar, line) => this.host.beats.lineX(bar, line),
        });
        this.decorate();
    }

    private previewAt(geometry: ScoreGeometry, drag: PlaceDrag, at: { x: number; y: number }): TickRange | null {
        const lines = this.lines(geometry);
        const tick = tickAt(geometry, at.x, at.y);
        const selection = drag.selection;
        switch (drag.gesture.phase) {
            case "edge":
                return selection === null ? null : movedEdge(selection, drag.gesture.place === "edge-start" ? "start" : "end", drag.pressTick, tick, lines);
            case "extend":
                return selection === null ? null : extendedRange(selection, tick, lines);
            case "draw":
                return rectPassage({ x: drag.x, y: drag.y }, at, this.rectSystems(geometry, lines), MUSIC_REACH);
            case "bar":
                return this.heldBar(drag);
            default:
                return null;
        }
    }

    /** The systems as a drawn rectangle reads them: each with its lines, where the band would start or end. */
    private rectSystems(geometry: ScoreGeometry, lines: readonly number[]): RectSystem[] {
        return geometry.systems.map((system) => {
            const bars = system.bars.map((index) => geometry.bars[index]);
            const at = new Map<number, number>();
            for (const bar of bars) {
                for (const line of barLines(lines, bar)) {
                    if (!at.has(line)) {
                        at.set(line, this.host.beats.lineX(bar, line));
                    }
                }
            }
            return { left: system.left, right: system.right, top: system.top, bottom: system.bottom, lines: [...at].map(([tick, x]) => ({ tick, x })) };
        });
    }

    /** A finger held on a bar selects that bar; a move after the hold draws from the press as the stylus does (placeMoved). */
    private heldBar(drag: PlaceDrag): TickRange | null {
        const bar = drag.bar;
        if (bar === undefined || !Number.isFinite(bar.end)) {
            return null;
        }
        return { start: bar.tick, end: bar.end };
    }

    /** The page moved under a pointer held still (a finger scrolls, or the page scrolls by itself): the preview follows. */
    private readonly onScroll = (): void => {
        if (this.drag !== null && this.active()) {
            this.follow(this.drag);
        }
    };

    private readonly onUp = (event: PlacePress): void => {
        const drag = this.drag;
        if (drag === null || event.pointerId !== drag.pointerId) {
            return;
        }
        const clickless = this.touches.liftedClickless(event.pointerType);
        const end = this.ended(drag);
        // A passage chosen stays shown until the owner's selection replaces it (`settled`), so the band never jumps back.
        const keep = (end === "edge" || end === "extend" || end === "draw" || end === "bar") && drag.preview !== null && !same(drag.preview, drag.selection);
        this.end(keep ? drag.preview : null);
        if (keep) {
            this.placed = drag.preview;
        }
        if (end !== "touchTap" && (drag.gesture.rule === "now" || end !== "none")) {
            // A stylus' tap is this layer's: it never places the playhead too. WebKit sends the click a while after the
            // pointer lifts, so it is swallowed whenever it comes, until the next press.
            this.swallowNextClick = true;
        }
        const at = this.point(event.clientX, event.clientY);
        if (drag.anew) {
            this.finishAnew(drag, end, at);
        } else {
            this.finish(drag, end, at, event.timeStamp);
        }
        if (end === "touchTap" && clickless && !this.swallowNextClick) {
            this.host.tapped?.(event);
        }
    };

    /** What the gesture did; by the kit's gestures a tap on the margin is the page's own, by a pointer that selects at once too. */
    private ended(drag: PlaceDrag): PlaceEnd {
        const end = placeEnded(drag.gesture);
        return end === "clear" && this.host.onNotes?.({ x: drag.x, y: drag.y }) === false ? "touchTap" : end;
    }

    /** Hands what the gesture did to the owner (section F, Отпускание). */
    private finish(drag: PlaceDrag, end: PlaceEnd, at: { x: number; y: number }, time: number): void {
        const how = placeChange(end, drag.selection !== null);
        const preview = drag.preview;
        switch (end) {
            case "edge":
            case "extend":
            case "draw":
            case "bar":
                if (preview !== null && !same(preview, drag.selection)) {
                    this.host.chosen(preview, how, drag.id, drag.pointerId === LED_POINTER);
                }
                return;
            case "tap":
                this.tap(at, how, drag.id);
                return;
            case "clear":
                if (how === "clear") {
                    this.host.cleared(drag.id);
                }
                return;
            case "tapInside": {
                if (this.twice(drag, at, time)) {
                    this.host.zoom();
                }
                return;
            }
            case "touchTap":
                if (this.ringTapped(drag, at)) {
                    return;
                }
                // The kit «Полка»'s double tap on a bar selects that bar (kit rules, «Зоны касания и жесты»); the first tap
                // stays the page's (the sound position), the second's click is swallowed so it does not move it again. Off the
                // notes each tap is the page's: the empty paper waits for no second one.
                if (drag.gesture.place !== "margin" && this.twice(drag, at, time)) {
                    this.swallowNextClick = true;
                    this.barTapped(at, placeChange("tap", drag.selection !== null), drag.id);
                }
                return;
            default:
        }
    }

    /** A tap on an edge is told to the owner; whether it was on a ring that shows, where it does nothing more (behavior.md, 4.11.9). */
    private ringTapped(drag: PlaceDrag, at: PressPoint): boolean {
        if (drag.gesture.place !== "edge-start" && drag.gesture.place !== "edge-end") {
            return false;
        }
        this.host.edge?.();
        this.swallowNextClick ||= ringAt(this.root, this.host, at) !== undefined;
        return this.swallowNextClick;
    }

    /** Whether a tap at `at` makes a double tap with the one before it; the tap is kept for the next, or forgotten once paired. */
    private twice(drag: PlaceDrag, at: { x: number; y: number }, lifted: number): boolean {
        const now = { pressed: drag.pressed, lifted, x: at.x, y: at.y };
        const paired = doubleTap(this.lastTap, now);
        this.lastTap = paired ? null : now;
        return paired;
    }

    /** A new place led from anywhere: what the movement went over, a tap the bar, though it is the place already; off the notes nothing. */
    private finishAnew(drag: PlaceDrag, end: PlaceEnd, at: { x: number; y: number }): void {
        const how = placeChange(end, drag.selection !== null);
        if (end === "tap") {
            this.barTapped(at, how, drag.id, true);
        } else if (end === "draw" && drag.preview !== null) {
            this.host.chosen(drag.preview, how, drag.id, true);
        }
    }

    /** A tap outside the selection: the note head under it, else the bar. */
    private tap(at: { x: number; y: number }, how: SelectionChange, gesture: string): void {
        const geometry = this.host.geometry();
        if (geometry === null) {
            return;
        }
        const head = headAt(geometry.notes.map((note) => ({ id: note.id, x: note.cx, y: note.cy })), at.x, at.y);
        if (head !== undefined) {
            this.host.picked(head.id, how, gesture);
            return;
        }
        this.barTapped(at, how, gesture);
    }

    /** The bar under a tap, chosen whole. */
    private barTapped(at: { x: number; y: number }, how: SelectionChange, gesture: string, led = false): void {
        const geometry = this.host.geometry();
        if (geometry === null) {
            return;
        }
        const bar = geometry.barNear(at.x, at.y);
        if (bar !== undefined && Number.isFinite(bar.end)) {
            this.host.chosen({ start: bar.tick, end: bar.end }, how, gesture, led);
        }
    }

    private readonly onCancel = (event: PointerEvent): void => {
        if (this.drag !== null && event.pointerId === this.drag.pointerId) {
            this.end();
        }
    };

    /** The gesture ends; without `shown` with no change, the selection showing again as it was. */
    private end(shown: TickRange | null = null): void {
        const drag = this.drag;
        if (drag !== null) {
            clearTimeout(drag.timer);
        }
        this.drag = null;
        this.scroll.stop();
        clearOverlays(this.root);
        this.host.show(shown);
    }

    /** Whether a finger under the kit's `touch` rule lands here on an edge of the place, which moves at once. */
    private onEdge(clientX: number, clientY: number): boolean {
        const geometry = this.host.geometry();
        const selection = this.selection();
        if (geometry === null || selection === null || this.host.rule("touch") !== "touch") {
            return false;
        }
        const place = pressedPlace(this.root, this.host, geometry, selection, this.point(clientX, clientY), "touch");
        return place === "edge-start" || place === "edge-end";
    }
}

function same(a: TickRange, b: TickRange | null): boolean {
    return b !== null && a.start === b.start && a.end === b.end;
}

