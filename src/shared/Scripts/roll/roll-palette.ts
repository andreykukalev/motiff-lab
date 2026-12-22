// The roll's colours, patterns and measures: the tokens of the kit «Полка» (`--polka-*`, design/polka through
// polka-tokens.css), read when the roll draws so it follows the theme (kit rules, «Весь холст в виде «Лист на
// пюпитре»»: «полосы на клавиатуре и ритм двух рук на бумаге: правая рука чернилами, левая латунью, клавиатура
// светлая»). The right hand is `ink` and the left `brass`; the kit names no colour for a further lane (a third voice or
// track), which take its quiet inks, each with its pattern so lanes differ by more than colour (WCAG 2.2 AA, 1.4.1).
// The place is the notes' own (`band`, `edge`) and the sound's cursor the one `playhead` red. One palette for the page:
// the painter, the keys, the legend, the strips and the two hands' rhythm read it; only readPalette writes it.

import { token } from "../layout/tokens.js";
import { easing, milliseconds } from "./roll-view.js";

/** The roll's colours, as readPalette last read them from the tokens. */
export interface RollPalette {
    surface: string;
    surfaceDark: string;
    ink: string;
    muted: string;
    /** A halo round outlines drawn on the notes, so they read on every lane colour. */
    charcoal: string;
    paper: string;
    /** Letters and dots on a note or a lit key. */
    onNote: string;
    accent: string;
    /** The sound's cursor (`playhead`): nothing else on the roll is this colour. */
    playhead: string;
    barLine: string;
    beatLine: string;
    selectionBand: string;
    selectionHeader: string;
    keyWhite: string;
    keyBlack: string;
    checkFill: string;
    /** The range that plays, marked on the bar numbers, with a band where it runs past the selection. */
    playRange: string;
    playRangeExtension: string;
    variationFill: string;
    variationFillSounding: string;
    variationLink: string;
    ghostLine: string;
    /** Phrase starts (#18): a flag on the bar numbers and a faint line down the roll, dashed where inferred. */
    phraseMark: string;
    phraseInferred: string;
    /** The places of a fact chosen in Insights (#25): a solid cobalt box round each note, a faint band and an underline. */
    highlight: string;
    highlightBand: string;
    patternInk: string;
    /** The strips of the iPad's roll (roll-strips.ts): the whole-piece track and its muted words. */
    stripLine: string;
    stripMuted: string;
    /** The lanes' colours in order: the right hand's `ink`, the left's `brass`, then the quiet inks. */
    lanes: string[];
}

/** The measures and the motion the roll takes from the tokens, with what it uses before they are read. */
export interface RollMeasures {
    /** What a finger needs (`size.touch-min`), in pixels. */
    touch: number;
    /** The playhead handle's corners (`radius.xs`), in pixels. */
    knobRadius: number;
    /** The free room either side of what Fit lays across the roll (`space.lg`), in pixels. */
    fitMargin: number;
    /** Fit and a selection brought into view (`motion.panel`), in ms. */
    glideMs: number;
    /** Following the playhead (`motion.popover`), in ms. */
    followMs: number;
    /** How far back a press still finds a playhead that moves on while playing (#533 4): the kit's slow time, in ms. */
    reachBackMs: number;
    /** The motion's curve: even, as the kit names none. */
    ease: (share: number) => number;
}

export const palette: RollPalette = {
    surface: "",
    surfaceDark: "",
    ink: "",
    muted: "",
    charcoal: "",
    paper: "",
    onNote: "",
    accent: "",
    playhead: "",
    barLine: "",
    beatLine: "",
    selectionBand: "",
    selectionHeader: "",
    keyWhite: "",
    keyBlack: "",
    checkFill: "",
    playRange: "",
    playRangeExtension: "",
    variationFill: "",
    variationFillSounding: "",
    variationLink: "",
    ghostLine: "",
    phraseMark: "",
    phraseInferred: "",
    highlight: "",
    highlightBand: "",
    patternInk: "",
    stripLine: "",
    stripMuted: "",
    lanes: [],
};

export const measures: RollMeasures = {
    touch: 44,
    knobRadius: 4,
    fitMargin: 16,
    glideMs: 320,
    followMs: 200,
    reachBackMs: 320,
    ease: (share) => share,
};

/** The tokens the palette was last read from, so it is read again, and patterns made again, only when the theme changes. */
let paletteKey = "";

/** Reads the palette and the measures from the tokens; true when they changed since the last read. */
export function readPalette(element: Element): boolean {
    const t = (name: string): string => token(`polka-${name}`, element);
    const dark = document.documentElement.getAttribute("data-polka-theme") === "dark";
    const key = [dark ? "dark" : "light", ...["color-paper", "color-ink", "color-brass", "color-edge", "color-band", "color-playhead"].map(t)].join("|");
    if (key === paletteKey) {
        return false;
    }
    paletteKey = key;
    readColours(t, dark);
    measures.touch = Number.parseFloat(t("size-touch-min")) || measures.touch;
    measures.knobRadius = Number.parseFloat(t("radius-xs")) || measures.knobRadius;
    measures.fitMargin = Number.parseFloat(t("space-lg")) || measures.fitMargin;
    measures.glideMs = milliseconds(t("motion-panel"), measures.glideMs);
    measures.reachBackMs = measures.glideMs;
    measures.followMs = milliseconds(t("motion-popover"), measures.followMs);
    measures.ease = easing("");
    return true;
}

function readColours(t: (name: string) => string, dark: boolean): void {
    const p = palette;
    p.surface = t("color-paper");
    p.ink = t("color-ink");
    p.surfaceDark = t("color-surface-2");
    p.muted = t("color-text-muted");
    p.charcoal = t("color-surface-2");
    p.paper = t("color-paper");
    p.stripLine = t("color-control-border");
    p.stripMuted = t("color-text-muted");
    p.onNote = t("color-paper");
    p.accent = t("color-edge");
    p.playhead = t("color-playhead");
    p.barLine = t("color-line");
    p.beatLine = t("color-hair");
    p.selectionBand = t("color-band");
    p.selectionHeader = p.accent;
    // The keyboard is light in both themes (kit rules: «клавиатура светлая»): its white keys take the lighter of the
    // page and the ink, which the dark theme swaps, and its black keys the darker.
    p.keyWhite = t(dark ? "color-ink" : "color-paper");
    p.keyBlack = t(dark ? "color-paper" : "color-ink");
    p.checkFill = t("color-warn");
    p.playRange = p.ink;
    p.playRangeExtension = p.selectionBand;
    const app = t("color-app");
    p.variationFill = t("color-app-bg");
    p.variationFillSounding = app;
    p.variationLink = app;
    p.ghostLine = app;
    p.phraseMark = t("color-pencil");
    p.phraseInferred = p.muted;
    p.highlight = app;
    p.highlightBand = t("color-app-bg");
    p.patternInk = t("color-on-brass");
    p.lanes = [p.ink, t("color-brass"), p.muted, p.phraseMark, p.accent, t("color-text-2")];
}

/** The patterns that go with the lanes' colours, in the same order. */
export type PatternKind = "solid" | "rising" | "falling" | "horizontal" | "vertical" | "dots";
const LANE_PATTERNS: PatternKind[] = ["solid", "horizontal", "falling", "rising", "vertical", "dots"];

/** A lane's colour, by its index among the piece's lanes. */
export function laneColour(lane: number): string {
    return palette.lanes[lane % palette.lanes.length];
}

/** A lane's pattern, by its index among the piece's lanes. */
export function lanePattern(lane: number): PatternKind {
    return LANE_PATTERNS[lane % LANE_PATTERNS.length];
}

/** Sizes a canvas for the device's pixel ratio and returns a context drawing in CSS pixels. */
export function prepare(canvas: HTMLCanvasElement, width: number, height: number): CanvasRenderingContext2D {
    const ratio = window.devicePixelRatio || 1;
    const pixelWidth = Math.round(width * ratio);
    const pixelHeight = Math.round(height * ratio);
    if (canvas.width !== pixelWidth || canvas.height !== pixelHeight) {
        canvas.width = pixelWidth;
        canvas.height = pixelHeight;
        canvas.style.width = `${width}px`;
        canvas.style.height = `${height}px`;
    }
    const context = canvas.getContext("2d")!;
    context.setTransform(ratio, 0, 0, ratio, 0, 0);
    return context;
}

/** A tile of a pattern, drawn in the pattern ink, to repeat over a note or a swatch. */
export function patternTile(kind: PatternKind): HTMLCanvasElement {
    const size = 6;
    const tile = document.createElement("canvas");
    tile.width = size;
    tile.height = size;
    const context = tile.getContext("2d")!;
    context.strokeStyle = palette.patternInk;
    context.fillStyle = palette.patternInk;
    context.lineWidth = 1.5;
    context.beginPath();
    if (kind === "dots") {
        context.arc(size / 2, size / 2, 1.2, 0, Math.PI * 2);
        context.fill();
        return tile;
    }
    for (const [fromX, fromY, toX, toY] of TILE_LINES[kind]) {
        context.moveTo(fromX, fromY);
        context.lineTo(toX, toY);
    }
    if (kind !== "solid") {
        context.stroke();
    }
    return tile;
}

/** The lines of each pattern's 6-pixel tile, the diagonals with their corners so they join across tiles. */
const TILE_LINES: Record<PatternKind, [number, number, number, number][]> = {
    solid: [],
    rising: [[0, 6, 6, 0], [-1, 1, 1, -1], [5, 7, 7, 5]],
    falling: [[0, 0, 6, 6], [5, -1, 7, 1], [-1, 5, 1, 7]],
    horizontal: [[0, 3, 6, 3]],
    vertical: [[3, 0, 3, 6]],
    dots: [],
};
