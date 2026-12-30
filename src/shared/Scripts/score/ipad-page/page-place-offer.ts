// The system the shelf offers to take while no place is chosen (kit behaviour, 4.4.3; canvas PS-07; Swift's `placeOffer`), marked
// by its two edges, dashed pencil brackets open toward each other, from over its top staff to its foot. Swift decides the
// stretch; this only draws it, again whenever the pages are laid out.
import type { PageCommands } from "../page-contract.js";
import type { ScoreBar } from "../score-geometry.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";
import { endAnchor, startAnchor, systemBottom } from "./page-phrase-places.js";

const EDGE_CLASS = "place-offer";

let offered: { start: number; end: number } | null = null;

/** Marks the edges of the stretch offered, or takes them away for null. True when they are on the pages. */
export function placeOffer(given: Parameters<PageCommands["placeOffer"]>[0]): boolean {
    offered = given ?? null;
    return drawPlaceOffer();
}

/** The edges drawn where the stretch is on the pages now. */
export function drawPlaceOffer(): boolean {
    for (const old of document.querySelectorAll(`body > .${EDGE_CLASS}`)) {
        old.remove();
    }
    const geometry = state.geometry;
    const start = offered === null || geometry === null ? null : startAnchor(geometry, offered.start);
    const end = offered === null || geometry === null ? null : endAnchor(geometry, offered.end);
    if (geometry === null || start === null || end === null) {
        return false;
    }
    const measure = (name: string): number => Number.parseFloat(token(`polka-measure-place-offer-${name}`)) || 0;
    const [arm, gap, above] = [measure("arm"), measure("left"), measure("above")];
    const system = geometry.systems[start.system];
    const left = geometry.bars[system.bars[0]] === start.bar ? Math.min(system.left, start.x) : start.x;
    bracket(left - gap, start.bar, arm, above, true);
    bracket(end.x, end.bar, arm, above, false);
    return true;
}

/** A bracket whose line stands at `x` down the system of `bar`, its arms `arm` long to the right (`opens`) or to the left. */
function bracket(x: number, bar: ScoreBar, arm: number, above: number, opens: boolean): void {
    const top = (bar.staves[0]?.top ?? bar.top) - above;
    const height = systemBottom(bar) - top;
    const [line, ends] = opens ? [0, arm] : [arm, 0];
    const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.setAttribute("class", EDGE_CLASS);
    svg.setAttribute("aria-hidden", "true");
    svg.setAttribute("width", String(arm));
    svg.setAttribute("height", String(height));
    svg.style.left = `${opens ? x : x - arm}px`;
    svg.style.top = `${top}px`;
    const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
    path.setAttribute("d", `M${ends} 0H${line}V${height}H${ends}`);
    svg.append(path);
    document.body.append(svg);
}
