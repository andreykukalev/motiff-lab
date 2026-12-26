// Phrase focus on the iPad's score page (0018 section 4): the selection lifted into a card across the screen with the
// page dimmed behind it (`focus`, `card`). Swift engraves the phrase's bars with Verovio for the card's room (`cardRoom`),
// with the web app's own card layout (Scripts/score/phrase-card.ts), and the page shows the SVG. A tap on the dimmed page goes back to
// it (`leave`). A variation being tried is engraved above the phrase as an ossia, in the kit's dashed plum frame named by
// an overline, and its added notes are plum. In Expand the card has the page's black playhead too, dragged inside the
// passage (v0.6.4, spec 8: `drawCardHeads`), and a tap on a bar of the card puts it on the beat tapped (`place`). The
// phrases' marks stand over its bars as over the pages (page-phrases.ts), only to read, with each motif's small comma,
// which a tap selects (page-taps.ts).
import { Following } from "../../layout/in-view.js";
import { cardLayout, type CardLayout } from "../phrase-card.js";
import { readPage, staffFrames, type PageGeometry } from "../page-reader.js";
import { ScoreGeometry, type Playhead } from "../score-geometry.js";
import { ScoreTimeline } from "../score-timeline.js";
import { ScoreBeats } from "../selection-beats.js";
import { beatUnder } from "../score-modes.js";
import { ScorePlayheadMarks } from "../playheads.js";
import { ScoreGrab } from "../playhead-grab.js";
import { viewOf } from "../../playback/playback-model.js";
import { PlayheadDrag } from "../../playback/playhead-drag.js";
import type { PageCommands, PageOssia, PagePoint, TickRange } from "../page-contract.js";
import { post, state } from "./page-state.js";
import { tint } from "./page-marks.js";
import { drawHeads, grabs, press, reportPlace } from "./page-playheads.js";
import { drawLeadBar } from "./page-lead-bar.js";
import { forgetGoneSoon } from "./page-top.js";
import { placeCount } from "./page-count.js";
import { forgetSounding, heard } from "./page-sounding.js";
import { drawCardClosed } from "./page-closed.js";
import { ownerOn } from "./page-sheet.js";
import type { TapOwner } from "../sheet-taps.js";

/** The system the card was last taken to (followCard). */
const following = new Following();

/** Only a change of the card's width or height beyond this engraves it again, as in the web app. */
const RELAYOUT_THRESHOLD_PX = 24;

/** The room between two lines of a staff in Verovio's units (`unit` 9, twice). */
const STAFF_SPACE = 18;

/** Room round the ossia's staves inside its frame, in pixels, as on the web. */
const FRAME_PAD_X = 10;
const FRAME_PAD_Y = 8;

const focusLayer = document.createElement("div");
focusLayer.id = "focus";
focusLayer.hidden = true;
focusLayer.innerHTML = '<button type="button" class="veil" tabindex="-1"></button><div class="stage"><section class="card"><div class="card-score"></div></section></div>';
const veil = focusLayer.querySelector(".veil") as HTMLElement;
const cardSection = focusLayer.querySelector(".card") as HTMLElement;
export const cardScore = focusLayer.querySelector(".card-score") as HTMLElement;

/** The phrase on the card: its timeline, where its first bar is in the piece, its room, ossias, pages and bars. */
export const card: { timeline: ScoreTimeline | null; offset: number; room: { width: number; height: number }; ossias: PageOssia[]; pages: PageGeometry[]; geometry: ScoreGeometry | null } = { timeline: null, offset: 0, room: { width: 0, height: 0 }, ossias: [], pages: [], geometry: null };

/**
 * The black playhead on the card in Expand (v0.6.4, spec 8): the page's line across the staves (Scripts/score/playheads.ts), at the position held inside the passage, Expand's selection that always loops (Swift's
 * ExpandRules.held: the playback model's place kept to the passage), so where the music is while it is inside and at the
 * passage's start while it is not. Its line is dragged by the Pencil or a finger as on the page (playhead-grab.ts), inside the
 * passage on the sixteenth grid, the notes passed sounding; Swift keeps it inside (Player.handle(_:within:)). The card's
 * ticks count from its first bar, `card.offset` in the piece.
 */
export const cardHeads = new ScorePlayheadMarks(cardScore, {
    at: (tick) => cardPlayhead(tick),
    grab: (_handle, event) => cardGrabs.begin("blue", event),
});

export const cardGrabs = new ScoreGrab({
    geometry: () => card.geometry,
    onsetOf: (id) => card.timeline?.onsetOf(id),
    selection: () => cardPassage(),
    // Nothing writes in Expand, and nothing selects: the Pencil and a finger both take the line, in Select too (the place
    // layer is off in focus, so lineTakesHead's `selects` is false there).
    takes: () => state.focus && state.heads !== null,
    point: (event) => cardPoint(event),
    moved: () => drawCardHeads(),
}, new PlayheadDrag((message) => post({ drag: "tick" in message ? { ...message, tick: message.tick + card.offset } : message })));

/** The piece's beats in the card's ticks, for a tap on the card to find the beat under it as a tap on the page does (page-taps.ts). */
const cardBeats = new ScoreBeats({ beats: () => state.beats?.map((line) => line - card.offset) ?? null, tickX: (tick) => cardPlayhead(tick)?.x });

/** Adds the focus layer to the page: a tap on the veil leaves focus; the card's lift ending lays its bars out again. */
export function installCard(): void {
    document.body.append(focusLayer);
    veil.addEventListener("click", () => post({ leave: true }));
    /**
     * The card's lift has ended (score.css `card-lift`, the kit's slow time): its bars are read again where they now stand
     * (#729). Bars that came during the lift were read while the card was still scaled, so the dot, a tap's beat and the
     * ossias' frames were off by up to 4 % until a resize; only the card's own animation counts, not one inside it.
     */
    cardSection.addEventListener("animationend", (event) => {
        if (event.target !== event.currentTarget) {
            return;
        }
        placeOssias();
        layoutCard();
        drawCardHeads();
    });
}

/** Where a tick of the card sounds on it, across its bar and its system's staves. */
function cardPlayhead(tick: number): Playhead | undefined {
    const timeline = card.timeline;
    return timeline === null ? undefined : card.geometry?.playhead(tick, (id) => timeline.onsetOf(id));
}

/** A pointer's place in the card's own pixels (it scrolls inside itself), as `layoutCard` places its bars. */
function cardPoint(event: MouseEvent): PagePoint {
    const view = cardScore.getBoundingClientRect();
    return { x: event.clientX - view.left + cardScore.scrollLeft, y: event.clientY - view.top + cardScore.scrollTop };
}

/**
 * A tap on a bar of the card in Expand (finding 2 of the 0.8 test, Andrei's answer 4 of 2026-11-18): the black playhead goes
 * to the beat tapped by the page's own rule for a tap in Navigate (page-taps.ts `tapUnderModes`, PLAY-05); Swift keeps it
 * inside the passage and starts nothing, and playing it plays on from there (ScoreWorkspace.placeTapped). Nothing writes in
 * Expand, so the Pencil and a finger tap alike, as both take the line (`cardGrabs`); a tap on the line's strip is a tap at its
 * point, the click after a drag of it none (page-taps.ts `tapTarget`, E-shelf-5); a tap beside the bars does nothing.
 */
export function cardTapped(event: MouseEvent): void {
    const geometry = card.geometry;
    if (geometry === null || state.heads === null) {
        return;
    }
    const point = cardPoint(event);
    const beat = beatUnder(geometry, cardBeats, point.x, point.y);
    if (beat !== undefined) {
        post({ place: { start: beat.start + card.offset, end: beat.end + card.offset } });
    }
}

/** Whose a tap on the card is, by the pages' own zones (../sheet-taps.ts): the notes', the empty paper's or neither's. */
export function cardOwner(event: MouseEvent): TapOwner {
    if (card.geometry === null) {
        return "neither";
    }
    const left = cardScore.scrollLeft - cardScore.getBoundingClientRect().left;
    const view = { left, right: left + document.documentElement.clientWidth };
    const cursor = state.heads === null ? null : cardPlayhead(shownTick()) ?? null;
    return ownerOn(card.geometry, { view, place: [], rings: [], cursor }, cardPoint(event));
}

/** Expand's passage in the card's ticks: the selection it was opened on, as Swift's playheads give it; null without one. */
function cardPassage(): TickRange | null {
    const chosen = state.heads?.selection ?? null;
    return chosen === null ? null : { start: chosen.start - card.offset, end: chosen.end - card.offset };
}

/** Where a page of the card is drawn, in the card's own pixels: its view box fitted into its SVG and centred. */
function placementOf(svg: Element, page: PageGeometry, view: DOMRect): { left: number; top: number; scale: number } {
    const box = svg.getBoundingClientRect();
    const scale = Math.min(box.width / page.width, box.height / page.height);
    return {
        left: box.left - view.left + cardScore.scrollLeft + (box.width - page.width * scale) / 2,
        top: box.top - view.top + cardScore.scrollTop + (box.height - page.height * scale) / 2,
        scale,
    };
}

/**
 * Where every bar of the card sits, in the card's own pixels (it scrolls inside itself), as `layout` does for the pages.
 */
export function layoutCard(): void {
    const timeline = card.timeline;
    if (!state.focus || timeline === null) {
        card.geometry = null;
        return;
    }
    const view = cardScore.getBoundingClientRect();
    const placements: { left: number; top: number; scale: number }[] = [];
    cardScore.querySelectorAll(":scope > .card-page > svg").forEach((svg, index) => {
        const page = card.pages[index];
        if (page !== undefined) {
            placements.push(placementOf(svg, page, view));
        }
    });
    card.geometry = new ScoreGeometry(card.pages, placements, (id) => timeline.measureOnset(id));
    following.forget();
}

/** The tick the card's playhead stands at: where the sound is inside the passage, or where it is led. */
function shownTick(): number {
    const tick = cardGrabs.drag.heard(heard.tick - card.offset);
    const view = viewOf({ selection: cardPassage(), loop: true, tick, transport: heard.playing ? "playing" : "stopped" });
    return view.blue ?? view.black;
}

/** Draws the card's black playhead (Expand under the playback model), or hides it. */
export function drawCardHeads(): void {
    if (!state.focus || state.heads === null || card.geometry === null) {
        cardHeads.hide();
        return;
    }
    const shown = shownTick();
    cardHeads.place({ global: shown, held: cardGrabs.held !== null });
    if (cardGrabs.held === null) {
        followCard(shown);
    }
}

/**
 * Keeps the sound's cursor in view on the card (brief 4.4.9: the cursor in the notes shows the moment the lanes do): as
 * the sound comes to a system not wholly seen, the card scrolls to it; in between it stays where the musician left it.
 */
function followCard(tick: number): void {
    const at = cardPlayhead(tick);
    const to = at === undefined ? undefined : following.to(at, cardScore.scrollTop, cardScore.clientHeight);
    if (to !== undefined) {
        cardScore.scrollTop = to;
    }
}

/**
 * Lifts the selection into focus, or puts it back: the page dimmed behind an empty card, which `card` fills. Returns
 * how the card is laid out (`CardLayout`), for Swift to engrave the phrase with.
 */
export function focus({ open, label, back }: Parameters<PageCommands["focus"]>[0]): ReturnType<PageCommands["focus"]> {
    state.focus = Boolean(open);
    focusLayer.hidden = !state.focus;
    if (state.focus) {
        grabs.cancel();
        press.cancel();
    }
    // The page's playheads go under the veil and come back out of it (drawHeads), the card's go with it; the bar before the
    // place goes in focus and comes back after it, also when the pages were laid out in focus.
    if (state.heads !== null) {
        reportPlace(drawHeads());
    }
    drawLeadBar();
    placeCount();
    if (!state.focus) {
        forgetGoneSoon();
        cardGrabs.cancel();
        cardHeads.hide();
        cardScore.replaceChildren();
        card.timeline = null;
        card.geometry = null;
        card.ossias = [];
        return {};
    }
    veil.setAttribute("aria-label", back ?? "");
    cardSection.setAttribute("aria-label", label ?? "");
    return cardRoom();
}

/**
 * The room the card has now, kept to tell a new one by. The notes on the piece's pages are as large as their staves are
 * drawn, whichever view shows them and whatever the pinch, which scales no CSS pixel.
 */
function cardRoom(): CardLayout {
    const { clientWidth: width, clientHeight: height } = cardScore;
    card.room = { width, height };
    const options = cardLayout(width);
    const space = Math.max(0, ...(state.geometry?.bars[0]?.staves ?? []).map((staff) => staff.space));
    return { options, room: { width, height, widest: space === 0 ? Number(options.pageWidth) : (width * STAFF_SPACE) / space } };
}

/**
 * The phrase engraved on its own: its pages as SVG and Verovio's timemap, which starts at 0 at the start of the bar
 * that holds `start`. Returns how many notes it engraved.
 */
export function showCard({ pages, timemap, start, ossias }: Parameters<PageCommands["card"]>[0]): number {
    // A drag on the card engraved before lets go first: its dot goes with the old pages.
    cardGrabs.cancel();
    forgetSounding("card");
    cardScore.innerHTML = (pages ?? []).map((svg) => `<div class="card-page">${svg}</div>`).join("");
    card.timeline = ScoreTimeline.fromTimemap(timemap ?? []);
    card.offset = state.geometry?.barAt(start)?.tick ?? start;
    card.pages = (pages ?? []).map((svg, index) => readPage(svg, index + 1));
    card.ossias = ossias ?? [];
    placeOssias();
    tint(cardScore, card.timeline, new Set(card.ossias.flatMap((ossia) => ossia.added ?? [])), "version-added");
    drawCardClosed();
    layoutCard();
    drawCardHeads();
    return card.timeline.spans.length;
}

/** Each ossia's frame round its staves on every system of the card, its name over the first (phrase-card.ts placeFrames). */
export function placeOssias(): void {
    for (const old of cardScore.querySelectorAll(":scope > .ossia-frame")) {
        old.remove();
    }
    const view = cardScore.getBoundingClientRect();
    const svgs = [...cardScore.querySelectorAll(":scope > .card-page > svg")];
    for (const ossia of card.ossias) {
        let first = true;
        svgs.forEach((svg, index) => {
            const page = card.pages[index];
            if (page === undefined) {
                return;
            }
            const { left, top, scale } = placementOf(svg, page, view);
            for (const frame of staffFrames(page, ossia.staves)) {
                const element = document.createElement("div");
                element.className = "ossia-frame";
                element.setAttribute("aria-hidden", "true");
                element.style.left = `${left + frame.left * scale - FRAME_PAD_X}px`;
                element.style.top = `${top + frame.top * scale - FRAME_PAD_Y}px`;
                element.style.width = `${(frame.right - frame.left) * scale + FRAME_PAD_X * 2}px`;
                element.style.height = `${(frame.bottom - frame.top) * scale + FRAME_PAD_Y * 2}px`;
                if (first && ossia.label) {
                    const name = document.createElement("span");
                    name.className = "overline";
                    name.textContent = ossia.label;
                    element.append(name);
                }
                cardScore.append(element);
                first = false;
            }
        });
    }
}

/** In focus, a new room for the card goes to Swift, which engraves it again for that room. */
export function reportCardRoom(): void {
    const { width, height } = card.room;
    if (!state.focus || Math.max(Math.abs(cardScore.clientWidth - width), Math.abs(cardScore.clientHeight - height)) < RELAYOUT_THRESHOLD_PX) {
        return;
    }
    post({ cardLayout: cardRoom() });
}
