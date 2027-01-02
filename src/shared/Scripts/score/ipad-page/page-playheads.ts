// The sound's cursor on the iPad's score page (kit «Курсор звука, место и что звучит», 17.12): the one cursor of the
// playback model (`playheads`, Scripts/playback/playback-model.ts, Scripts/score/playheads.ts) at the position, dragged
// by its line (#495 UX-08): the line taken, its places and its letting go go to Swift (`drag`), and where the line is
// (`heads`), so a finger there is never the pen's. Before the modes a cobalt line stands at the sounding moment with a wash
// over its bar (testing item 4). While the cursor is out of sight, playing or not (C-07, brief 6.8.4 item 9), the bar it
// is in goes to Swift (`playheadAway`, -1 when it is back), which has had no way back to it since 2 January; `returnToPlayhead` is the
// page scenarios' (tests/contracts/page-scenarios).
import { ScorePlayheadMarks, overlayMark } from "../playheads.js";
import { ScoreGrab, ScorePress } from "../playhead-grab.js";
import type { Playhead } from "../score-geometry.js";
import { pressPlaces } from "../../playback/playhead-press.js";
import { PlayheadDrag, lineTakesHead } from "../../playback/playhead-drag.js";
import type { PageCommands } from "../page-contract.js";
import { READING_LINE_PX, documentPoint, pointerRules, post, state } from "./page-state.js";
import { places, placesOn } from "./page-selection.js";
import { shortPress } from "./page-sheet.js";
import { followAgain, heard } from "./page-sounding.js";
import { besideView, showPlace } from "./page-turning.js";
import { reportFall } from "./page-fall-sheet.js";
import { followTurnsAgain } from "./page-following.js";
import { drawLeadBar } from "./page-lead-bar.js";
import { cursorRests } from "./page-phrase-divide.js";
import { headRise } from "./page-cursor-head.js";
import { eyeClosed } from "./page-notes-only.js";
import { topFor } from "./page-whole-line.js";
import { goTo } from "./page-top.js";

/** The pill's room at the bottom of the view: a playhead under it is out of sight. */
const PILL_ROOM_PX = 84;

/** While the piece plays the handles are measured no more often than this, in milliseconds, so playing stays light. */
const GRIPS_PLAYING_MS = 250;

/** Where a playhead at `tick` is drawn on the pages; undefined before the notes are laid out. */
export function playheadAt(tick: number): Playhead | undefined {
    const timeline = state.timeline;
    return timeline === null ? undefined : state.geometry?.playhead(tick, (id) => timeline.onsetOf(id));
}

/** The one cursor of the playback model: the line across the staves at the position, always. */
const heads = new ScorePlayheadMarks(document.body, {
    at: playheadAt,
    // On its way over the notes it is not lifted over a tempo and put down again.
    rise: (at) => heard.playing ? 0 : headRise(at),
    // The cursor's line at the selection's edge is taken first; only on the edge's own handle, its ring, the edge wins and
    // the press goes on to the place layer (Andrei, 2026-11-18, answer 3 on finding 1 of the 0.8 test).
    grab: (handle, event) => {
        // A touch on the playhead: «По страницам» follows the music again, a turn by hand no longer holds (E-score-21).
        if (!places.handleAt(event) && grabs.begin(handle, event)) {
            followTurnsAgain();
        }
    },
});

/**
 * The cursor dragged by its line (#495 UX-08 and UX-10, Scripts/score/playhead-grab.ts), across bars and systems on the
 * sixteenth grid. Swift is told it is taken, its places once a frame and its letting go (`drag`), and runs the playback
 * model. A finger always takes it; the Pencil does, except where it writes (the Pen): there it writes, as the design has
 * it. In Select the stylus selects on the line, as on the roll (lineTakesHead, Andrei's 0.7 answer 5; v1.11, E-shelf-5):
 * its press goes on to the place layer beneath; on the line's head, above the staves, it takes the cursor (`heads.onHead`,
 * Andrei, 2026-12-18, answer 1: the Pencil has its own way to the cursor, brief 7.26).
 */
export const grabs = new ScoreGrab({
    geometry: () => state.geometry,
    onsetOf: (id) => state.timeline?.onsetOf(id),
    selection: () => state.heads?.selection ?? null,
    takes: (pointerType, handle, at) => state.heads !== null && !eyeClosed() && (pointerType !== "pen" || (state.input?.pen?.tap ?? !state.pen))
        && (handle !== "black" || lineTakesHead(pointerType, state.input?.stylus === true, placesOn()) || heads.onHead(at.y)),
    point: (event) => documentPoint(event),
    moved: () => reportPlace(drawHeads()),
    // A tap on the line's strip is a tap at its point (E-shelf-5): in Select the place layer's (a finger's; the stylus never
    // took the line there), which its press never reached; elsewhere its click's (page-taps.ts).
    tapped: (handle, event) => {
        if (handle === "black") {
            places.tapped(event, shortPress.pressedAt);
            // Held long, it is no short tap by itself: said, so that the app's word of the same touch makes no second one of it (page-touch.ts).
            shortPress.forgive();
        }
    },
}, new PlayheadDrag((message) => post({ drag: message })));

/** The long press on the music, made by `installPlayheads`. */
export let press: ScorePress;

/**
 * Adds the long press on the music (v0.5.7, #543 3 and 5, Scripts/score/playhead-grab.ts ScorePress): where InputRules let
 * a pointer hold the playhead (`hold`: Navigate, and with the Pen a finger that does not write), held still on a bar it
 * puts the black playhead at the place under it and, moved on, scrubs across bars and systems, through the same drag
 * messages as the dot (T14-T16). It never selects.
 */
export function installPlayheads(): void {
    press = new ScorePress(document.body, {
        geometry: () => state.geometry,
        onsetOf: (id) => state.timeline?.onsetOf(id),
        places: (event) => state.heads !== null && pressPlaces(event.pointerType, pointerRules(event.pointerType)?.hold, state.mode),
        point: (event) => documentPoint(event),
        moved: () => reportPlace(drawHeads()),
    }, grabs.drag);
}

/** The moment the cursor stands at, in ticks: where the sound is, or where it is dragged to. */
export function cursorTick(): number {
    return grabs.drag.heard(heard.tick);
}

/**
 * The playback model under the modes (version 0.5.2, #495 UX-10): { selection: what sounds or null, loop: Цикл on, lead:
 * the bar before the place while «Такт до места» sounds it, words: the cursor's while it is held }; null draws the
 * playhead of before the modes.
 */
export function playheads(value: Parameters<PageCommands["playheads"]>[0]): void {
    state.heads = value ?? null;
    if (state.heads === null) {
        grabs.cancel();
        press.cancel();
        heads.hide();
        reportGrips();
    } else {
        placePlayhead(null);
        reportPlace(drawHeads());
    }
    drawLeadBar();
}

/**
 * The cursor (version 0.5.2's black playhead): it always shows, at the player's place or, while it is
 * dragged and just after, where it was dragged to, with its words while it is held. Returns where it is.
 */
export function drawHeads(): Playhead | undefined {
    let at: Playhead | undefined;
    let rests: number | null = null;
    if (state.heads === null) {
        heads.hide();
    } else {
        // The model's position (playback-model.ts viewOf `black`), playing or standing: no second line held to what sounds.
        const tick = cursorTick();
        at = heads.place({ global: tick, held: grabs.held === "black", words: state.heads.words ?? undefined });
        rests = heard.playing || grabs.held !== null ? null : tick;
    }
    cursorRests(rests);
    reportGrips();
    return at;
}

let gripsReported = "";
let gripsAt = -Infinity;

/**
 * Where the playheads' handles are, in the document's pixels, when they have moved a little: a finger there takes the
 * handle, never the pen's stroke (InkInput, #495 UX-08).
 */
function reportGrips(): void {
    if (heard.playing && state.heads !== null && performance.now() - gripsAt < GRIPS_PLAYING_MS) {
        return;
    }
    gripsAt = performance.now();
    const [across, down] = [window.scrollX, window.scrollY];
    const shown = state.heads === null ? [] : heads.grips();
    const grips = shown.map((grip) => ({ ...grip, x: grip.x + across, y: grip.y + down, top: grip.top + down, bottom: grip.bottom + down }));
    const key = grips.map(({ handle, x, top, bottom }) => `${handle} ${Math.round(x / 2)} ${Math.round(top / 2)} ${Math.round(bottom / 2)}`).join(",");
    if (key !== gripsReported) {
        gripsReported = key;
        post({ heads: grips });
    }
}

/**
 * The playhead's line and its bar's wash on the page, made on first use, the bar last reported out of sight, and where
 * the cursor was last shown, for «Назад к такту…».
 */
const playhead: { line: HTMLElement | null; wash: HTMLElement | null; away: number; x: number; top: number; bottom: number; page: number; bar: number; shown: boolean } = {
    line: null, wash: null, away: -1, x: 0, top: 0, bottom: 0, page: 1, bar: 0, shown: false,
};

/** Puts the line and the wash at a tick, as the web app's score view does, or hides them for null; `resting` where playing stopped. */
export function placePlayhead(tick: number | null, resting = false): void {
    const at = tick === null ? undefined : playheadAt(tick);
    if (at === undefined) {
        for (const element of [playhead.line, playhead.wash]) {
            if (element !== null) {
                element.hidden = true;
            }
        }
        reportPlace(undefined);
        return;
    }
    playhead.line ??= overlayMark("playhead");
    playhead.wash ??= overlayMark("play-bar");
    const { line, wash } = playhead;
    for (const element of [wash, line]) {
        if (!element.isConnected) {
            document.body.append(element);
        }
        element.hidden = false;
        element.classList.toggle("resting", resting);
    }
    // Moved by a transform on layers of their own, so the page under them is not painted again on every frame (testing item 31).
    setStyle(line, "transform", `translate(${at.x - 1}px, ${at.top - 6}px)`);
    setStyle(line, "height", `${at.bottom - at.top + 12}px`);
    setStyle(wash, "transform", `translate(${at.bar.left}px, ${at.top - 4}px)`);
    setStyle(wash, "width", `${at.bar.right - at.bar.left}px`);
    setStyle(wash, "height", `${at.bottom - at.top + 8}px`);
    reportPlace(at);
}

/** Keeps where the cursor is, for «Назад к такту…», and tells Swift when it is out of sight. */
export function reportPlace(at: Playhead | undefined): void {
    playhead.shown = at !== undefined;
    if (at !== undefined) {
        playhead.x = at.x;
        playhead.top = at.top;
        playhead.bottom = at.bottom;
        playhead.page = at.bar.page;
        playhead.bar = at.bar.tick;
    }
    reportPlayheadAway();
}

/** Where the cursor was last drawn, in the document's pixels, with its page and the tick of its bar; null while it is not. */
export function cursorPlace(): { x: number; top: number; bottom: number; page: number; bar: number } | null {
    return playhead.shown ? { x: playhead.x, top: playhead.top, bottom: playhead.bottom, page: playhead.page, bar: playhead.bar } : null;
}

/**
 * Tells Swift the bar the cursor is in while it is out of sight, -1 once it is back, playing or not (C-07, brief 6.8.4
 * item 9). Called with each place drawn and as the page scrolls (page-layout.ts `listenScroll`): standing, no position
 * comes to report it.
 */
export function reportPlayheadAway(): void {
    const away = playhead.shown && outOfSight();
    reportAway(away ? playhead.bar : -1);
    reportFall(away);
}

/** Whether the cursor, as it was last drawn, is out of sight. */
function outOfSight(): boolean {
    const shownTop = window.scrollY + READING_LINE_PX - 16;
    const shownBottom = window.scrollY + window.innerHeight - PILL_ROOM_PX;
    // «По страницам»: a page beside the view, or under the next page's top half, is out of sight too (decision 22).
    return playhead.bottom < shownTop || playhead.top > shownBottom || besideView([{ x: playhead.x, page: playhead.page, top: playhead.top }]);
}

/** Sets a style only when it changes, so an unchanged value does not make the browser lay out or paint again. */
function setStyle(element: HTMLElement, name: "transform" | "height" | "width", value: string): void {
    if (element.style[name] !== value) {
        element.style[name] = value;
    }
}

function reportAway(barTick: number): void {
    if (barTick !== playhead.away) {
        playhead.away = barTick;
        post({ playheadAway: barTick });
    }
}

/** «Назад к такту…»: the page scrolls to the cursor, «По страницам» opens the view that holds it, and follows the playing again. */
export function returnToPlayhead(): boolean {
    if (!playhead.shown) {
        return false;
    }
    followAgain();
    if (!showPlace(playhead.page, playhead.top, playhead.bottom)) {
        goTo(topFor(playhead, window.innerHeight, playhead.page));
    }
    return true;
}
