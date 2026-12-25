// «Вся пьеса» on the iPad (PolkaWholePicture.swift): the whole piece engraved small (../whole-piece.ts) drawn as a picture by
// the score's page. Nothing of the page shown is laid out or drawn again.
import type { PageCommands } from "../page-contract.js";
import { wholePiece } from "../whole-piece.js";
import { closedIn } from "./page-closed.js";
import { drawn } from "./page-pictures.js";

/** The most pixels WebKit on an iPad gives a canvas; a longer piece's picture has fewer to a point. */
const MOST_PIXELS = 16_000_000;

/** The whole piece's picture `width` points wide at `scale` pixels to a point, in the page's ink with nothing under the notes, the notes closed on the page left out. Rejects where it cannot be drawn. */
export async function wholePicture({ svg, timemap, width, scale }: Parameters<PageCommands["wholePicture"]>[0]): ReturnType<PageCommands["wholePicture"]> {
    const piece = wholePiece(svg, timemap, width);
    if (!(width > 0 && piece.height > 0 && scale > 0)) {
        throw new Error("a piece with no size");
    }
    const dense = Math.min(scale, Math.sqrt(MOST_PIXELS / (width * piece.height)));
    const ink = getComputedStyle(document.documentElement).getPropertyValue("--polka-color-ink").trim() || "black";
    return { ...piece, picture: await drawn(closedIn(svg, timemap), Math.round(width * dense), Math.round(piece.height * dense), ink) };
}
