// The bar before the place while «Такт до места» sounds it (kit «Курсор звука, место и что звучит», 17.12, C-04): over its
// bar on each system it touches, hatched brass with a dashed `edge` border open toward the place (Web/score.css
// `.lead-bar`), its words under it («+1 перед местом»), on nothing printed there (../lead-label.ts); no handles, never part of the place. The app's session decides it
// (`PagePlayheads.lead`, what sounds before the place); this only draws it, again whenever the pages are laid out.
import { token } from "../../layout/tokens.js";
import { placeLeadLabel } from "../lead-label.js";
import type { PageLeadBar } from "../page-contract.js";
import type { Rect } from "../page-reader.js";
import { overlayMark } from "../playheads.js";
import type { ScoreGeometry } from "../score-geometry.js";
import { setBox } from "../selection-boxes.js";
import { boxesOf, printedAbove, printedOn, startAnchor, systemBottom } from "./page-phrase-places.js";
import { state } from "./page-state.js";

const LEAD_CLASS = "lead-bar";
const LABEL_CLASS = "lead-bar-label";

/** Draws the bar before the place as the playback model last gave it, or takes it away; none in focus. */
export function drawLeadBar(): void {
    for (const old of document.querySelectorAll(`body > .${LEAD_CLASS}, body > .${LABEL_CLASS}`)) {
        old.remove();
    }
    const lead = state.heads?.lead ?? null;
    const geometry = state.geometry;
    if (lead === null || geometry === null || state.focus) {
        return;
    }
    // Open on its right toward the place also when the place goes on on the next system (E-pagecursor-4).
    const runs = geometry.band(lead.start, lead.end);
    for (const run of runs) {
        const bar = overlayMark(LEAD_CLASS);
        setBox(bar, run);
        put(bar);
    }
    if (runs.length > 0 && lead.label !== "") {
        const label = overlayMark(LABEL_CLASS);
        label.textContent = lead.label;
        put(label);
        placeWords(label, lead, runs[0], geometry);
    }
}

/** Where the words of a bar before the place were put on the pages as they are laid out now: the cursor led by a finger draws them at every step. */
let words: { geometry: ScoreGeometry; start: number; label: string; at: { left: number; top: number } | null } | null = null;

/** Puts the words clear of what is printed and written by the bar's system and the ones over and under it; away where they have no room. */
function placeWords(label: HTMLElement, lead: PageLeadBar, bar: Rect, geometry: ScoreGeometry): void {
    if (words?.geometry !== geometry || words.start !== lead.start || words.label !== lead.label) {
        words = { geometry, start: lead.start, label: lead.label, at: spotFor(label, lead, bar, geometry) };
    }
    if (words.at === null) {
        label.remove();
        return;
    }
    label.style.left = `${words.at.left}px`;
    label.style.top = `${words.at.top}px`;
}

function spotFor(label: HTMLElement, lead: PageLeadBar, bar: Rect, geometry: ScoreGeometry): { left: number; top: number } | null {
    const on = startAnchor(geometry, lead.start)?.bar;
    if (on === undefined) {
        return null;
    }
    const measure = (name: string): number => Number.parseFloat(token(name)) || 0;
    const seen = new Map<number, Rect[]>();
    const next = geometry.bars.find((other) => other.system === on.system + 1);
    const before = geometry.bars.find((other) => other.system === on.system - 1);
    const top = next === undefined ? Infinity : next.staves[0]?.top ?? next.top;
    const bottom = before === undefined ? 0 : systemBottom(before);
    // The place's own handle hangs from its start, where the bar before it ends.
    const ring = measure("polka-measure-place-ring") + measure("polka-measure-place-bracket-width");
    const around = [
        ...printedOn(on, seen), ...printedAbove(geometry, on, seen), ...(next === undefined ? [] : printedOn(next, seen)),
        ...boxesOf(document.querySelectorAll("body > :is(.phrase-sign, .label-sign)")),
        { left: bar.right - ring / 2, right: bar.right + ring / 2, top: bar.bottom - ring / 2, bottom: bar.bottom + ring },
    ];
    // Side by side with another page, the system before or after stands beside this one, not over or under it.
    return placeLeadLabel({
        bar, width: label.offsetWidth, height: label.offsetHeight, inset: measure("polka-space-sm"), clear: measure("polka-space-2xs"),
        ceiling: bottom <= bar.top ? bottom : 0, floor: top >= bar.bottom ? top : Infinity,
    }, around);
}

/** A mark placed, shown on the page. */
function put(element: HTMLElement): void {
    element.hidden = false;
    document.body.append(element);
}
