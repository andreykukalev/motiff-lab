// The playheads of version 0.5 on the score (once the experiment Two playheads and modes, Settings · Experimental; product spec
// two-playheads, as the mockup v0.5.2 settled it, #479 item 19). The place in the piece is the kit's playhead (02-design-system:
// a 2 px line through both staves, a step beyond them), in the notation's dark ink, quieter while the piece stands; since
// v1.11 (plan item 2, the lead's decision 5) it replaces variant A's track under the system with its dot, which read as a
// slider left between the systems. No bar fades. The selection's playhead is a cobalt line with a knob inside the
// selection's band: cobalt is the selection's colour only.
// Both apps draw both playheads of the playback model (v0.5.2, #495 UX-10, Scripts/playback/playback-model.ts, viewOf and
// playheadsOf), from the model the player holds: the black track at the position, always,
// and with a selection the cobalt line at the position held to it, standing at the selection's end once playback passed it.
// The black line itself and the cobalt knob are handles the pen, a finger or the mouse drags (#495 UX-08, playhead-grab.ts).
// The lines span the staves; the stylesheet reaches them beyond, the cobalt knob clear of the top staff line (#495 UX-07).

import type { Handle } from "../playback/playback-model.js";
import type { Rect } from "./page-reader.js";
import type { Playhead, ScoreGeometry } from "./score-geometry.js";
import type { ScoreBeats } from "./selection-beats.js";

/** Where each playhead goes this frame, in ticks; null hides it. */
export interface PlayheadPlaces {
    global: number | null;
    selection: number | null;
    /** Whether the piece plays from the global place: its line is in full ink, quieter while it stands. */
    globalPlays: boolean;
    /** Whether the selection's playhead stands at the selection's end: it is drawn at the band's right edge (edgeOf). */
    selectionAtEnd?: boolean;
    /** The playhead the score follows and reports out of sight; by default the one that plays. */
    follow?: "global" | "selection";
    /** Whether the player holds the black playhead (its line, or a long press on the notes): its line is in full ink. */
    held?: boolean;
    /**
     * The selection's band as it is drawn, system by system (the iPad's page, v0.6.3, #608 item 3): the blue playhead is
     * drawn inside it, never beside it. Without it the blue playhead goes where its tick lies, as before.
     */
    band?: readonly BandRun[];
}

/** What the selection's band covers on one system: across, its drawn edges; down, the staves it covers. */
export interface BandRun extends Rect {
    system: number;
}

/** A stretch of ticks [start, end). */
export interface TickSpan {
    start: number;
    end: number;
}

/** What playheadsOf reads from the playback model's view (playback-model.ts, viewOf). */
export interface ModelPlaces {
    black: number;
    blue: number | null;
    playing: boolean;
}

/**
 * The two playheads of the playback model (version 0.5.2, #495 UX-10): the black track at the position, always, its dot solid
 * while it plays; with a selection the cobalt line at the blue place, at the band's right edge when it stands at the end.
 * The score follows the black one, which is where the music is.
 */
export function playheadsOf(view: ModelPlaces, selection: TickSpan | null): PlayheadPlaces {
    return {
        global: view.black,
        selection: view.blue,
        globalPlays: view.playing,
        selectionAtEnd: selection !== null && view.blue === selection.end,
        follow: "global",
    };
}

/**
 * Where a playhead standing at the selection's end goes: where the end lies in its bar, or, when the end is a bar line, at
 * the right edge of the bar before it, as the band ends there (the next bar may start another line). `atEnd` and
 * `beforeEnd` are the places of the end and of the tick before it.
 */
export function edgeOf(atEnd: Playhead | undefined, beforeEnd: Playhead | undefined, end: number): Playhead | undefined {
    if (atEnd !== undefined && atEnd.bar.tick !== end) {
        return atEnd;
    }
    return beforeEnd === undefined ? atEnd : { ...beforeEnd, x: beforeEnd.bar.right };
}

/**
 * The blue playhead inside the selection's band (v0.6.3, #608 item 3): on a system the band covers it never stands left or
 * right of the band (a band by beats ends just before the notes of the beat after it, where the end's place lies), and it
 * spans the staves the band covers. On another system it is as it was.
 */
export function inBand(at: Playhead | undefined, band: readonly BandRun[]): Playhead | undefined {
    const run = at === undefined ? undefined : band.find((candidate) => candidate.system === at.bar.system);
    if (at === undefined || run === undefined) {
        return at;
    }
    return { ...at, x: Math.min(Math.max(at.x, run.left), run.right), top: run.top, bottom: run.bottom };
}

/**
 * The selection's band as the page draws it (selection-layer.ts, draw), without its padding: on each system it touches, over
 * every staff, its ends cut to the beats while the score selects by beats. What the blue playhead keeps to.
 */
export function bandOf(geometry: ScoreGeometry, beats: Pick<ScoreBeats, "cutEdges">, selection: TickSpan): BandRun[] {
    const runs = geometry.runs(selection.start, selection.end);
    beats.cutEdges(geometry, runs, selection.start, selection.end);
    return runs;
}

/** The black playhead's line, its class while it is held and while the piece stands. */
export const BLACK_CLASS = "ph-black";
export const HELD_CLASS = "held";
export const STOP_CLASS = "stop";

/** What the playheads need from the score view. */
export interface PlayheadsHost {
    /** Where a tick sounds on screen: across its bar and the system's staves. */
    at(tick: number): Playhead | undefined;
    /** A press on a playhead's handle (the black line, the cobalt knob); without it the handles take no press. */
    grab?(handle: Handle, event: PointerEvent): void;
}

/**
 * A playhead's handle where it is on screen, in the client's pixels: its centre, and the top and bottom of the stretch down
 * which it takes a press, the black line's whole length (itself its handle, v1.11), the cobalt knob's centre (a point).
 */
export interface Grip {
    handle: Handle;
    x: number;
    y: number;
    top: number;
    bottom: number;
}

/** The playheads drawn over one score. */
export class ScorePlayheadMarks {
    /** The black playhead's line across the staves, itself its handle. */
    private black: HTMLElement | null = null;
    private line: HTMLElement | null = null;

    constructor(
        private readonly host: HTMLElement,
        private readonly owner: PlayheadsHost,
    ) {}

    /** Draws the playheads; returns where the one that plays is, for the score to follow and to say when it is out of sight. */
    place(places: PlayheadPlaces): Playhead | undefined {
        const global = places.global === null ? undefined : this.owner.at(places.global);
        const selection = this.selectionAt(places);
        this.placeGlobal(global, places.globalPlays, places.held === true);
        this.placeSelection(selection);
        const follow = places.follow ?? (places.globalPlays || places.selection === null ? "global" : "selection");
        return follow === "global" ? global : selection;
    }

    private selectionAt(places: PlayheadPlaces): Playhead | undefined {
        const tick = places.selection;
        if (tick === null) {
            return undefined;
        }
        const at = places.selectionAtEnd === true ? edgeOf(this.owner.at(tick), this.owner.at(tick - 1), tick) : this.owner.at(tick);
        return places.band === undefined ? at : inBand(at, places.band);
    }

    hide(): void {
        this.black?.classList.remove(HELD_CLASS);
        hideAll(this.black, this.line);
    }

    /**
     * The handles shown, in the client's pixels, for the iPad to leave a touch near them to them: the black line from its
     * top to its bottom, the knob at its centre.
     */
    grips(): Grip[] {
        const shown: [Handle, Element | null | undefined, HTMLElement | null, boolean][] = [
            ["black", this.black, this.black, true],
            ["blue", this.line?.firstElementChild, this.line, false],
        ];
        const grips: Grip[] = [];
        for (const [handle, element, mark, line] of shown) {
            if (element !== null && element !== undefined && mark !== null && !mark.hidden && mark.isConnected) {
                const box = element.getBoundingClientRect();
                const y = box.top + box.height / 2;
                grips.push({ handle, x: box.left + box.width / 2, y, top: line ? box.top : y, bottom: line ? box.bottom : y });
            }
        }
        return grips;
    }

    dispose(): void {
        this.hide();
        this.black?.remove();
        this.line?.remove();
    }

    /** The black line at the place across its system's staves: in full ink while the piece plays or the line is held. */
    private placeGlobal(at: Playhead | undefined, plays: boolean, held: boolean): void {
        if (at === undefined) {
            this.black?.classList.remove(HELD_CLASS);
            hideAll(this.black);
            return;
        }
        const black = (this.black ??= blackMark(this.grabber("black")));
        show(this.host, black);
        transform(black, at.x - 1, at.top);
        height(black, at.bottom - at.top);
        black.classList.toggle(STOP_CLASS, !plays);
        black.classList.toggle(HELD_CLASS, held);
    }

    private placeSelection(at: Playhead | undefined): void {
        if (at === undefined) {
            hideAll(this.line);
            return;
        }
        const line = (this.line ??= lineMark(this.grabber("blue")));
        show(this.host, line);
        transform(line, at.x - 1, at.top);
        height(line, at.bottom - at.top);
    }

    /** What a press on a handle does: the host's grab, or nothing when the host takes none. */
    private grabber(handle: Handle): ((event: PointerEvent) => void) | null {
        const owner = this.owner;
        return owner.grab === undefined ? null : (event) => owner.grab?.(handle, event);
    }
}

/** The black playhead's line, itself the handle when the host grabs. */
function blackMark(grab: ((event: PointerEvent) => void) | null): HTMLElement {
    const line = mark(BLACK_CLASS);
    grip(line, grab);
    return line;
}

/** Makes a mark a handle that takes a press; the iPad's score.css gives it a touch target and keeps the page still there. */
function grip(element: HTMLElement, grab: ((event: PointerEvent) => void) | null): void {
    if (grab !== null) {
        element.classList.add("grip");
        element.addEventListener("pointerdown", grab);
    }
}

/** An overlay over the score that takes no taps and is not read out. */
function mark(className: string): HTMLElement {
    const element = document.createElement("span");
    element.className = className;
    element.setAttribute("aria-hidden", "true");
    element.hidden = true;
    return element;
}

function lineMark(grab: ((event: PointerEvent) => void) | null): HTMLElement {
    const line = mark("ph-sel");
    const knob = mark("knob");
    knob.hidden = false;
    grip(knob, grab);
    line.append(knob);
    return line;
}

function show(host: HTMLElement, element: HTMLElement): void {
    if (element.parentElement !== host) {
        host.append(element);
    }
    element.hidden = false;
}

function hideAll(...elements: (HTMLElement | null)[]): void {
    for (const element of elements) {
        if (element !== null) {
            element.hidden = true;
        }
    }
}

/** Moved by a transform on a layer of its own, so the page under it is not painted again on every frame (testing item 31). */
function transform(element: HTMLElement, x: number, y: number): void {
    const value = `translate(${x}px, ${y}px)`;
    if (element.style.transform !== value) {
        element.style.transform = value;
    }
}

function height(element: HTMLElement, pixels: number): void {
    const value = `${pixels}px`;
    if (element.style.height !== value) {
        element.style.height = value;
    }
}
