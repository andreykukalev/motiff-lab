// «Вся пьеса» (canvas B-07, B-16, P-06; brief 4.7.13): the whole piece engraved small on one page, and where each of its
// bars and their onsets lies in it, so the musician's marks and the sound are laid over its picture and a touch finds
// its bar (PolkaWholeBars.swift). Read from Verovio's SVG by the score's own geometry and put in time by the engraving's
// own timemap. Kept free of the DOM so Node can test it; the picture is the iPad page's (ipad-page/page-whole-piece.ts).
import { type Rect, readPage } from "./page-reader.js";
import { ScoreGeometry } from "./score-geometry.js";
import { ScoreTimeline, type TimemapEntry } from "./score-timeline.js";

/** The piece shown at a width: how high it is then, and its bars in the piece's order. */
export interface WholePiece {
    height: number;
    bars: WholeBar[];
}

/** A bar there: its staves' box, how far its noteheads go `above` and `below` it, its system from 0, its time, and where across it each of its onsets stands. */
export interface WholeBar extends Rect {
    tick: number;
    end: number;
    system: number;
    above: number;
    below: number;
    onsets: { tick: number; x: number }[];
}

/** The piece engraved on the one page `svg` with its `timemap`, shown `width` points wide. */
export function wholePiece(svg: string, timemap: readonly TimemapEntry[], width: number): WholePiece {
    const page = readPage(svg, 1);
    const scale = width / page.width;
    const timeline = ScoreTimeline.fromTimemap(timemap);
    const end = [...timeline.spans, ...timeline.rests].reduce((last, span) => Math.max(last, span.end), 0);
    const geometry = new ScoreGeometry([page], [{ left: 0, top: 0, scale }], (id) => timeline.measureOnset(id), end);
    const onsetOf = (id: string): number | undefined => timeline.onsetOf(id);
    return {
        height: page.height * scale,
        bars: geometry.bars.map((bar) => ({
            tick: bar.tick, end: bar.end, system: bar.system,
            left: bar.left, right: bar.right, top: bar.top, bottom: bar.bottom, above: bar.ink.top, below: bar.ink.bottom,
            onsets: geometry.onsets(bar, onsetOf).map((tick) => ({ tick, x: geometry.playhead(tick, onsetOf)?.x ?? bar.left })),
        })),
    };
}
