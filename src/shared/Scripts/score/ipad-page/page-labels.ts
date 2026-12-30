// The signs of the labels of приёмы on the iPad's score page (kit «Полка», «Метки приёмов»; canvas T-01, T-02; brief
// 4.11.10), drawn over the pages, never by engraving them again: above the start of each labelled place the kit's tag
// icon and the musician's words by hand, in pencil (Scripts/score/label-signs.ts places them clear of what is printed;
// the phrases' signs stand over them). A tap on a sign names its place to Swift with
// where the sign is (page-taps.ts posts `labelMark`), in a touch target of its own that the place layer leaves alone; and each drawing tells Swift where the
// targets stand (`labelSpots`), so that VoiceOver's elements lie over the signs. The words («перелёт левой · сексты
// +1») and what a screen reader says are Swift's. Nothing here changes the selection or the labels.
import type { Rect } from "../page-reader.js";
import type { PageCommands, PageLabelSpot } from "../page-contract.js";
import type { PageLabelMark } from "../page-sign-marks.js";
import { type LabelSizes, type PlacedLabel, placeLabel } from "../label-signs.js";
import { targetOver } from "../phrase-signs.js";
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import { token } from "../../layout/tokens.js";
import { engravedOn, onsetOf, startAnchor, systemRight } from "./page-phrase-places.js";
import { button, cutTo, moveTo } from "./page-phrase-elements.js";
import { placePhrases } from "./page-phrases.js";
import { isLed, putBack } from "./page-label-carry.js";
import type { LabelOver } from "./page-sign-drawing.js";
import { post, state } from "./page-state.js";

/** Everything this module draws on the page. */
const DRAWN = "body > .label-sign, body > button.label-mark";

let labels: PageLabelMark[] = [];

/**
 * The labelled places, each { onset, end, text, label }, drawn where they start; none draws none. The phrases' signs
 * are drawn again too: they stand over the labels'. Answers how many signs take a tap.
 */
export function labelMarks({ labels: given }: Parameters<PageCommands["labelMarks"]>[0]): number {
    labels = [...(given ?? [])].sort((a, b) => a.onset - b.onset);
    placePhrases();
    return document.querySelectorAll("body > button.label-mark").length;
}

function sizes(): LabelSizes {
    const measure = (name: string): number => Number.parseFloat(token(name)) || 0;
    return {
        right: measure("polka-measure-phrase-number-right"), above: measure("polka-measure-label-sign-above"), icon: measure("polka-measure-label-sign-icon"),
        gap: measure("polka-space-sm"), target: measure("h-touch"),
    };
}

/** A sign where the musician led it: its left end over its tick, inside its system, as high over it as it was; null for one the page puts. */
function ledSign(geometry: ScoreGeometry, { sign }: PageLabelMark, width: number, height: number, target: number): (PlacedLabel & { bar: ScoreBar }) | null {
    const over = sign === undefined ? undefined : geometry.playhead(sign.tick, onsetOf);
    if (sign === undefined || over === undefined) {
        return null;
    }
    const { bar } = over;
    const system = geometry.systems[bar.system];
    const left = Math.max(system.left, Math.min(over.x, system.right - width));
    const top = Math.max(0, (bar.staves[0]?.top ?? bar.top) - sign.above / 100 * (bar.staves[0]?.space ?? (bar.bottom - bar.top) / 8));
    return { left, top, width, target: targetOver(left, width, top + height / 2, target), bar };
}

/**
 * Draws the signs again where the places are now, before the phrases' signs, which stand over them. In three passes,
 * so the page is laid out once for all the signs (docs/performance.md): every sign is made, then all are measured with
 * what is printed round them (`seen`), then each is placed and gets its touch target. The kit's tag icon before
 * the words is the stylesheet's (Web/score.css, `--polka-icon-mtag`). Posts where the signs' targets are; answers where the signs stand.
 * One the musician led to its place (`sign`) stands there, before the others, which keep clear of it.
 */
export function placeLabels(seen: Map<number, Rect[]>): LabelOver[] {
    putBack();
    for (const old of document.querySelectorAll(DRAWN)) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null) {
        return [];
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
    const measured = made.map((each) => ({ ...each, width: each.sign.offsetWidth, height: each.sign.offsetHeight, marks: engravedOn(each.start.bar, seen) }));
    const placedOver: LabelOver[] = [];
    const spots: PageLabelSpot[] = [];
    for (const { label, start, sign, width, height, marks } of measured.sort((one, other) => Number(other.label.sign !== undefined) - Number(one.label.sign !== undefined))) {
        const anchor = { x: start.x, staffTop: start.staffTop, bar: start.limit, limit: systemRight(geometry, start.system) };
        const before = placedOver.filter((other) => other.system === start.system).map((other) => other.target);
        const placed = ledSign(geometry, label, width, height, measures.target) ?? { ...placeLabel(anchor, width, height, marks, before, measures), bar: start.bar };
        moveTo(sign, placed.left, placed.top);
        if (placed.width < width) {
            cutTo(sign, placed.width);
        }
        placedOver.push({ system: placed.bar.system, bar: placed.bar, target: placed.target, box: { left: placed.left, top: placed.top, right: placed.left + placed.width, bottom: placed.top + height } });
        spots.push({ onset: label.onset, end: label.end, ...placed.target });
        const press = button("label-mark", placed.target, label.label);
        press.dataset.onset = String(label.onset);
        press.dataset.end = String(label.end);
    }
    post({ labelSpots: spots });
    return placedOver;
}
