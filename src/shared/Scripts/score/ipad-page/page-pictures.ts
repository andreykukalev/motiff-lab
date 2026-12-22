// Engraved notes drawn as pictures by the iPad's score page, the one web view that is on the screen for as long as a
// piece is open: a page for the Contents' Pages tab (page-navigation.ts `outline`) and the start of a place for a row of
// a list (`excerptPicture`; PolkaExcerptImages). Verovio's SVG is drawn on a canvas as an image of its own, in the
// page's ink. Whoever calls waits until the page offers the function (the score page's «ready»), never for the end of
// the navigation: on the iPad that comes before a module has run (#1076 and #1077, iPad runs of 22 December).
import type { PageCommands } from "../page-contract.js";

/**
 * Verovio's `svg` as a PNG (a data URL) `width` by `height` pixels, its notes in `ink`, on `paper` or, without it, with
 * nothing under them. Rejects with the reason when WebKit cannot draw it.
 */
export async function drawn(svg: string, width: number, height: number, ink: string, paper?: string): Promise<string> {
    // Verovio's notation is black on the page's own scale; the picture takes the ink, as the page does.
    const inked = svg.replace(/ color="black"/, ` color="${ink}" fill="${ink}"`);
    const url = URL.createObjectURL(new Blob([inked], { type: "image/svg+xml" }));
    try {
        const image = new Image();
        image.src = url;
        await image.decode();
        const canvas = document.createElement("canvas");
        canvas.width = width;
        canvas.height = height;
        const context = canvas.getContext("2d");
        if (context === null) {
            throw new Error("no canvas to draw on");
        }
        if (paper !== undefined) {
            context.fillStyle = paper;
            context.fillRect(0, 0, width, height);
        }
        context.drawImage(image, 0, 0, width, height);
        const picture = canvas.toDataURL("image/png");
        // WebKit answers "data:," for a canvas it gave no memory.
        if (!picture.startsWith("data:image/png")) {
            throw new Error(`the canvas ${width} by ${height} gave no picture`);
        }
        return picture;
    } finally {
        URL.revokeObjectURL(url);
    }
}

/**
 * Bars engraved on their own (`svg`, Verovio's) as a picture `width` by `height` points at `scale` pixels to a point,
 * in the kit's ink of the page's theme with nothing under the notes. Rejects where it cannot be drawn.
 */
export function excerptPicture({ svg, width, height, scale }: Parameters<PageCommands["excerptPicture"]>[0]): Promise<string> {
    if (!(width > 0 && height > 0 && scale > 0)) {
        return Promise.reject(new Error("an excerpt with no size"));
    }
    const ink = getComputedStyle(document.documentElement).getPropertyValue("--polka-color-ink").trim() || "black";
    return drawn(svg, Math.round(width * scale), Math.round(height * scale), ink);
}
