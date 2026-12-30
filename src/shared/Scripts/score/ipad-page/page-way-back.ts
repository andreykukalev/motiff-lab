// The place left, on the paper while the panels are away (kit rules, «Кнопка возврата (NE-06)»; canvas NE-08; #1418): two
// pencil corners where the place's own brackets would stand, at the foot of its start and of its end. A touch of one goes
// back, before the empty paper's (page-taps.ts posts `wayBack`). Swift decides whether they show (PolkaWayBackCorners); this
// only draws them, again whenever the pages are laid out.
import type { PageCommands } from "../page-contract.js";
import { edgeHandles } from "../../selection/selection-places.js";
import { state } from "./page-state.js";

const CORNER_CLASS = "way-back";

let left: { start: number; end: number } | null = null;

/** Draws the corners of the place left, or takes them away for null. True when they are on the pages. */
export function wayBack(given: Parameters<PageCommands["wayBack"]>[0]): boolean {
    left = given ?? null;
    return drawWayBack();
}

/** The corners drawn where the place left is on the pages now. */
export function drawWayBack(): boolean {
    for (const old of document.querySelectorAll(`body > .${CORNER_CLASS}`)) {
        old.remove();
    }
    const [start, end] = edgeHandles(left === null || state.geometry === null ? [] : state.geometry.band(left.start, left.end));
    if (start === undefined || end === undefined) {
        return false;
    }
    document.body.append(corner("start", start.x, start.y), corner("end", end.x, end.y));
    return true;
}

/** A corner whose point is at (x, y), with the touch target the stylesheet gives it (score.css `.way-back`). */
function corner(which: "start" | "end", x: number, y: number): HTMLElement {
    const element = document.createElement("div");
    element.className = `${CORNER_CLASS} ${which}`;
    element.setAttribute("aria-hidden", "true");
    element.style.left = `${x}px`;
    element.style.top = `${y}px`;
    return element;
}
