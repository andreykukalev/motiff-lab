// What sounds, on the iPad's score page: while the piece plays, the notes sounding turn cobalt on the page and on the card
// in focus (`playing`), and the page follows unless the player turned that off: the system playing is kept below the bar,
// so the next one shows beneath it (0018 section 7); «По страницам» turns the pages to it instead (page-following.ts). A
// scroll by hand wins until the next Play or the way back to the cursor (canvas NT-07); a page written on stands while the stylus is on
// the screen and the kit's two seconds more, then catches up with the cursor (canvas ST-01).
import type { PageCommands } from "../page-contract.js";
import { READING_LINE_PX, state } from "./page-state.js";
import { drawHeads, placePlayhead, playheadAt, reportPlace } from "./page-playheads.js";
import { card, cardScore, drawCardHeads } from "./page-card.js";
import { holdTurningWhileWriting, turningPages } from "./page-turning.js";
import { followPlaying, followTurnsAgain, handHolds, turnedByHand } from "./page-following.js";
import { isClosed } from "./page-closed-state.js";
import { placeSeen } from "../page-turn.js";
import { token } from "../../layout/tokens.js";
import { quietHand } from "./page-palm.js";
import { lineAround, topFor } from "./page-whole-line.js";

/** A finger that has not moved the page (a touch that slipped, a row let go on its own view) keeps playback off it for this long. */
const FOLLOW_PAUSE_MS = 4000;
/** A page moved less than this by a touch is no scroll, in pixels. */
const SCROLLED_PX = 4;
/** A finger that travelled this far flicked the sheet, though it was gone before the scroll was told; iPadOS scrolls from about here. */
const FLICKED_PX = 10;

/**
 * The notes sounding now, marked on the page or on the card; until when the page stays where the hand or the stylus left it
 * (`still`), and whether the music went on meanwhile, so that the page has it to catch up with (`behind`), at the next
 * note that sounds, the same one too.
 */
const sounding = { page: new Set<string>(), card: new Set<string>(), key: "", still: -Infinity, behind: false };

/** Where the player is, as Swift last said (`playing`): what the playheads are drawn at when no drag shows another place. */
export const heard = { tick: 0, playing: false };

/** Whether the piece has played, so a pause leaves the playhead resting where it stopped (testing item 28). */
let played = false;

/** New pages, or a new card, have nothing marked as sounding. */
export function forgetSounding(where: "page" | "card"): void {
    sounding[where] = new Set();
    sounding.key = "";
}

/** The page follows the playing again at once, as after a new Play (Back to playback). */
export function followAgain(): void {
    sounding.still = -Infinity;
    followTurnsAgain();
}

/**
 * Listens for the player's own scroll, up or down: a page that moved under a finger or by the wheel is
 * theirs (page-following.ts), not one the app scrolls after a touch that moved nothing, until something else has it follow; across, the row says so as it comes to rest on another
 * view (page-turning.ts).
 */
export function listenHandScroll(): void {
    let from = 0, finger = 0, until = -Infinity;
    /** The browser took the touch to scroll with it, a flick was over before its scroll was told, or the wheel turned: a scroll now is theirs with no finger there. */
    let scrolls = false;
    const top = (): number => window.visualViewport?.pageTop ?? window.scrollY;
    const moved = (): void => {
        until = performance.now() + FOLLOW_PAUSE_MS;
        sounding.still = until;
    };
    window.addEventListener("touchstart", (event) => { from = top(); finger = event.touches[0]?.clientY ?? 0; scrolls = false; }, { passive: true });
    window.addEventListener("touchend", (event) => { scrolls = Math.abs((event.changedTouches[0]?.clientY ?? finger) - finger) > FLICKED_PX; }, { passive: true });
    window.addEventListener("touchcancel", () => { scrolls = true; }, { passive: true });
    window.addEventListener("touchmove", moved, { passive: true });
    window.addEventListener("wheel", () => { scrolls = true; moved(); }, { passive: true });
    window.addEventListener("scroll", () => {
        if ((state.touching || scrolls) && performance.now() < Math.min(until, sounding.still) && Math.abs(top() - from) > SCROLLED_PX) {
            turnedByHand();
        }
    }, { passive: true });
}

/**
 * A stroke of the pen began (`on`) or ended (#521 10): while it is written playback leaves the page where it is, so the
 * music never moves under the pen, and for the kit's `stylus-page-waits` after it; nor does the row of pages come to
 * rest on another view under it (page-turning.ts), and the hand beside it is not heard (page-palm.ts).
 */
export function writing({ on }: Parameters<PageCommands["writing"]>[0]): void {
    sounding.still = on ? Infinity : performance.now() + (Number.parseFloat(token("polka-measure-stylus-page-waits")) || 0);
    holdTurningWhileWriting(on);
    quietHand(on);
}

/**
 * Marks the notes sounding at `tick` on the page, or on the card in focus, as the web app's score view does; while
 * `playing`, the page keeps the system with them below the bar. Called about thirty times a second from Swift with the
 * player's position; `follow` true (a new Play) follows again at once after a scroll by hand. Returns the top the page
 * scrolls to when it follows, or null.
 */
export function playing({ tick, playing, follow, auto = true }: Parameters<PageCommands["playing"]>[0]): number | null {
    if (follow) {
        followAgain();
    }
    played ||= playing;
    heard.tick = tick;
    heard.playing = playing;
    drawPlayer();
    const onPage = playing && state.timeline !== null ? state.timeline.soundingAt(tick) : [];
    const onCard = playing && state.focus && card.timeline ? card.timeline.soundingAt(tick - (card.offset ?? 0)) : [];
    const key = `${onPage.join(" ")}|${onCard.join(" ")}`;
    const still = handHolds() || performance.now() < sounding.still;
    // Swift says `auto` false too while a stroke is written: the page is behind then as well.
    const follows = playing && auto && !state.focus && !still;
    if (key === sounding.key && !(follows && sounding.behind)) {
        return null;
    }
    sounding.key = key;
    const onPageElement = (id: string): Element | null => document.querySelector(`#pages [id="${CSS.escape(id)}"]`);
    // Closed notes (v1.18, page-closed.ts) are not lit as they sound: the playhead alone moves over them.
    sounding.page = mark(sounding.page, onPage.filter((id) => !isClosed(id)), onPageElement);
    sounding.card = mark(sounding.card, onCard.filter((id) => !isClosed(id)), (id) => cardScore.querySelector(`[id="${CSS.escape(id)}"]`));
    if (!follows || onPage.length === 0) {
        sounding.behind ||= playing && still;
        return null;
    }
    sounding.behind = false;
    return followMusic(tick, onPageElement(onPage[0]!));
}

/** Draws the player where Swift last said it is (`heard`): the playheads, or the one line of before. */
function drawPlayer(): void {
    if (state.heads !== null) {
        reportPlace(drawHeads());
        drawCardHeads();
        return;
    }
    // Stopped, the playhead stays where playing stopped, in graphite, so the place is not lost (testing item 28).
    const resting = !heard.playing && played && heard.tick > 0;
    placePlayhead((heard.playing || resting) && !state.focus ? heard.tick : null, !heard.playing);
}

/**
 * The page follows the music at `tick`, scrolling or turning it: «По страницам» turns to the playhead where it is drawn,
 * across the row (spec §4.1); «Лентой» scrolls to the notes sounding, as before, or to `first` of them where none is lit
 * (all closed). The top scrolled to, or null.
 */
function followMusic(tick: number, first: Element | null): number | null {
    if (!turningPages()) {
        return keepInView(document.querySelector("#pages .playing") ?? first);
    }
    return followPlaying(playheadAt(tick));
}

/** The ids marked now: those no longer sounding lose the class, the new ones take it. */
function mark(before: ReadonlySet<string>, ids: readonly string[], find: (id: string) => Element | null): Set<string> {
    const next = new Set(ids);
    for (const id of before) {
        if (!next.has(id)) {
            find(id)?.classList.remove("playing");
        }
    }
    for (const id of next) {
        if (!before.has(id)) {
            find(id)?.classList.add("playing");
        }
    }
    return next;
}

/** Keeps the system (line of staves) with the sounding notes in view, below the reading line under the bar; the top scrolled to, or null. */
function keepInView(note: Element | null): number | null {
    const target = note?.closest("g.system") ?? note;
    if (!target) {
        return null;
    }
    const box = target.getBoundingClientRect();
    const place = { top: box.top + window.scrollY, bottom: box.bottom + window.scrollY };
    const room = window.innerHeight;
    if (placeSeen(place, lineAround(place), { top: window.scrollY, room, reading: READING_LINE_PX })) {
        return null;
    }
    const top = topFor(place, room);
    window.scrollTo({ top, behavior: "smooth" });
    return top;
}
