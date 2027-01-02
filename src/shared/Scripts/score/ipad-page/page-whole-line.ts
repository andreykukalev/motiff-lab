// A system of the notes whole, for what must leave it in view: the
// panel in portrait, which leaves it above itself (Swift's `wholeLine`; issue #1228), and every scroll to a place, which
// shows it whole there (`topFor`). Changes nothing.
import type { PageCommands } from "../page-contract.js";
import type { ScoreGeometry } from "../score-geometry.js";
import type { FootLine } from "../cut-line.js";
import { restingTop, type Span } from "../page-turn.js";
import { token } from "../../layout/tokens.js";
import { fallTopFor } from "./page-fall-sheet.js";
import { headMarkBoxes } from "./page-head-marks.js";
import { READING_LINE_PX, state } from "./page-state.js";

/** The system `line` (BarFrame.line) whole, in the document's pixels; null where there is none. */
export function wholeLine({ line }: Parameters<PageCommands["wholeLine"]>[0]): FootLine | null {
    const geometry = state.geometry;
    return geometry?.systems[line] === undefined ? null : lineBox(geometry, line);
}

/**
 * A system with everything engraved on it (its beams, slurs and words, which a bar's `ink` leaves out), the phrases'
 * numbers over it, the marks at its noteheads, and a little under its lowest ink.
 */
export function lineBox(geometry: ScoreGeometry, system: number): FootLine {
    const bars = geometry.systems[system].bars.map((index) => geometry.bars[index]);
    const above = Number.parseFloat(token("polka-measure-phrase-number-above")) || 0;
    const engraved = document.getElementById(bars[0]?.id ?? "")?.closest("g.system")?.getBoundingClientRect();
    const tops = bars.map((bar) => Math.min(bar.ink.top, (bar.staves[0]?.top ?? bar.top) - above));
    const bottoms = [geometry.lineInkBottom(system)];
    for (const mark of headMarkBoxes(system)) {
        tops.push(mark.top);
        bottoms.push(mark.bottom);
    }
    if (engraved !== undefined) {
        tops.push(engraved.top + window.scrollY);
        bottoms.push(engraved.bottom + window.scrollY);
    }
    return { top: Math.min(...tops), bottom: Math.max(...bottoms) + lineSlack() };
}

/** The room kept under a system's lowest ink, in pixels. */
export function lineSlack(): number {
    return Number.parseFloat(token("polka-space-sm")) || 0;
}

/** The whole system `place`'s staves are on, on `page` (from 1; without it, wherever they are); the place itself where it is on none. */
export function lineAround(place: Span, page?: number): Span {
    const geometry = state.geometry;
    const middle = (place.top + place.bottom) / 2;
    const system = geometry?.systems.findIndex((line) => (page === undefined || line.page === page) && line.top <= middle && line.bottom >= middle) ?? -1;
    return geometry === null || system < 0 ? place : lineBox(geometry, system);
}

/** Where the view's top goes for `place` in a `room` this high: its staves at `reading`, its system whole (page-turn.ts `restingTop`); over the falling notes its line at the view's top. */
export function topFor(place: Span, room: number, page?: number, reading = READING_LINE_PX): number {
    return fallTopFor(place) ?? Math.max(0, restingTop(place, lineAround(place, page), { room, reading }));
}
