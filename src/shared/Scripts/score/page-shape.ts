// The shape of the score's pages on the iPad («Ноты крупнее», v1.7 e-6, spec score-reading §4.3): A4, or the room's for
// pages laid out for the screen, as Verovio gave them. DOM-free, so tests/shared reads it: the page sets it on the
// document (`markPageShape`, from page-layout.ts `show`), Web/score.css sizes every page by `--page-ratio`, and the
// Contents' pictures take it (page-navigation.ts).

/** A page's size in its own units, as `readPage` reads it. */
export interface PageSize {
    readonly width: number;
    readonly height: number;
}

/** A4's width and height, before any page is read. */
export const A4_SHAPE: readonly [number, number] = [210, 297];

/** The pages' width and height in their own units: the first page's, else A4's. */
export function pageShape(pages: readonly PageSize[]): readonly [number, number] {
    const first = pages[0];
    return first !== undefined && first.width > 0 && first.height > 0 ? [first.width, first.height] : A4_SHAPE;
}

/** The height of a picture `width` wide of a page of the pages' shape, in whole pixels (the Contents' pages). */
export function pictureHeight(width: number, pages: readonly PageSize[]): number {
    const [pageWidth, pageHeight] = pageShape(pages);
    return Math.round((width * pageHeight) / pageWidth);
}

/**
 * Marks the document for the pages shown: `data-screen` on the body for pages laid out for the screen (one column in
 * «Лентой», score.css) and `--page-ratio` on the pages' host, their shape as width / height.
 */
export function markPageShape(
    body: { toggleAttribute(name: string, force: boolean): unknown },
    host: { style: { setProperty(name: string, value: string): void } },
    pages: readonly PageSize[],
    screen: boolean,
): void {
    body.toggleAttribute("data-screen", screen);
    const [width, height] = pageShape(pages);
    host.style.setProperty("--page-ratio", `${width} / ${height}`);
}
