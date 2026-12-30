// The signs of the labels of приёмы on the iPad's score page (kit «Полка», «Метки приёмов»; canvas T-01, T-02; brief
// 4.11.10), drawn over the pages, never by engraving them again: above the start of each labelled place the kit's tag
// icon and the musician's words by hand, in pencil (Scripts/score/label-signs.ts places them clear of what is printed
// and of the phrases' signs, their targets clear of the phrases' targets). A tap on a sign names its place to Swift with
// where the sign is (page-taps.ts posts `labelMark`), in a touch target of its own that the place layer leaves alone; and each drawing tells Swift where the
// targets stand (`labelSpots`), so that VoiceOver's elements lie over the signs. The words («перелёт левой · сексты
// +1») and what a screen reader says are Swift's. Nothing here changes the selection or the labels.
import type { Rect } from "../page-reader.js";
import type { PageCommands, PageLabelSpot } from "../page-contract.js";
import type { PageLabelMark } from "../page-sign-marks.js";
import { type LabelAround, type LabelSizes, type PlacedLabel, meet, nameBeside, placeLabel, takesName } from "../label-signs.js";
import { targetOver } from "../phrase-signs.js";
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import { token } from "../../layout/tokens.js";
import { endAnchor, onsetOf, printedAbove, printedOn, startAnchor, stavesAbove, systemRight } from "./page-phrase-places.js";
import { cutTo, moveTo } from "./page-phrase-elements.js";
import { moveName, phraseNames, phraseSignBoxes, phraseStrokeBoxes, phraseTargetBoxes, placePhrases } from "./page-phrases.js";
import { isLed, putBack } from "./page-label-carry.js";
import { post, state } from "./page-state.js";

/** Everything this module draws on the page. */
const DRAWN = "body > .label-sign, body > button.label-mark";

let labels: PageLabelMark[] = [];

/**
 * The labelled places, each { onset, end, text, label }, drawn where they start; none draws none. The phrases' signs
 * are drawn again too: a name moved for a label's icon is whole again without it. Answers how many signs take a tap.
 */
export function labelMarks({ labels: given }: Parameters<PageCommands["labelMarks"]>[0]): number {
    labels = [...(given ?? [])].sort((a, b) => a.onset - b.onset);
    placePhrases();
    return document.querySelectorAll("body > button.label-mark").length;
}

function sizes(): LabelSizes {
    const measure = (name: string): number => Number.parseFloat(token(name)) || 0;
    return {
        right: measure("polka-measure-phrase-number-right"), above: measure("polka-measure-label-sign-above"),
        numberAbove: measure("polka-measure-phrase-number-above"), number: measure("polka-measure-phrase-number"), icon: measure("polka-measure-label-sign-icon"),
        gap: measure("polka-space-sm"), target: measure("h-touch"),
    };
}

/** What is printed on a bar's system and on the one above it, whose lowest notes hang where a sign in an upper row comes. */
function aroundOn(geometry: ScoreGeometry, bar: ScoreBar, seen: Map<number, Rect[]>): Rect[] {
    return [...printedOn(bar, seen), ...printedAbove(geometry, bar, seen)];
}

/** Where the staves of the system above a bar end, 0 with none over it: the page's top. */
function ceilingOver(geometry: ScoreGeometry, bar: ScoreBar, staffTop: number): number {
    return Math.max(0, ...stavesAbove(geometry, bar).map(({ bottom }) => bottom).filter((bottom) => bottom <= staffTop));
}

/**
 * How far a sign may stand for a place that starts on `system`: to where the sign of what follows its end starts, or,
 * when it goes on after the system, into the page's margin by a touch target, as a number at the system's end does.
 */
function endOn(geometry: ScoreGeometry, system: number, end: number, measures: LabelSizes): number {
    const anchor = endAnchor(geometry, end);
    return anchor?.system === system ? anchor.x + measures.right : systemRight(geometry, system) + measures.target;
}

/**
 * The names once those that reach under the icon `placed` gave way to it; their numbers' `targets` give up the same room. A
 * name keeps clear of its own system's print (`around`); one that came down between close systems, of what is `low` too.
 */
function namesBeside(placed: PlacedLabel, names: ReturnType<typeof phraseNames>, around: Pick<LabelAround, "printed" | "written">, low: Rect[], targets: Rect[], limit: number, measures: LabelSizes): ReturnType<typeof phraseNames> {
    const reach = { ...placed.target, right: placed.left + placed.width };
    return names.flatMap((each) => {
        if (!meet(each.box, reach)) {
            return [each];
        }
        const ink = nameBeside(each.ink, placed, each.low ? { ...around, printed: [...around.printed, ...low] } : around, limit, measures.gap);
        // With less room than its line is high it would show no letter, as where its phrase drew it.
        const box = ink === null || ink.right - ink.left < each.box.bottom - each.box.top ? null : { ...each.box, left: ink.left, right: ink.right };
        const right = box !== null && box.left === each.box.left ? box.right : each.box.left;
        for (const target of targets.filter((other) => takesName(other, each.box))) {
            target.right = Math.min(target.right, Math.max(right, target.left + measures.target));
        }
        moveName(each, box, right, measures.target);
        return box === null ? [] : [{ ...each, box, ink: { ...each.ink, left: box.left, right: box.right } }];
    });
}

/** A sign where the musician led it: its left end over its tick, inside its system, as high over it as it was; null for one the page puts. */
function ledSign(geometry: ScoreGeometry, { sign }: PageLabelMark, width: number, height: number, target: number): PlacedLabel | null {
    const over = sign === undefined ? undefined : geometry.playhead(sign.tick, onsetOf);
    if (sign === undefined || over === undefined) {
        return null;
    }
    const { bar } = over;
    const system = geometry.systems[bar.system];
    const left = Math.max(system.left, Math.min(over.x, system.right - width));
    const top = Math.max(0, (bar.staves[0]?.top ?? bar.top) - sign.above / 100 * (bar.staves[0]?.space ?? (bar.bottom - bar.top) / 8));
    return { left, top, width, target: targetOver(left, width, top + height / 2, target) };
}

/**
 * Draws the signs again where the places are now (the page laid out, the phrases' signs drawn again). In three passes,
 * so the page is laid out once for all the signs (docs/performance.md): every sign is made, then all are measured with
 * what is printed and written round them, then each is placed and gets its touch target. The kit's tag icon before
 * the words is the stylesheet's (Web/score.css, `--polka-icon-mtag`). Posts where the signs' targets are.
 * One the musician led to its place (`sign`) stands there, before the others, which keep clear of it.
 */
export function placeLabels(): void {
    putBack();
    for (const old of document.querySelectorAll(DRAWN)) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null) {
        return;
    }
    const made = labels.flatMap((label) => {
        const start = startAnchor(geometry, label.onset);
        if (start === null) {
            return [];
        }
        const sign = document.createElement("span");
        sign.className = isLed(label) ? "label-sign led" : "label-sign";
        sign.dataset.onset = String(label.onset);
        sign.dataset.end = String(label.end);
        sign.setAttribute("aria-hidden", "true");
        const words = document.createElement("span");
        words.textContent = label.text;
        sign.append(words);
        document.body.append(sign);
        return [{ label, start, sign }];
    });
    const measures = sizes();
    const printed = new Map<number, Rect[]>();
    // What a sign keeps clear of beside the printed marks: the phrases' signs and the signs placed before it; and
    // its target of the phrases' targets and of the targets before it.
    const written = phraseSignBoxes();
    let names = phraseNames();
    const strokes = phraseStrokeBoxes();
    const targets = phraseTargetBoxes();
    const measured = made.map((each) => ({ ...each, width: each.sign.offsetWidth, height: each.sign.offsetHeight, marks: aroundOn(geometry, each.start.bar, printed) }));
    const spots: PageLabelSpot[] = [];
    for (const { label, start, sign, width, height, marks } of measured.sort((one, other) => Number(other.label.sign !== undefined) - Number(one.label.sign !== undefined))) {
        const anchor = {
            x: start.x, staffTop: start.staffTop, bar: start.limit, limit: systemRight(geometry, start.system),
            end: endOn(geometry, start.system, label.end, measures), ceiling: ceilingOver(geometry, start.bar, start.staffTop),
        };
        const around = { printed: marks, written, names: names.map(({ box }) => box), targets };
        const placed = ledSign(geometry, label, width, height, measures.target) ?? placeLabel(anchor, width, height, around, measures);
        if (placed.movesNames === true) {
            names = namesBeside(placed, names, { written, printed: printedOn(start.bar, printed) }, [...strokes, ...printedAbove(geometry, start.bar, printed)], targets, anchor.limit, measures);
        }
        moveTo(sign, placed.left, placed.top);
        if (placed.width < width) {
            cutTo(sign, placed.width);
        }
        written.push({ left: placed.left, top: placed.top, right: placed.left + placed.width, bottom: placed.top + height });
        targets.push(placed.target);
        spots.push({ onset: label.onset, end: label.end, ...placed.target });
        const button = document.createElement("button");
        button.type = "button";
        button.className = "label-mark";
        button.setAttribute("aria-label", label.label);
        button.dataset.onset = String(label.onset);
        button.dataset.end = String(label.end);
        button.style.left = `${placed.target.left}px`;
        button.style.top = `${placed.target.top}px`;
        button.style.width = `${placed.target.right - placed.target.left}px`;
        button.style.height = `${placed.target.bottom - placed.target.top}px`;
        document.body.append(button);
    }
    post({ labelSpots: spots });
}
