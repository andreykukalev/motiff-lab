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
    /** The lines between octaves. */
    hair: string;
    /** The lines of the beats, and what is between the line of the sound and the keys. */
    line: string;
    barLine: string;
    right: string;
    left: string;
    /** The left hand's colour for letters: a name beside its lane. */
    leftText: string;
    /** The sound's cursor: nothing else here is this colour. */
    playhead: string;
    keyWhite: string;
    keyBlack: string;
    /** A key that sounds, the whole of it. */
    keyOn: string;
    /** The frame of the note chosen to be changed, and the plate beside it with its shadow. */
    brass: string;
    plateShadow: string;
    /** The text styles: the bars' numbers, the rhythm's beats, and the notes' names inside their lanes and beside them. */
    numberFont: string;
    beatFont: string;
    nameFont: string;
    nameBesideFont: string;
    plateFont: string;
    plateQuietFont: string;
}

/** The measures the page takes from the tokens, in pixels, with what it uses before they are read. */
export interface RollMeasures {
    /** What a finger needs (`size.touch-min`). */
    touch: number;
    /** The height of a note's name (`space.lg`): a lane lower than this has it beside it. */
    fitMargin: number;
    /** The lanes' (tools/polka/kit-measures.json, `lane-*`): the gap over a lane, its corners, a name's gap, the numbers of the bars and the names inside the lanes. */
    laneGap: number;
    laneRadius: number;
    laneNameGap: number;
    laneNumber: number;
    /** A view narrower than this is half the screen's. */
    laneHalfUnder: number;
    /** What «Авто» keeps to: the lowest sixteenth (`size.fall-bar-min`) and the seconds seen ahead (`behavior.fall-ahead-*`). */
    sixteenth: number;
    aheadMin: number;
    aheadMax: number;
    /** From how far a finger leads the lanes; nearer, it is a tap (`behavior.fall-drag`). */
    drag: number;
    /** How far round a lane a tap is still its own (`behavior.touch-catch`, as round a button). */
    laneReach: number;
    /** The keyboard from the line of the sound down, the gap to its keys (`size.fall-key-gap`, half of it in half the screen) and their corners. */
    keyboard: number;
    keyGap: number;
    keyRadius: number;
    /** The cursor's line, standing and held, and its head. */
    soundLine: number;
    soundLineHeld: number;
    headWidth: number;
    headHeight: number;
    /** The rhythm's (`lane-rhythm-*`): a hand's line, between the two and over them, before the bars, a stroke's corners, the bridge's width. */
    rhythmRow: number;
    rhythmBetween: number;
    rhythmOver: number;
    rhythmGutter: number;
    rhythmStroke: number;
    rhythmBridge: number;
    /** The notes changed by hand (`lane-edit-*`): the rim's line, and the line, the dashes and the strength of a lane as written. */
    editRimLine: number;
    editGhostLine: number;
    editGhostDash: number;
    editGhostFaint: number;
}

export const palette: RollPalette = {
    paper: "", ink: "", muted: "", ground: "", hair: "", line: "", barLine: "", right: "", left: "", leftText: "", playhead: "",
    keyWhite: "", keyBlack: "", keyOn: "", brass: "", plateShadow: "",
    numberFont: "", beatFont: "", nameFont: "", nameBesideFont: "", plateFont: "", plateQuietFont: "",
};

export const measures: RollMeasures = {
    touch: 44, fitMargin: 16,
    laneGap: 4, laneRadius: 6, laneNameGap: 5, laneNumber: 16, laneHalfUnder: 700, drag: 10, laneReach: 14,
    sixteenth: 20, aheadMin: 4, aheadMax: 6,
    keyboard: 104, keyGap: 10, keyRadius: 4,
    soundLine: 3, soundLineHeld: 3.5, headWidth: 18, headHeight: 13,
    rhythmRow: 52, rhythmBetween: 34, rhythmOver: 43, rhythmGutter: 62, rhythmStroke: 7, rhythmBridge: 8,
    editRimLine: 1.8, editGhostLine: 1.6, editGhostDash: 4, editGhostFaint: 0.75,
};

/** The token each measure is. */
const MEASURE_TOKENS: Record<keyof RollMeasures, string> = {
    touch: "size-touch-min", fitMargin: "space-lg",
    laneGap: "measure-lane-gap", laneRadius: "measure-lane-radius", laneNameGap: "measure-lane-name-gap",
    laneNumber: "measure-lane-number", laneHalfUnder: "measure-lane-half-under", drag: "behavior-fall-drag", laneReach: "behavior-touch-catch",
    sixteenth: "size-fall-bar-min", aheadMin: "behavior-fall-ahead-min", aheadMax: "behavior-fall-ahead-max",
    keyboard: "measure-keyboard-height", keyGap: "size-fall-key-gap", keyRadius: "radius-xs",
    soundLine: "measure-lane-sound-line", soundLineHeld: "measure-playhead-line-dragged",
    headWidth: "measure-playhead-head-width", headHeight: "measure-playhead-head-height",
    rhythmRow: "measure-lane-rhythm-row", rhythmBetween: "measure-lane-rhythm-between", rhythmOver: "measure-lane-rhythm-over",
    rhythmGutter: "measure-lane-rhythm-gutter", rhythmStroke: "measure-lane-rhythm-stroke", rhythmBridge: "measure-lane-rhythm-bridge",
    editRimLine: "measure-lane-edit-rim-line", editGhostLine: "measure-lane-edit-ghost-line", editGhostDash: "measure-lane-edit-ghost-dash", editGhostFaint: "measure-lane-edit-ghost-faint",
};

/** Reads the palette and the measures from the tokens. */
export function readPalette(element: Element): void {
    const t = (name: string): string => token(`polka-${name}`, element);
    for (const name of Object.keys(MEASURE_TOKENS) as (keyof RollMeasures)[]) {
        measures[name] = Number.parseFloat(t(MEASURE_TOKENS[name])) || measures[name];
    }
    readColours(t, document.documentElement.getAttribute("data-polka-theme") === "dark");
}

function readColours(t: (name: string) => string, dark: boolean): void {
    const p = palette;
    p.paper = t("color-paper");
    p.ink = t("color-ink");
    p.muted = t("color-text-muted");
    p.ground = t("color-surface-2");
    p.hair = t("color-hair");
    p.line = t("color-line");
    p.barLine = t("color-control-border");
    p.right = p.ink;
    p.left = t("measure-lane-left");
    p.leftText = t("color-brass-text");
    p.playhead = t("color-playhead");
    // The keyboard is light in both themes (kit rules: «клавиатура светлая»): its white keys take the lighter of the
    // page and the ink, which the dark theme swaps, and its black keys and what is written on the keys the darker.
    p.keyWhite = dark ? p.ink : p.paper;
    p.keyBlack = dark ? p.paper : p.ink;
    p.keyOn = t("color-key-on");
    p.brass = t("color-brass");
    p.plateShadow = t("measure-divide-shadow");
    p.numberFont = `700 ${measures.laneNumber}px ${t("font-ui")}`;
    p.beatFont = t("type-tempo-share");
    p.nameFont = `600 ${measures.laneNumber}px ${t("font-ui")}`;
    p.nameBesideFont = t("type-label");
    p.plateFont = t("type-label-cue");
    p.plateQuietFont = t("type-caption");
}

/** The most pixels WebKit gives a canvas on an iPad; past it the canvas stays blank. */
const MOST_PIXELS = 4096 * 4096;

/** Sizes a canvas for the device's pixel ratio, less for one too large for it, and returns a context drawing in CSS pixels. */
export function prepare(canvas: HTMLCanvasElement, width: number, height: number): CanvasRenderingContext2D {
    const ratio = Math.min(window.devicePixelRatio || 1, Math.sqrt(MOST_PIXELS / Math.max(width * height, 1)));
    const pixelWidth = Math.floor(width * ratio);
    const pixelHeight = Math.floor(height * ratio);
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
