// The chord legend of a guitar version (version 1.9, и-1; ADR 0038; UX «Гитара в приложении», the mockup «Гитара на
// пюпитре» g1): over the first system of the first page, a caption that says the chords were found from the notes and
// the capo, then each chord shape once, in the order the piece first plays it, as a small diagram: the name, × for a
// string not played and ○ for an open one, four frets with the fingers' dots, the fret it starts from where it is not the
// nut, and under a capo the chord it sounds. Pure: it lays the legend out in staff spaces and writes its SVG; the page puts
// it into the first page (ipad-page/page-guitar.ts), in the room Verovio leaves under the title (Engraver.guitar).

/** A chord shape as music-core answers it (`guitar.view` "shapes"): its name and frets from string 6 to string 1, null not played. */
export interface ChordShape {
    name: string;
    frets: (number | null)[];
    /** The chord it sounds under the capo, when that is another; none without a capo. */
    sounds?: string;
}

/** What the legend shows: its caption (the app's words) and the shapes. */
export interface ChordLegend {
    caption: string;
    shapes: ChordShape[];
}

/** Where the legend may stand, in the page's SVG units: its box, and the staff space there. */
export interface LegendBox {
    x: number;
    y: number;
    width: number;
    height: number;
    space: number;
}

/** The diagram's sizes in staff spaces: six strings, four frets. */
const STRING = 0.8;
const FRET = 0.9;
const FRETS = 4;
const STRINGS = 6;
const GRID_WIDTH = STRING * (STRINGS - 1);
/** The rows above the grid (the name, the × and ○), the one under it (the chord sounded), the caption's and the gaps. */
const NAME = 1.6;
const MARKS = 0.9;
const SOUNDS = 1.4;
const CAPTION = 2.2;
const GAP = 1.8;
const ROW_GAP = 0.8;
/** The room left of a grid for the fret it starts from. */
const BASE_LABEL = 1.0;

/** How the legend fits its box: shapes to a row, rows, and the scale of a staff space (at most 1). */
export interface LegendLayout {
    perRow: number;
    rows: number;
    scale: number;
}

/** The height of one row of diagrams in staff spaces. */
function rowHeight(sounds: boolean): number {
    return NAME + MARKS + (FRET * FRETS) + (sounds ? SOUNDS : 0);
}

/**
 * The layout that shows every shape as large as the box allows, never larger than a staff space: as many to a row as the
 * width takes at that size, the rows the rest need. `width` and `height` are in staff spaces.
 */
export function legendLayout(count: number, sounds: boolean, width: number, height: number): LegendLayout {
    const cell = BASE_LABEL + GRID_WIDTH + GAP;
    if (count <= 0 || width <= 0 || height <= 0) {
        return { perRow: 0, rows: 0, scale: 0 };
    }
    let best: LegendLayout = { perRow: count, rows: 1, scale: 0 };
    for (let rows = 1; rows <= count; rows++) {
        const perRow = Math.ceil(count / rows);
        const tall = CAPTION + (rows * rowHeight(sounds)) + ((rows - 1) * ROW_GAP);
        const scale = Math.min(1, width / (perRow * cell), height / tall);
        if (scale > best.scale) {
            best = { perRow, rows, scale };
        }
    }
    return best;
}

/** The text escaped for SVG. */
function escaped(text: string): string {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

/** The fret a diagram starts from: the nut (1) while every finger is within four frets of it, else its lowest fret. */
export function baseFret(frets: (number | null)[]): number {
    const fretted = frets.filter((fret): fret is number => fret !== null && fret > 0);
    if (fretted.length === 0 || Math.max(...fretted) <= FRETS) {
        return 1;
    }
    return Math.min(...fretted);
}

/** One diagram at (0, 0), its top left, in staff spaces. */
function diagram(shape: ChordShape, sounds: boolean): string {
    const parts: string[] = [];
    const left = BASE_LABEL;
    const middle = left + (GRID_WIDTH / 2);
    parts.push(`<text class="legend-name" x="${middle}" y="${NAME - 0.4}" text-anchor="middle" font-size="1.3">${escaped(shape.name)}</text>`);
    const top = NAME + MARKS;
    const base = baseFret(shape.frets);
    shape.frets.slice(0, STRINGS).forEach((fret, index) => {
        const x = left + (index * STRING);
        if (fret === null) {
            parts.push(`<text class="legend-mark" x="${x}" y="${top - 0.2}" text-anchor="middle" font-size="0.8">×</text>`);
        } else if (fret === 0) {
            parts.push(`<circle class="legend-open" cx="${x}" cy="${top - 0.45}" r="0.24"/>`);
        } else {
            parts.push(`<circle class="legend-dot" cx="${x}" cy="${top + ((fret - base + 0.5) * FRET)}" r="0.3"/>`);
        }
    });
    for (let line = 0; line <= FRETS; line++) {
        const y = top + (line * FRET);
        const nut = line === 0 && base === 1;
        parts.push(`<line class="legend-fret${nut ? " nut" : ""}" x1="${left}" x2="${left + GRID_WIDTH}" y1="${y}" y2="${y}"/>`);
    }
    for (let string = 0; string < STRINGS; string++) {
        const x = left + (string * STRING);
        parts.push(`<line class="legend-string" x1="${x}" x2="${x}" y1="${top}" y2="${top + (FRET * FRETS)}"/>`);
    }
    if (base > 1) {
        parts.push(`<text class="legend-mark" x="${left - 0.3}" y="${top + (FRET * 0.8)}" text-anchor="end" font-size="0.8">${base}</text>`);
    }
    if (sounds && shape.sounds !== undefined) {
        parts.push(`<text class="legend-sounds" x="${middle}" y="${top + (FRET * FRETS) + SOUNDS - 0.3}" text-anchor="middle" font-size="0.9">= ${escaped(shape.sounds)}</text>`);
    }
    return parts.join("");
}

/**
 * The legend as one SVG group for the box (its units the page's): the caption, then the diagrams in rows, left to right,
 * scaled by `legendLayout`; with no shapes the caption alone. Empty when there is no room.
 */
export function legendSvg(legend: ChordLegend, box: LegendBox): string {
    const caption = `<text class="legend-caption" x="${BASE_LABEL}" y="${CAPTION - 0.8}" font-size="1.1">${escaped(legend.caption)}</text>`;
    if (legend.shapes.length === 0) {
        // The caption alone (a capo with no chords), at a staff space where it fits.
        const fits = box.space > 0 && box.height >= CAPTION * box.space;
        return fits ? `<g class="chord-legend" transform="translate(${box.x} ${box.y}) scale(${box.space})">${caption}</g>` : "";
    }
    const sounds = legend.shapes.some((shape) => shape.sounds !== undefined);
    const fit = legendLayout(legend.shapes.length, sounds, box.width / box.space, box.height / box.space);
    if (fit.rows === 0 || fit.scale <= 0) {
        return "";
    }
    const unit = box.space * fit.scale;
    const cell = BASE_LABEL + GRID_WIDTH + GAP;
    const cells = legend.shapes.map((shape, index) => {
        const column = index % fit.perRow;
        const row = Math.floor(index / fit.perRow);
        const y = CAPTION + (row * (rowHeight(sounds) + ROW_GAP));
        return `<g transform="translate(${column * cell} ${y})">${diagram(shape, sounds)}</g>`;
    });
    return `<g class="chord-legend" transform="translate(${box.x} ${box.y}) scale(${unit})">${caption}${cells.join("")}</g>`;
}
