// The signs of the labels of приёмы on the iPad's score page (kit «Полка», «Метки приёмов»; canvas T-01, T-02; brief
// 4.11.10), drawn over the pages, never by engraving them again: above the start of each labelled place the kit's tag
// icon and the musician's words by hand, in pencil (Scripts/score/label-signs.ts places them clear of what is printed
// and of the phrases' signs). A tap on a sign names its place to Swift with where the sign is (page-taps.ts posts
// `labelMark`), in a touch target of its own that the place layer leaves alone. The words («перелёт левой · сексты
// +1») and what a screen reader says are Swift's. Nothing here changes the selection or the labels.
import type { Rect } from "../page-reader.js";
import type { PageCommands, PageLabelMark } from "../page-contract.js";
import { type LabelSizes, placeLabel } from "../label-signs.js";
import { token } from "../../layout/tokens.js";
import { phraseSignBoxes, printedOn, startAnchor } from "./page-phrases.js";
import { state } from "./page-state.js";

/** The kit's icon `mtag` (design/polka/icons/mtag.svg), drawn in the sign's colour. */
const TAG = '<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round">'
    + '<path d="M4 4h8l8 8-8 8-8-8z"/><circle cx="8.5" cy="8.5" r="1.4" fill="currentColor"/></svg>';

/** Everything this module draws on the page. */
const DRAWN = "body > .label-sign, body > button.label-mark";

let labels: PageLabelMark[] = [];

/**
 * The labelled places, each { onset, end, text, label }, drawn where they start; none draws none. Answers how many
 * signs take a tap.
 */
export function labelMarks({ labels: given }: Parameters<PageCommands["labelMarks"]>[0]): number {
    labels = [...(given ?? [])].sort((a, b) => a.onset - b.onset);
    placeLabels();
    return document.querySelectorAll("body > button.label-mark").length;
}

function sizes(): LabelSizes {
    const measure = (name: string): number => Number.parseFloat(token(name)) || 0;
    return {
        right: measure("polka-measure-phrase-number-right"), above: measure("polka-measure-label-sign-above"),
        gap: measure("polka-space-sm"), target: measure("h-touch"),
    };
}

/** Draws the signs again where the places are now (the page laid out, the phrases' signs drawn again). */
export function placeLabels(): void {
    for (const old of document.querySelectorAll(DRAWN)) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null) {
        return;
    }
    const measures = sizes();
    const printed = new Map<number, Rect[]>();
    // What a sign keeps clear of beside the printed marks: the phrases' signs and the signs drawn before it.
    const written = phraseSignBoxes();
    for (const label of labels) {
        const start = startAnchor(geometry, label.onset);
        if (start === null) {
            continue;
        }
        const sign = document.createElement("span");
        sign.className = "label-sign";
        sign.setAttribute("aria-hidden", "true");
        sign.innerHTML = TAG;
        const words = document.createElement("span");
        words.textContent = label.text;
        sign.append(words);
        document.body.append(sign);
        const system = geometry.bars.filter((bar) => bar.system === start.system);
        const limit = Math.max(start.limit, ...system.map((bar) => bar.right));
        const placed = placeLabel({ x: start.x, staffTop: start.staffTop, limit }, sign.offsetWidth, sign.offsetHeight, [...printedOn(start.bar, printed), ...written], measures);
        sign.style.left = `${placed.left}px`;
        sign.style.top = `${placed.top}px`;
        written.push({ left: placed.left, top: placed.top, right: placed.left + sign.offsetWidth, bottom: placed.top + sign.offsetHeight });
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
}
