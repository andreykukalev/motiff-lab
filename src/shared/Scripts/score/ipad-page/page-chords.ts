// «Аккорды по кругу» over the notes (brief 4.4.15; canvas B-49): while the round sounds, the name of each chord over the
// bar where it is struck, and «без имени» over a bar whose chord the app does not name. It is the app's layer, never
// part of the engraving: marks laid over the pages (Web/score.css `.round-chord`), a guess by their dashed outline, the
// musician's own in their hand, the one sounding now filled, placed again whenever the pages are laid out and engraving nothing. Swift's PolkaChordRound
// owns what is shown and which chord sounds (music-core names the chords, `playback.chords`); this only puts each over
// its bar, on nothing printed or written there (../lead-label.ts, E-chords-14). Hidden while sight-reading (score.css),
// as the place's other marks.
import { token } from "../../layout/tokens.js";
import { spotByBar } from "../lead-label.js";
import type { Rect } from "../page-reader.js";
import { overlayMark } from "../playheads.js";
import type { PageCommands } from "../page-contract.js";
import type { PageRoundChord } from "../page-tool-marks.js";
import type { ScoreBar, ScoreGeometry } from "../score-geometry.js";
import { boxesOf, pageOf, printedOn, roomRound } from "./page-phrase-places.js";
import { placePhrases } from "./page-phrases.js";
import { state } from "./page-state.js";

const CHORD_CLASS = "round-chord";

let shown: PageRoundChord[] = [];

/** Where each of the marks shown stands on these pages among the signs drawn, by its bar's start: the chord that sounds moves on without looking for them again. */
let spots: { geometry: ScoreGeometry; names: string; at: Map<number, { left: number; top: number }> } | null = null;

/**
 * The round's marks to show: each { tick, text, kind, now } in the piece's ticks; none takes them away. Other names than
 * those shown are placed with all the signs, which are placed again once a font they are the first to need has loaded
 * (page-phrases.ts `placePhrases`). Answers how many it placed.
 */
export function chords({ marks }: Parameters<PageCommands["chords"]>[0]): number {
    const had = namesOf(shown);
    shown = marks ?? [];
    if (shown.length === 0 || namesOf(shown) === had) {
        return placeChords();
    }
    placePhrases();
    return document.querySelectorAll(`body > .${CHORD_CLASS}`).length;
}

/** What the marks say and where: all of a mark that its spot follows. */
function namesOf(marks: readonly PageRoundChord[]): string {
    return JSON.stringify(marks.map(({ tick, text, kind }) => [tick, text, kind]));
}

/** The pages were laid out or the signs on them drawn again (page-phrases.ts `placePhrases`): the marks look for their spots anew. */
export function placeChordsAmongSigns(): void {
    spots = null;
    placeChords();
}

/** Puts the marks over their bars where those are on the pages now, each on nothing printed or written; none for one with no room. */
function placeChords(): number {
    for (const old of document.querySelectorAll(`body > .${CHORD_CLASS}`)) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null || shown.length === 0) {
        return 0;
    }
    const drawn = shown.flatMap((mark) => {
        const bar = geometry.barAt(mark.tick);
        return bar === undefined ? [] : [{ tick: mark.tick, bar, element: elementOf(mark) }];
    });
    const names = namesOf(shown);
    if (spots?.geometry !== geometry || spots.names !== names) {
        spots = { geometry, names, at: spotsOf(geometry, drawn) };
    }
    let placed = 0;
    for (const { tick, element } of drawn) {
        const at = spots.at.get(tick);
        if (at === undefined) {
            element.remove();
            continue;
        }
        element.style.left = `${at.left}px`;
        element.style.top = `${at.top}px`;
        placed += 1;
    }
    return placed;
}

/** A mark made and on the page, not yet in its place. */
function elementOf(mark: PageRoundChord): HTMLElement {
    const element = overlayMark(CHORD_CLASS);
    element.textContent = mark.text;
    element.dataset.kind = mark.kind;
    if (mark.now) {
        element.dataset.now = "";
    }
    element.hidden = false;
    document.body.append(element);
    return element;
}

/** A spot for each mark in the piece's order: at its bar's left, a small space above its staves and its ink, else the nearest clear one by the bar. */
function spotsOf(geometry: ScoreGeometry, marks: readonly { tick: number; bar: ScoreBar; element: HTMLElement }[]): Map<number, { left: number; top: number }> {
    const measure = (name: string): number => Number.parseFloat(token(`polka-${name}`)) || 0;
    const seen = new Map<number, Rect[]>();
    const written = boxesOf(document.querySelectorAll("body > :is(.phrase-sign, .label-sign, .head-mark, .lead-bar-label, .check-flag, .try-plate)"));
    const at = new Map<number, { left: number; top: number }>();
    for (const { tick, bar, element } of marks) {
        const { offsetWidth: width, offsetHeight: height } = element;
        const { ceiling, floor, printed } = roomRound(geometry, bar, seen);
        const words = { bar, width, height, clear: measure("space-2xs"), ceiling, floor, page: pageOf(bar) ?? { left: -Infinity, right: Infinity } };
        const home = { left: bar.left, top: Math.min(bar.top, bar.ink.top) - measure("space-xs") - height };
        const spot = spotByBar(words, home, [...printedOn(bar, seen), ...printed, ...written], -1);
        if (spot !== undefined) {
            at.set(tick, spot);
            written.push({ left: spot.left, top: spot.top, right: spot.left + width, bottom: spot.top + height });
        }
    }
    return at;
}
