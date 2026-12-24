// The score's A4 page (decision record 0017): Verovio's layout options for it, the title that heads
// it, and the PDF's file name. Kept free of the DOM so Node can test it.

/**
 * Even bars (Settings · Notes, score.evenBars, on by default; testing item 35): Verovio spaces the notes closer to the time
 * they take than its defaults (0.25 and 0.6), so a bar of long notes is about as wide as a bar of runs and the playhead
 * moves at an even pace (a 4/4 piece alternating whole notes and semiquavers went from bars up to three times as wide as
 * each other to 1.14). Off, the bars take the room their notes need and more music fits on a page. Added to the layout,
 * on screen and in the PDF alike; the iPad app's Engraver.evenSpacing is the same.
 */
export const EVEN_SPACING: Readonly<Record<string, number>> = {
    spacingLinear: 0.08,
    spacingNonLinear: 0.9,
};

/** Verovio's own spacing, by the notes: given outright when even bars are off, as a toolkit keeps the options it was last set. */
export const NOTE_SPACING: Readonly<Record<string, number>> = {
    spacingLinear: 0.25,
    spacingNonLinear: 0.6,
};

/**
 * An A4 page as the redesign engraves it (0018 section 2; 0017 for the page itself): Verovio's
 * page units are tenths of a millimetre, so the page is 210 × 297 mm, with margins of 15 mm at the sides and 20 mm at the
 * top and the bottom. Scale 50 halves the SVG's units (the view box is 1050 × 1485, fifths of a millimetre) and leaves the
 * layout as it is; Leland is the music font.
 * Version 0.5.5 (#521 section 14): the systems are spread down each page but the last, as a typeset page has them, at least
 * 14 units apart (20 left a fifth grand staff off a page whose bottom then stayed empty), with balanced margins; the notes
 * keep their size. The title stands 5 units above the first system, so a tempo mark there keeps clear of both (#521
 * section 13). Verovio's header heads the first page with the title and the others with their numbers: the web's screen
 * hides it and sets the title in the app's type in its place, the PDF and the iPad keep it. The screen, the PDF and the
 * iPad (Engraver.a4Leland) break the systems and pages alike, so a page means the same music on each.
 * `expandNever`: the timemap keeps the written order. Verovio otherwise plays a repeat between two repeat signs twice in it,
 * while music-core's ticks, the playhead and the player go by the notes as written (0006).
 */
export const A4_LAYOUT: Readonly<Record<string, unknown>> = {
    font: "Leland",
    scale: 50,
    pageWidth: 2100,
    pageHeight: 2970,
    pageMarginLeft: 150,
    pageMarginRight: 150,
    pageMarginTop: 200,
    pageMarginBottom: 200,
    spacingSystem: 14,
    spacingStaff: 10,
    bottomMarginHeader: 5,
    adjustPageHeight: false,
    justifyVertically: true,
    breaks: "auto",
    header: "auto",
    footer: "none",
    svgViewBox: true,
    expandNever: true,
};

/**
 * The PDF's page: the screen's (version 0.5.5). It once had a smaller top margin than the screen's 50 mm, which left room
 * for the web's floating bar; the screen's pages now start below the bar (`.score` padding) with the paper's margins.
 */
export const A4_PDF_LAYOUT: Readonly<Record<string, unknown>> = A4_LAYOUT;

/**
 * Gives a MusicXML file without a title one, so an A4 page is headed by the piece's name; a file
 * with a title, credits, or MEI (generated notation carries its title) is left as it is.
 */
export function withTitle(data: string, title: string | null | undefined): string {
    const name = title?.trim();
    if (!name || !/<score-(partwise|timewise)\b/.test(data) || /<(work-title|movement-title|credit)\b/.test(data)) {
        return data;
    }
    const escaped = name.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    return data.replace(/<score-(partwise|timewise)\b[^>]*>/, (open) => `${open}<movement-title>${escaped}</movement-title>`);
}

/** A file name for the PDF: the title without characters file systems refuse. */
export function pdfFileName(title: string | null | undefined): string {
    const name = (title ?? "").replace(/[\\/:*?"<>|\u0000-\u001f]/g, "-").trim().slice(0, 120);
    return `${name || "score"}.pdf`;
}

/** The first page's heading as the app sets it (0018 section 2): the title, and the other lines (subtitle, composer, lyricist) under it. */
export interface TitleBlock {
    title: string;
    lines: string[];
}

const ENTITIES: Record<string, string> = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'" };

/**
 * Reads the title block out of a page Verovio engraved with its header: each part of the header carries its
 * label ("title", "subtitle", "composer", …) and its text. Null when the page has no labelled header, as
 * every page but the first.
 */
/** The header's group, from its opening tag to the end that closes it: what follows on the page (the systems, a font's style) is not the header. */
function headGroup(svg: string, classAt: number): string {
    const open = svg.lastIndexOf("<g", classAt);
    const tags = /<g[\s>]|<\/g>/g;
    tags.lastIndex = open;
    let depth = 0;
    for (let tag = tags.exec(svg); tag !== null; tag = tags.exec(svg)) {
        depth += tag[0] === "</g>" ? -1 : 1;
        if (depth === 0) {
            return svg.slice(open, tag.index);
        }
    }
    return svg.slice(open);
}

export function titleBlock(svg: string): TitleBlock | null {
    const start = svg.indexOf('class="pgHead');
    if (start < 0) {
        return null;
    }
    const parts = headGroup(svg, start).split('<title class="labelAttr">').slice(1);
    let title = "";
    const lines: string[] = [];
    for (const part of parts) {
        const label = part.slice(0, part.indexOf("<")).trim();
        // The label's own text ends at </title>; what follows up to the next label is the part's text.
        const body = part.slice(part.indexOf("</title>") + "</title>".length);
        const text = [...body.matchAll(/>([^<]+)</g)]
            .map((match) => match[1])
            // Verovio's indentation between tags is not text.
            .filter((piece) => !/^\s*\n\s*$/.test(piece))
            .join("")
            .replace(/&(#x[0-9a-f]+|#\d+|\w+);/gi, (entity, name: string) =>
                name[0] === "#" ? String.fromCodePoint(Number.parseInt(name.slice(name[1] === "x" ? 2 : 1), name[1] === "x" ? 16 : 10)) : (ENTITIES[name] ?? entity))
            .replace(/\s+/g, " ")
            .trim();
        if (text === "") {
            continue;
        }
        if (label === "title" && title === "") {
            title = text;
        } else if (label !== "page") {
            lines.push(text);
        }
    }
    return title === "" && lines.length === 0 ? null : { title, lines };
}
