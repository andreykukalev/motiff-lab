// «Знаки» of «Помощь в чтении» on the iPad's score page (brief 4.5.7; canvas IN-31): the signs Swift lists for the open
// place, each kind once, as music-core found them (`understand`). The page gives a picture of each cut out of these very
// notes, frames the one whose row is chosen, and tells which one a tap in the notes means while they are listed
// (page-taps.ts). Which engraved element a kind of sign is: ../sign-frames.ts; where a picture is cut and which sign a
// tap means: ../sign-places.ts.
import type { ListedSign, PageCommands } from "../page-contract.js";
import { isOver, showsSign, signLook, type SignLook } from "../sign-frames.js";
import { cutRound, signUnder } from "../sign-places.js";
import { overlayMark } from "../playheads.js";
import type { ScoreBar } from "../score-geometry.js";
import { CLOSED } from "../closed-notes.js";
import { token } from "../../layout/tokens.js";
import { drawn, pageInk } from "./page-pictures.js";
import { post, state } from "./page-state.js";
import { bringIntoView } from "./page-rings.js";

/** The class of the frame round a sign (Web/score.css). */
const FRAME = "sign-frame";

/** The sign framed now: its kind, the tick of its bar, or of the bar whose line shows it; null for none. */
let framed: { kind: string; tick: number } | null = null;

/** The signs a tap may mean, and the stretch of the place they are of; none while the help is another. */
let listed: { signs: readonly ListedSign[]; start: number; end: number } = { signs: [], start: 0, end: 0 };

/** The sign tapped last, among several of its kind in its bar: the frame goes round this one. */
let tapped: { kind: string; tick: number; id: string } | null = null;

/**
 * The signs of the place [start, end) as their rows list them; none for no list, and no tap means a sign. Answers a
 * picture of each, at most `width` by `height` points at `scale` pixels to a point, cut from the notes round where it is
 * first drawn; null for one the page does not find or cannot draw, whose row has its words.
 */
export function signs({ signs: rows, start, end, width, height, scale }: Parameters<PageCommands["signs"]>[0]): Promise<(string | null)[]> {
    listed = { signs: rows ?? [], start: start ?? 0, end: end ?? 0 };
    return Promise.all(listed.signs.map(({ kind, tick }) => {
        const sign = signAt(kind, tick ?? listed.start);
        return sign === null ? null : pictureOf(sign, { width: width ?? 0, height: height ?? 0 }, scale ?? 1).catch(() => null);
    }));
}

/**
 * The sign of `kind` first drawn in the bar at `tick`, or the one tapped there, framed, the one framed before
 * no longer, and with `reveal` brought into view; no kind frames none. Returns whether the sign was found on the pages: a kind with no element of
 * its own, or one Verovio drew elsewhere, frames nothing, and its explanation still says where it stands.
 */
export function signFrame({ kind, tick, reveal }: Parameters<PageCommands["signFrame"]>[0]): boolean {
    framed = kind === undefined || kind === null ? null : { kind, tick: tick ?? 0 };
    const frame = placeSignFrame();
    if (frame !== null && reveal === true) {
        bringIntoView(frame);
    }
    return frame !== null;
}

/** The frame round the sign chosen, where it is on the pages now; null when none is chosen or found. */
export function placeSignFrame(): HTMLElement | null {
    document.querySelector(`body > .${FRAME}`)?.remove();
    const bar = framed === null ? undefined : state.geometry?.barAt(framed.tick);
    const again = framed !== null && tapped?.kind === framed.kind && tapped.tick === framed.tick ? document.getElementById(tapped.id) : null;
    const box = framed === null ? undefined : (again ?? signAt(framed.kind, framed.tick))?.getBoundingClientRect();
    if (bar === undefined || box === undefined || box.width === 0) {
        return null;
    }
    const frame = overlayMark(FRAME);
    frame.dataset.page = String(bar.page);
    frame.style.left = `${box.left + window.scrollX}px`;
    frame.style.top = `${box.top + window.scrollY}px`;
    frame.style.width = `${box.width}px`;
    frame.style.height = `${box.height}px`;
    frame.hidden = false;
    document.body.append(frame);
    return frame;
}

/** A tap at a point of the window on or beside a sign listed: its row and its bar go to Swift, which chooses it. */
export function tapOnSign({ clientX: x, clientY: y }: MouseEvent): boolean {
    const geometry = state.geometry;
    if (listed.signs.length === 0 || geometry === null) {
        return false;
    }
    const place = geometry.bars.filter((bar) => bar.tick < listed.end && bar.end > listed.start);
    const starts = new Set(place.map((bar) => geometry.systems[bar.system]?.bars[0]));
    const found = listed.signs.flatMap(({ kind }, index) => {
        const look = signLook(kind);
        const bars = look?.startsLine === true ? [...new Set([...place, ...geometry.bars.filter((_, at) => starts.has(at))])] : place;
        return look === null ? [] : bars.flatMap((bar) => signsIn(bar.id, look).map((sign) => ({ index, kind, tick: bar.tick, sign, box: sign.getBoundingClientRect() })));
    });
    const hit = signUnder(found, x, y, parseFloat(token("h-touch")) / 2, (sign, atX, atY) => document.elementsFromPoint(atX, atY).some((ink) => sign.contains(ink)));
    if (hit === null) {
        return false;
    }
    tapped = { kind: hit.kind, tick: hit.tick, id: hit.sign.id };
    post({ sign: { index: hit.index, tick: hit.tick } });
    return true;
}

/** The sign of `kind` first drawn in the bar at `tick`, or at the start of its line for one each line starts with. */
function signAt(kind: string, tick: number): Element | null {
    const look = signLook(kind);
    const geometry = state.geometry;
    const bar = geometry?.barAt(tick);
    if (look === null || geometry === null || bar === undefined) {
        return null;
    }
    // A clef or a key signature in force is drawn where the line starts, not in each bar.
    const lineStart: ScoreBar | undefined = look.startsLine ? geometry.bars[geometry.systems[bar.system]?.bars[0] ?? -1] : undefined;
    return signsIn(bar.id, look)[0] ?? (lineStart === undefined ? null : signsIn(lineStart.id, look)[0] ?? null);
}
/** The engraved elements of the measure `id`, or over it, that are the sign `look` asks for. */
function signsIn(id: string, look: SignLook): Element[] {
    const measure = document.getElementById(id);
    if (measure === null) {
        return [];
    }
    const wanted = look.classes.map((name) => `g.${name}`).join(", ");
    const found = look.overBars ? signsOver(measure, wanted) : [...measure.querySelectorAll(wanted)];
    const lines = [...measure.querySelectorAll("g.barLine")].map((line) => line.getBoundingClientRect().left);
    return found.filter((sign) => showsSign(look, {
        hrefs: [...sign.querySelectorAll("use")].map((use) => use.getAttribute("href") ?? use.getAttribute("xlink:href") ?? ""),
        text: sign.textContent ?? "",
        points: (sign.querySelector("polyline")?.getAttribute("points") ?? "").split(/[\s,]+/).filter((point) => point !== "").map(Number),
        left: sign.getBoundingClientRect().left,
        lines,
    }));
}

/** The signs drawn over whole bars on the measure's system that are over it. */
function signsOver(measure: Element, wanted: string): Element[] {
    const bar = measure.getBoundingClientRect();
    return [...measure.closest("g.system")?.querySelectorAll(wanted) ?? []].filter((sign) => isOver(sign.getBoundingClientRect(), bar));
}

/** A picture of the notes round `sign`, in the page's ink with nothing under them. */
function pictureOf(sign: Element, most: { width: number; height: number }, scale: number): Promise<string> {
    const page = sign.closest<SVGSVGElement>(".page > svg");
    const part = sign.closest("g.measure") ?? sign.closest("g.system");
    const box = page?.getBoundingClientRect();
    if (page === null || part === null || box === undefined || box.width === 0) {
        return Promise.reject(new Error("the sign is on no page"));
    }
    const space = state.geometry?.bars[0]?.staves[0]?.space ?? 0;
    const cut = cutRound(sign.getBoundingClientRect(), space, most);
    const units = page.viewBox.baseVal.width / box.width;
    const copy = page.cloneNode(false) as SVGSVGElement;
    copy.setAttribute("viewBox", [(cut.left - box.left) * units, (cut.top - box.top) * units, cut.width * units, cut.height * units].join(" "));
    copy.setAttribute("width", String(cut.width));
    copy.setAttribute("height", String(cut.height));
    copy.removeAttribute("overflow");
    // The part alone, in the page's own frames (its scale and margins), with the glyphs it uses and the page's own style.
    let inner = part.cloneNode(true) as Element;
    for (let around = part.parentElement; around !== null && around !== (page as Element); around = around.parentElement) {
        const frame = around.cloneNode(false) as Element;
        if (frame.tagName === "svg") {
            // The page's scale fills the page, which the picture's own frame is not as large as.
            frame.setAttribute("width", String(page.viewBox.baseVal.width));
            frame.setAttribute("height", String(page.viewBox.baseVal.height));
        }
        frame.append(inner);
        inner = frame;
    }
    // Closed notes are hidden by the page's style sheet, which a picture has not.
    inner.querySelectorAll(`.${CLOSED}`).forEach((note) => note.remove());
    const glyphs = new Set([...part.querySelectorAll("use")].map((use) => (use.getAttribute("href") ?? use.getAttribute("xlink:href") ?? "").slice(1)));
    const defs = document.createElementNS("http://www.w3.org/2000/svg", "defs");
    defs.append(...[...page.querySelectorAll(":scope > defs > *")].filter((glyph) => glyphs.has(glyph.id)).map((glyph) => glyph.cloneNode(true)));
    copy.append(...[...page.querySelectorAll(":scope > style")].map((style) => style.cloneNode(true)), defs, inner);
    return drawn(new XMLSerializer().serializeToString(copy), Math.round(cut.width * cut.zoom * scale), Math.round(cut.height * cut.zoom * scale), pageInk());
}
