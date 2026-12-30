// A label's word led over the notes to another place (behavior.md, «Метка: перенести»; canvas NE-16). Held for the kit's
// `label-hold` the word rises over the finger, and its sign stays pale where it stood; on other bars the place it would go to
// shows, as long as the old one, with its address (../label-carry.ts); over its own bars only the word is led, and stands
// where it is let go. Let go, the page only tells Swift (`labelMoved`), which changes the labels. The stylus, whose touches
// are the app's, leads the word through page-lead.ts. Without a gesture («Перенести», `state.movingLabel`) the next tap on
// the notes is the place's new start.
import type { PageCommands, PagePoint } from "../page-contract.js";
import type { ScoreGeometry } from "../score-geometry.js";
import type { TickRange } from "../../selection/selection-gesture.js";
import { barUnderWord, carriedPlace } from "../label-carry.js";
import { EdgeScroll } from "../edge-scroll.js";
import { stretchSpan } from "../bar-numerals.js";
import { tapSlop } from "../short-press.js";
import { token } from "../../layout/tokens.js";
import { byKit, documentPoint, post, state } from "./page-state.js";
import { endAnchor, endOf, onsetOf, startAnchor } from "./page-phrase-places.js";
import { moveTo } from "./page-phrase-elements.js";
import { shown } from "./page-phrase-state.js";
import { paperTap, scoreView, sheetOwner } from "./page-sheet.js";

/** What is drawn while a word is led. */
const DRAWN = "body > :is(.label-carried, .label-room, .label-corner, .label-address)";

/** The word led: its place, where it was taken and where the pointer is now, in the window; `moved` once it was led away from there. */
let carry: { place: TickRange; from: PagePoint; at: PagePoint; moved: boolean; to: TickRange | null; inside: boolean } | null = null;
/** A finger's press on a word, before the hold is over (`timer`) and after it. */
let press: { pointer: number; from: PagePoint; timer: number } | null = null;
/** The click that ends a word's way is no tap on it. */
let swallowNextClick = false;

const scroll = new EdgeScroll(() => (carry === null ? null : { y: carry.at.y, from: carry.from.y }), scoreView);

/** Whether the sign of this place is pale now: its word is led, or waits for a tap of its new place. */
export function isLed(place: { onset: number; end: number }): boolean {
    const led = carry?.place ?? state.movingLabel;
    return led !== null && led.start === place.onset && led.end === place.end;
}

/** «Перенести» asks for the new place of a label's place, or no longer (null): the next tap on the notes is its start, or `to` now. */
export function moveLabel(place: Parameters<PageCommands["moveLabel"]>[0]): void {
    putBack();
    if (place?.to !== undefined) {
        tell(place, carriedTo(place, place.to) ?? place);
        return;
    }
    state.movingLabel = place ?? null;
    fade();
}

/** A tap while «Перенести» asks (page-taps.ts): on a bar the place goes there; on the empty paper it is the paper's. False while nothing asks. */
export function labelTap(event: MouseEvent, bar: { tick: number } | undefined): boolean {
    const place = state.movingLabel;
    if (place === null) {
        return false;
    }
    if (bar === undefined) {
        paperTap(sheetOwner(documentPoint(event)));
        return true;
    }
    tell(place, carriedTo(place, bar.tick) ?? place);
    return true;
}

/** Whether the click the browser sends now ends a word's way. */
export function carrySwallowsClick(): boolean {
    const swallow = swallowNextClick;
    swallowNextClick = false;
    return swallow;
}

/** The word of a place taken at a point of the window: it rises there. */
export function takeLabel(place: TickRange, at: PagePoint): void {
    carry = { place, from: at, at, moved: false, to: null, inside: true };
    fade();
    draw();
}

/** The word led to a point of the window. */
export function leadLabel(at: PagePoint): void {
    if (carry === null) {
        return;
    }
    carry.at = at;
    carry.moved ||= Math.hypot(at.x - carry.from.x, at.y - carry.from.y) > tapSlop();
    draw();
    scroll.follow();
}

/** The word let go where it is: Swift is told where it goes. One that was never led away was only pressed; null while none is led. */
export function dropLabel(): "led" | "pressed" | null {
    const [led, sign] = [carry, carry?.inside === true ? signThere(carry.place) : null];
    putBack();
    if (led === null || !led.moved) {
        return led && "pressed";
    }
    if (led.to !== null) {
        tell(led.place, led.to);
    } else if (sign !== null) {
        post({ labelMoved: { onset: led.place.start, end: led.place.end, sign } });
    }
    return "led";
}

/** The word goes back to where it stood, as nothing was led. */
export function putBack(): void {
    if (press !== null) {
        clearTimeout(press.timer);
        press = null;
    }
    if (carry === null) {
        return;
    }
    carry = null;
    scroll.stop();
    clear();
    fade();
}

/** Listens for a word held by a finger, then led; the page stays still under it. */
export function listenLabelCarry(): void {
    document.body.addEventListener("pointerdown", (event) => {
        swallowNextClick = false;
        const mark = event.target instanceof Element ? event.target.closest<HTMLElement>("button.label-mark") : null;
        if (press !== null || carry !== null) {
            // Another finger beside one that still holds: the two pinch. One that leads goes on.
            if (carry === null) {
                putBack();
            }
            return;
        }
        if (mark === null || state.movingLabel !== null || !byKit(event.pointerType) || (event.pointerType === "mouse" && event.button !== 0)) {
            return;
        }
        const from = { x: event.clientX, y: event.clientY };
        const place = placeOf(mark);
        press = { pointer: event.pointerId, from, timer: window.setTimeout(() => takeLabel(place, from), Number.parseFloat(token("polka-behavior-label-hold")) || 0) };
    });
    window.addEventListener("pointermove", (event) => {
        if (press?.pointer !== event.pointerId) {
            return;
        }
        if (carry !== null) {
            leadLabel({ x: event.clientX, y: event.clientY });
        } else if (Math.hypot(event.clientX - press.from.x, event.clientY - press.from.y) > tapSlop()) {
            putBack();
        }
    });
    window.addEventListener("pointerup", (event) => {
        if (press?.pointer === event.pointerId) {
            swallowNextClick = dropLabel() === "led";
        }
    });
    window.addEventListener("pointercancel", (event) => {
        if (press?.pointer === event.pointerId) {
            putBack();
        }
    });
    document.addEventListener("touchmove", (event) => {
        if (press !== null && carry !== null && event.cancelable) {
            event.preventDefault();
        }
    }, { passive: false });
    window.addEventListener("scroll", draw, { passive: true });
}

/** The place a label's touch target is of. */
export function placeOf(mark: HTMLElement): TickRange {
    return { start: Number(mark.dataset.onset), end: Number(mark.dataset.end) };
}

function tell(place: TickRange, to: TickRange): void {
    post({ labelMoved: { onset: place.start, end: place.end, to: { onset: Math.round(to.start), end: Math.round(to.end) } } });
}

/** The place led to the bar that starts at `tick`; null where it would stay as it is. */
function carriedTo(place: TickRange, tick: number): TickRange | null {
    const bars = (state.geometry?.bars ?? []).map((bar) => ({ tick: bar.tick, end: endOf(bar) })).sort((one, other) => one.tick - other.tick);
    const to = carriedPlace(bars, place, bars.findIndex((bar) => bar.tick === tick));
    return to === null || (to.start === place.start && to.end === place.end) ? null : to;
}

/** The signs pale or not, as `isLed` has them. */
function fade(): void {
    for (const sign of document.querySelectorAll<HTMLElement>("body > .label-sign")) {
        sign.classList.toggle("led", isLed({ onset: Number(sign.dataset.onset), end: Number(sign.dataset.end) }));
    }
}

function clear(): void {
    for (const old of document.querySelectorAll(DRAWN)) {
        old.remove();
    }
}

/** Where the pointer is in the document's pixels, which the page may have moved under it. */
function pointed(at: PagePoint): PagePoint {
    return documentPoint({ clientX: at.x, clientY: at.y });
}

/** The word over the pointer and, on other bars than its own, the place it would go to. */
function draw(): void {
    const geometry = state.geometry;
    if (carry === null || geometry === null) {
        return;
    }
    clear();
    const at = pointed(carry.at);
    const { place, moved } = carry;
    const bar = barUnderWord(geometry, at.x, at.y);
    carry.inside = !moved || bar === undefined || (bar.tick < place.end && bar.end > place.start);
    carry.to = carry.inside || bar === undefined ? null : carriedTo(place, bar.tick);
    const words = [...document.querySelectorAll<HTMLElement>("body > .label-sign.led")].map((sign) => sign.textContent).join("");
    const word = append("label-carried", words);
    const right = document.body.scrollWidth - word.offsetWidth;
    moveTo(word, Math.max(0, Math.min(at.x - word.offsetWidth / 2, right)), at.y - measure("carry-above") - word.offsetHeight);
    if (carry.to !== null) {
        drawPlace(geometry, carry.to, word);
    }
}

/** The bars of a new place, a corner at the foot of its start and of its end, and its address beside the `word`. */
function drawPlace(geometry: ScoreGeometry, { start, end }: TickRange, word: HTMLElement): void {
    const [from, until] = [startAnchor(geometry, start), endAnchor(geometry, end)];
    const runs = geometry.band(start, end).map((run) => ({ ...run, left: run.first ? from?.x ?? run.left : run.left, right: run.last ? until?.x ?? run.right : run.right }));
    for (const run of runs) {
        const room = append("label-room");
        moveTo(room, run.left, run.top);
        room.style.width = `${run.right - run.left}px`;
        room.style.height = `${run.bottom - run.top}px`;
    }
    const leg = measure("shelf-back-corner");
    corner(`M0 0V${leg}H${leg}`, leg, runs[0].left, runs[0].bottom - leg);
    corner(`M${leg} 0V${leg}H0`, leg, runs[runs.length - 1].right - leg, runs[runs.length - 1].bottom - leg);
    const address = append("label-address", stretchSpan(shown.bars, start, end, shown.pieceEnd));
    address.hidden = address.textContent === "";
    const [left, gap] = [Number.parseFloat(word.style.left), measure("carry-address-gap")];
    const beside = left + word.offsetWidth + gap;
    const fits = beside + address.offsetWidth <= document.body.scrollWidth;
    moveTo(address, fits ? beside : left - gap - address.offsetWidth, Number.parseFloat(word.style.top) + (word.offsetHeight - address.offsetHeight) / 2);
}

function corner(path: string, leg: number, left: number, top: number): void {
    const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.setAttribute("class", "label-corner");
    svg.setAttribute("aria-hidden", "true");
    svg.setAttribute("width", String(leg));
    svg.setAttribute("height", String(leg));
    svg.style.left = `${left}px`;
    svg.style.top = `${top}px`;
    const line = document.createElementNS("http://www.w3.org/2000/svg", "path");
    line.setAttribute("d", path);
    svg.append(line);
    document.body.append(svg);
}

function append(name: string, words?: string): HTMLElement {
    const element = document.createElement("div");
    element.className = name;
    element.setAttribute("aria-hidden", "true");
    if (words !== undefined) {
        const span = document.createElement("span");
        span.textContent = words;
        element.append(span);
    }
    document.body.append(element);
    return element;
}

/** Where the sign stands with its middle where the led word's is: over what its left end is, and how high over its system (`LabelSign` in music-core). */
function signThere(place: TickRange): { tick: number; above: number } | null {
    const geometry = state.geometry;
    const [word, sign] = [document.querySelector<HTMLElement>("body > .label-carried"), document.querySelector<HTMLElement>("body > .label-sign.led")];
    const at = carry === null ? null : pointed(carry.at);
    const near = geometry === null || at === null ? undefined : barUnderWord(geometry, at.x, at.y);
    if (geometry === null || word === null || sign === null || near === undefined) {
        return null;
    }
    const left = Number.parseFloat(word.style.left) + (word.offsetWidth - sign.offsetWidth) / 2;
    const top = Number.parseFloat(word.style.top) + (word.offsetHeight - sign.offsetHeight) / 2;
    const own = geometry.barsIn(place.start, place.end).filter((bar) => bar.system === near.system);
    const bar = own.find((each) => left < each.right) ?? own.at(-1);
    if (bar === undefined) {
        return null;
    }
    const tick = Number.isFinite(bar.end) ? Math.round(geometry.tickAt(bar, left, onsetOf)) : bar.tick;
    const staff = bar.staves.at(0);
    const space = staff?.space ?? (bar.bottom - bar.top) / 8;
    return { tick: Math.min(Math.max(tick, place.start), place.end - 1), above: Math.round((((staff?.top ?? bar.top) - top) / space) * 100) };
}

function measure(name: string): number {
    return Number.parseFloat(token(`polka-measure-${name}`)) || 0;
}
