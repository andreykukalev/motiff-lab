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
    return pngOf(await painted(svg, width, height, ink, paper));
}

/** The kit's ink of the page's theme. */
export function pageInk(): string {
    return getComputedStyle(document.documentElement).getPropertyValue("--polka-color-ink").trim() || "black";
}

/** The canvas `drawn` makes its PNG of. */
export async function painted(svg: string, width: number, height: number, ink: string, paper?: string): Promise<HTMLCanvasElement> {
    // Verovio's notation is black on the page's own scale; the picture takes the ink, as the page does.
    const inked = svg.replace(/ color="black"/, ` color="${ink}" fill="${ink}"`);
    const url = URL.createObjectURL(new Blob([inked], { type: "image/svg+xml" }));
    try {
        const image = new Image();
        image.src = url;
        await image.decode();
        const { canvas, context } = canvasOf(width, height);
        if (paper !== undefined) {
            context.fillStyle = paper;
            context.fillRect(0, 0, width, height);
        }
        context.drawImage(image, 0, 0, width, height);
        return canvas;
    } finally {
        URL.revokeObjectURL(url);
    }
}

/** An empty canvas `width` by `height` pixels. */
export function canvasOf(width: number, height: number): { canvas: HTMLCanvasElement; context: CanvasRenderingContext2D } {
    const canvas = document.createElement("canvas");
    canvas.width = width;
    canvas.height = height;
    const context = canvas.getContext("2d");
    if (context === null) {
        throw new Error("no canvas to draw on");
    }
    return { canvas, context };
}

/** The canvas as a PNG (a data URL). */
export function pngOf(canvas: HTMLCanvasElement): string {
    const picture = canvas.toDataURL("image/png");
    // WebKit answers "data:," for a canvas it gave no memory.
    if (!picture.startsWith("data:image/png")) {
        throw new Error(`the canvas ${canvas.width} by ${canvas.height} gave no picture`);
    }
    return picture;
}

/**
 * Bars engraved on their own (`svg`, Verovio's) as a picture `width` by `height` points at `scale` pixels to a point,
 * in the kit's ink of the page's theme with nothing under the notes. Rejects where it cannot be drawn.
 */
export function excerptPicture({ svg, width, height, scale }: Parameters<PageCommands["excerptPicture"]>[0]): Promise<string> {
    if (!(width > 0 && height > 0 && scale > 0)) {
        return Promise.reject(new Error("an excerpt with no size"));
    }
    return drawn(svg, Math.round(width * scale), Math.round(height * scale), pageInk());
}
