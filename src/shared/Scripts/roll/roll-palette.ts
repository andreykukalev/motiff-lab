// The colours, text styles and measures of the lanes and of the two hands' rhythm: the tokens of the kit «Полка»
// (`--polka-*`, design/polka through polka-tokens.css), read when they draw so they follow the theme (kit rules, «Весь
// холст в виде «Лист на пюпитре»»: «правая рука чернилами, левая латунью, клавиатура светлая»). The sound's cursor is
// the one `playhead` red. One palette for the page: the falling notes and the rhythm read it; only readPalette writes it.

import { token } from "../layout/tokens.js";

/** The colours, as readPalette last read them from the tokens. */
export interface RollPalette {
    paper: string;
    ink: string;
    muted: string;
    /** The quiet ground: the black keys' columns behind the lanes, the rhythm's two lines. */
    ground: string;
    /** The lines from the keys' edges between B and C, E and F. */
    hair: string;
    barLine: string;
    right: string;
    left: string;
    /** The line along a stroke of the left hand, which tells it by more than its colour (WCAG 2.2, 1.4.1). */
    leftMark: string;
    /** The sound's cursor: nothing else here is this colour. */
    playhead: string;
    keyWhite: string;
    keyBlack: string;
    keyBorder: string;
    /** A name on a white key, which is light in both themes. */
    keyName: string;
    /** A key a lane touches, and its border. */
    keyDown: string;
    keyDownBorder: string;
    /** The dash on a key touched, by the hand that takes it. */
    keyRight: string;
    keyLeft: string;
    /** The text styles: the bars' numbers and the middle C, and the notes' names. */
    numberFont: string;
    nameFont: string;
}

/** The measures the page takes from the tokens, in pixels, with what it uses before they are read. */
export interface RollMeasures {
    /** What a finger needs (`size.touch-min`). */
    touch: number;
    /** The rhythm's corners (`radius.xs`). */
    knobRadius: number;
    /** The room beside the rhythm's names (`space.lg`). */
    fitMargin: number;
    /** The lanes' (tools/polka/kit-measures.json, `lane-*`): the gap over a lane, its corners, the left hand's line; a name's gap, its outline and the white key it needs; the margin the bars' numbers stand in, and in a view narrower than `wideFrom`. */
    laneGap: number;
    laneRadius: number;
    laneMark: number;
    laneNameGap: number;
    laneNameOutline: number;
    laneNameKey: number;
    laneMargin: number;
    laneMarginNarrow: number;
    wideFrom: number;
    /** What «Авто» keeps to: the lowest sixteenth (`size.fall-bar-min`) and the seconds seen ahead (`behavior.fall-ahead-*`). */
    sixteenth: number;
    aheadMin: number;
    aheadMax: number;
    /** How far round a lane a tap is still its own (`size.hit-notehead`, as round a notehead). */
    laneReach: number;
    keyboard: number;
    keyDash: number;
    keyDownBorder: number;
    /** The cursor's line, standing and held, and its head. */
    soundLine: number;
    soundLineHeld: number;
    headWidth: number;
    headHeight: number;
}

export const palette: RollPalette = {
    paper: "", ink: "", muted: "", ground: "", hair: "", barLine: "", right: "", left: "", leftMark: "", playhead: "",
    keyWhite: "", keyBlack: "", keyBorder: "", keyName: "", keyDown: "", keyDownBorder: "", keyRight: "", keyLeft: "",
    numberFont: "", nameFont: "",
};

export const measures: RollMeasures = {
    touch: 44, knobRadius: 4, fitMargin: 16,
    laneGap: 3, laneRadius: 4, laneMark: 1.6, laneNameGap: 6, laneNameOutline: 4, laneNameKey: 40,
    laneMargin: 32, laneMarginNarrow: 20, wideFrom: 1024, laneReach: 22,
    sixteenth: 20, aheadMin: 4, aheadMax: 6,
    keyboard: 92, keyDash: 6, keyDownBorder: 2,
    soundLine: 2.5, soundLineHeld: 3.5, headWidth: 18, headHeight: 13,
};

/** The token each measure is. */
const MEASURE_TOKENS: Record<keyof RollMeasures, string> = {
    touch: "size-touch-min", knobRadius: "radius-xs", fitMargin: "space-lg",
    laneGap: "measure-lane-gap", laneRadius: "measure-lane-radius",
    laneMark: "measure-lane-mark", laneNameGap: "measure-lane-name-gap",
    laneNameOutline: "measure-lane-name-outline", laneNameKey: "measure-lane-name-key", laneMargin: "measure-lane-margin",
    laneMarginNarrow: "space-xl", wideFrom: "measure-panel-wide-from", laneReach: "size-hit-notehead",
    sixteenth: "size-fall-bar-min", aheadMin: "behavior-fall-ahead-min", aheadMax: "behavior-fall-ahead-max",
    keyboard: "measure-keyboard-height", keyDash: "measure-key-dash", keyDownBorder: "measure-selected-border",
    soundLine: "measure-sound-line", soundLineHeld: "measure-playhead-line-dragged",
    headWidth: "measure-playhead-head-width", headHeight: "measure-playhead-head-height",
};

/** Reads the palette and the measures from the tokens. */
export function readPalette(element: Element): void {
    const t = (name: string): string => token(`polka-${name}`, element);
    readColours(t, document.documentElement.getAttribute("data-polka-theme") === "dark");
    for (const name of Object.keys(MEASURE_TOKENS) as (keyof RollMeasures)[]) {
        measures[name] = Number.parseFloat(t(MEASURE_TOKENS[name])) || measures[name];
    }
}

function readColours(t: (name: string) => string, dark: boolean): void {
    const p = palette;
    p.paper = t("color-paper");
    p.ink = t("color-ink");
    p.muted = t("color-text-muted");
    p.ground = t("color-surface-2");
    p.hair = t("color-hair");
    p.barLine = t("color-line");
    p.right = p.ink;
    p.left = t("measure-lane-left");
    p.leftMark = t("color-on-ledge");
    p.playhead = t("color-playhead");
    // The keyboard is light in both themes (kit rules: «клавиатура светлая»): its white keys take the lighter of the
    // page and the ink, which the dark theme swaps, and its black keys and what is written on the keys the darker.
    p.keyWhite = dark ? p.ink : p.paper;
    p.keyBlack = dark ? p.paper : p.ink;
    p.keyBorder = t("color-border-soft");
    p.keyName = dark ? t("color-surface-3") : p.muted;
    p.keyDown = t("color-brass");
    p.keyDownBorder = t("color-edge");
    p.keyRight = p.keyBlack;
    p.keyLeft = t("measure-lane-left-key");
    p.numberFont = t("type-shelf-label");
    p.nameFont = t("type-label-sm");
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
