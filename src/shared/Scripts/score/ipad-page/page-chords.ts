// «Аккорды по кругу» over the notes (brief 4.4.15; canvas B-49): while the round sounds, the name of each chord over the
// bar where it is struck, and «без имени» over a bar whose chord the app does not name. It is the app's layer, never
// part of the engraving: marks laid over the pages (Web/score.css `.round-chord`), a guess by their dashed outline, the
// one sounding now filled, placed again whenever the pages are laid out and engraving nothing. Swift's PolkaChordRound
// owns what is shown and which chord sounds (music-core names the chords, `playback.chords`); this only puts each over
// its bar. Hidden while sight-reading (score.css) and in focus, as the place's other marks.
import { overlayMark } from "../playheads.js";
import type { PageCommands } from "../page-contract.js";
import type { PageRoundChord } from "../page-tool-marks.js";
import { state } from "./page-state.js";

const CHORD_CLASS = "round-chord";

let shown: PageRoundChord[] = [];

/** The round's marks to show: each { tick, text, kind, now } in the piece's ticks; none takes them away. Answers how many it placed. */
export function chords({ marks }: Parameters<PageCommands["chords"]>[0]): number {
    shown = marks ?? [];
    return placeChords();
}

/** Puts the marks over their bars where those are on the pages now: at the bar's left, above its staves and its ink; none in focus. */
export function placeChords(): number {
    for (const old of document.querySelectorAll(`body > .${CHORD_CLASS}`)) {
        old.remove();
    }
    const geometry = state.geometry;
    if (geometry === null || state.focus) {
        return 0;
    }
    let placed = 0;
    for (const mark of shown) {
        const bar = geometry.barAt(mark.tick);
        if (bar === undefined) {
            continue;
        }
        const element = overlayMark(CHORD_CLASS);
        element.textContent = mark.text;
        element.dataset.kind = mark.kind;
        if (mark.now) {
            element.dataset.now = "";
        }
        element.style.left = `${bar.left}px`;
        element.style.top = `${Math.min(bar.top, bar.ink.top)}px`;
        element.hidden = false;
        document.body.append(element);
        placed += 1;
    }
    return placed;
}
