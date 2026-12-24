// «Вся пьеса» (canvas B-07, B-16, P-06; brief 4.7.13): the whole piece engraved small on one page, drawn as a picture by
// the iPad's score page, with where each of its bars lies in it, so Swift lays the musician's marks and the sound over the
// picture and a touch finds its bar (PolkaWholePiece.swift). The bars are read from Verovio's SVG by the score's own
// geometry and put in time by the timeline of the notes shown, so nothing of the page is laid out or drawn again.
import type { PageCommands, PageWhole, WholeBar } from "../page-contract.js";
import { readPage } from "../page-reader.js";
import { ScoreGeometry } from "../score-geometry.js";
import { systemBottom } from "./page-phrase-places.js";
import { drawn } from "./page-pictures.js";
import { state } from "./page-state.js";

/** The bars of the piece engraved on the one page `svg`, shown `width` points wide; `onset` says where a measure starts. Also how high it is then. */
export function wholeBars(svg: string, width: number, onset: (id: string) => number | undefined): { height: number; bars: WholeBar[] } {
    const page = readPage(svg, 1);
    const scale = width / page.width;
    const { bars } = new ScoreGeometry([page], [{ left: 0, top: 0, scale }], onset);
    return {
        height: page.height * scale,
        bars: bars.map((bar) => ({
            tick: bar.tick, end: Number.isFinite(bar.end) ? bar.end : null, system: bar.system,
            left: bar.left, right: bar.right, top: bar.staves[0]?.top ?? bar.top, bottom: systemBottom(bar),
        })),
    };
}

/** The whole piece's picture `width` points wide at `scale` pixels to a point, in the page's ink with nothing under the notes. Rejects where it cannot be drawn. */
export async function wholePicture({ svg, width, scale }: Parameters<PageCommands["wholePicture"]>[0]): Promise<PageWhole> {
    const { height, bars } = wholeBars(svg, width, (id) => state.timeline?.measureOnset(id));
    if (!(width > 0 && height > 0 && scale > 0)) {
        throw new Error("a piece with no size");
    }
    const ink = getComputedStyle(document.documentElement).getPropertyValue("--polka-color-ink").trim() || "black";
    return { picture: await drawn(svg, Math.round(width * scale), Math.round(height * scale), ink), height, bars };
}
