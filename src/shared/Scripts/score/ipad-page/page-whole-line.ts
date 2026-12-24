// A system of the notes whole, for what must leave it in view: the open strip over the notes' foot (page-foot.ts) and the
// high panel in portrait, which leaves this one system above it (Swift's `wholeLine`; issue #1228). Changes nothing.
import type { PageCommands } from "../page-contract.js";
import type { ScoreGeometry } from "../score-geometry.js";
import type { FootLine } from "../strip-foot.js";
import { token } from "../../layout/tokens.js";
import { state } from "./page-state.js";

/** The system `line` (BarFrame.line) whole, in the document's pixels; null where there is none. */
export function wholeLine({ line }: Parameters<PageCommands["wholeLine"]>[0]): FootLine | null {
    const geometry = state.geometry;
    return geometry?.systems[line] === undefined ? null : lineBox(geometry, line);
}

/**
 * A system with everything engraved on it (its beams, slurs and words, which a bar's `ink` leaves out), the phrases'
 * numbers over it, and a little under its lowest ink.
 */
export function lineBox(geometry: ScoreGeometry, system: number): FootLine {
    const bars = geometry.systems[system].bars.map((index) => geometry.bars[index]);
    const above = Number.parseFloat(token("polka-measure-phrase-number-above")) || 0;
    const under = Number.parseFloat(token("polka-space-sm")) || 0;
    const engraved = document.getElementById(bars[0]?.id ?? "")?.closest("g.system")?.getBoundingClientRect();
    const tops = bars.map((bar) => Math.min(bar.ink.top, (bar.staves[0]?.top ?? bar.top) - above));
    const bottoms = [geometry.lineInkBottom(system)];
    if (engraved !== undefined) {
        tops.push(engraved.top + window.scrollY);
        bottoms.push(engraved.bottom + window.scrollY);
    }
    return { top: Math.min(...tops), bottom: Math.max(...bottoms) + under };
}
