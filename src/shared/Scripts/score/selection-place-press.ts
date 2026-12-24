// Where a press on the score landed, for selection by the place of the touch (selection-place-layer.ts): on the ring of one
// of the place's edges, on an edge's line, inside the place, on the notes beside it or on the page's margin. It measures the
// marks as they are drawn and changes nothing; the rule of the places is selection/selection-places.ts.

import type { ScoreGeometry } from "./score-geometry.js";
import { bandBoxes, onMusic } from "./selection-boxes.js";
import { edgeRings } from "./selection-place-draw.js";
import type { TickRange } from "../selection/selection-gesture.js";
import { type Place, type PlaceRule, onEdgeHandle, placeAt } from "../selection/selection-places.js";

/** What the owner of the place says of its edges' rings and of what is on the notes (`PlaceHost`). */
export interface PressHost {
    /**
     * Whether the edges show their rings, which take a press in a touch target of their own (kit «Лист на пюпитре»: only
     * while the place's panel is open); without it they do. With no rings an edge is still taken at its line (`placeAt`).
     */
    handles?(): boolean;
    /**
     * Whether a point of the content is the notes' by the kit's gestures (sheet-taps.ts), where a hold and a double tap
     * choose a bar; elsewhere they choose nothing, and a tap there, a mouse's too, is the page's own. Without it, or
     * undefined by the modes of before, the music is within MUSIC_REACH of a system (`onMusic`), and a tap off it by a
     * pointer that selects at once takes the selection away.
     */
    onNotes?(at: PressPoint): boolean | undefined;
}

/** A point of the content, in its pixels. */
export interface PressPoint { x: number; y: number }

/**
 * The edge whose ring a press lands on, in the ring's touch target (`edgeRings`, `onEdgeHandle`), the nearer across where
 * both reach it; undefined for neither.
 */
export function ringAt(root: HTMLElement, host: PressHost, at: PressPoint): "edge-start" | "edge-end" | undefined {
    if (host.handles?.() === false) {
        return undefined;
    }
    const { rings, reach } = edgeRings(root, bandBoxes(root));
    const [start, end] = rings.map((ring) => (onEdgeHandle([ring], at.x, at.y, reach) ? ring : undefined));
    if (start !== undefined && (end === undefined || Math.abs(at.x - start.x) <= Math.abs(at.x - end.x))) {
        return "edge-start";
    }
    return end === undefined ? undefined : "edge-end";
}

/** The place of a press: an edge's ring in its own touch target, also below the reach of the edge's line, else `placeAt`. */
export function pressedPlace(root: HTMLElement, host: PressHost, geometry: ScoreGeometry, selection: TickRange | null, at: PressPoint, rule: PlaceRule): Place {
    const boxes = bandBoxes(root);
    const kit = rule === "touch";
    const notes = host.onNotes?.(at) ?? onMusic(geometry, at.x, at.y);
    return (selection === null ? undefined : ringAt(root, host, at)) ?? placeAt(selection, at.x, at.y, boxes, notes, kit ? edgeRings(root, boxes).reach : undefined);
}
