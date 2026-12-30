// Where a label led to another place goes (behavior.md, «Метка: перенести»; canvas NE-16): the bar the pointer means, and the
// place as long as the old one that starts there. Kept free of the DOM, so Node tests the rule
// (tests/shared/label-carry.test.mjs); the iPad's page leads the word by it (ipad-page/page-label-carry.ts).
import type { ScoreBar, ScoreGeometry } from "./score-geometry.js";
import type { TickRange } from "../selection/selection-gesture.js";

/** A bar's time, in ticks. */
export type BarTime = Pick<ScoreBar, "tick" | "end">;

/** The part of the gap over a system that is the system's above, as its lowest notes hang there: a word stands over its own bars. */
const GAP_ABOVE = 0.25;

/**
 * The bar a word led to (x, y) is over: a word stands above its bars, so most of the gap between two systems is the lower
 * one's, and the paper over the first is the first's. Beside a system, its nearest bar.
 */
export function barUnderWord(geometry: ScoreGeometry, x: number, y: number): ScoreBar | undefined {
    const rooms = geometry.systems.map((system) => {
        const beside = geometry.systems.filter((other) => other.left < system.right && other.right > system.left);
        const above = Math.max(...beside.filter((other) => other.bottom <= system.top).map((other) => other.bottom));
        const below = Math.min(...beside.filter((other) => other.top >= system.bottom).map((other) => other.top));
        const top = Number.isFinite(above) ? above + (system.top - above) * GAP_ABOVE : above;
        const bottom = Number.isFinite(below) ? system.bottom + (below - system.bottom) * GAP_ABOVE : below;
        return { system, away: Math.hypot(Math.max(system.left - x, 0, x - system.right), Math.max(top - y, 0, y - bottom)) };
    });
    const nearest = rooms.reduce<(typeof rooms)[number] | undefined>((best, room) => (best === undefined || room.away < best.away ? room : best), undefined);
    const bars = nearest?.system.bars.map((index) => geometry.bars[index]) ?? [];
    return bars.find((bar) => x < bar.right) ?? bars.at(-1);
}

/**
 * `place` led to the bar `to` of `bars` (in time order): as many bars, starting and ending as far into them as it did, a
 * pickup counted from the bar it is the end of; no further than the piece's last bar. Null where the bars do not hold it.
 */
export function carriedPlace(bars: readonly BarTime[], place: TickRange, to: number): TickRange | null {
    const first = bars.findIndex((bar) => bar.tick <= place.start && place.start < bar.end);
    const last = bars.findIndex((bar) => bar.tick < place.end && place.end <= bar.end);
    if (first < 0 || last < first || to < 0) {
        return null;
    }
    const start = Math.min(to, bars.length - 1 - (last - first));
    if (start === first) {
        return place;
    }
    const end = start + last - first;
    const from = tickIn(bars, start, intoBar(bars, first, place.start));
    const until = place.end === bars[last].end ? bars[end].end : tickIn(bars, end, intoBar(bars, last, place.end));
    // Bars of another length may leave nothing between the two: the whole bars then.
    const carried = from < bars[start].end && from < until ? { start: from, end: until } : { start: bars[start].tick, end: bars[end].end };
    return Number.isFinite(carried.end) ? carried : null;
}

/** The ticks of its full bar that a pickup, the first bar where it is the shorter, leaves out. */
function lead(bars: readonly BarTime[], index: number): number {
    const next = bars.at(1);
    return index > 0 || next === undefined ? 0 : Math.max(0, next.end - next.tick - (bars[0].end - bars[0].tick));
}

function intoBar(bars: readonly BarTime[], index: number, tick: number): number {
    return tick - bars[index].tick + lead(bars, index);
}

function tickIn(bars: readonly BarTime[], index: number, into: number): number {
    const bar = bars[index];
    return bar.tick + Math.min(Math.max(into - lead(bars, index), 0), bar.end - bar.tick);
}
