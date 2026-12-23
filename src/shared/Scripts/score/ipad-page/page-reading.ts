// «Помощь в чтении» on the iPad's score page (2.0 stage 3, brief 4.5.7 and 4.5.8, canvas B-22 and B-107): the names of the
// reference notes music-core picked (`reading.anchors`), drawn at their noteheads as the app's printed labels
// (page-head-marks.ts), and a frame round the sign whose explanation the musician chose in «Знаки в тактах»
// (../sign-frames.ts says which engraved element a kind of sign is). Which notes and which signs is music-core's; the page
// only draws where they are.
import type { PageCommands } from "../page-contract.js";
import { isOver, showsSign, signLook, type SignLook } from "../sign-frames.js";
import { overlayMark } from "../playheads.js";
import { state } from "./page-state.js";
import { showHeadMarks } from "./page-head-marks.js";
import { bringIntoView } from "./page-rings.js";

/** The class of the frame round a sign (Web/score.css). */
const FRAME = "sign-frame";

/** The sign framed now: its kind, the tick of its bar, or of the bar whose line shows it; null for none. */
let framed: { kind: string; tick: number } | null = null;

/** The reference notes' names, each at its note: `names` by note id; none takes them all away. */
export function anchors({ names }: Parameters<PageCommands["anchors"]>[0]): void {
    showHeadMarks("anchors", (names ?? []).map((name) => ({ ...name, kind: "anchor" as const })));
}

/**
 * The sign of `kind` first drawn in the bar at `tick` framed and brought into view, the one framed before no longer; no
 * kind frames none. Returns whether the sign was found on the pages: a kind with no element of its own, or one Verovio
 * drew elsewhere, frames nothing, and its explanation still says where it stands.
 */
export function signFrame({ kind, tick }: Parameters<PageCommands["signFrame"]>[0]): boolean {
    framed = kind === undefined || kind === null ? null : { kind, tick: tick ?? 0 };
    const frame = placeSignFrame();
    if (frame !== null) {
        bringIntoView(frame);
    }
    return frame !== null;
}

/** The frame round the sign chosen, where it is on the pages now; null when none is chosen or found. */
export function placeSignFrame(): HTMLElement | null {
    document.querySelector(`body > .${FRAME}`)?.remove();
    const look = framed === null ? null : signLook(framed.kind);
    const geometry = state.geometry;
    const bar = framed === null || geometry === null ? undefined : geometry.barAt(framed.tick);
    if (look === null || geometry === null || bar === undefined) {
        return null;
    }
    // A clef or a key signature in force is drawn where the line starts, not in each bar.
    const lineStart = look.startsLine ? geometry.bars[geometry.systems[bar.system]?.bars[0] ?? -1] : undefined;
    const sign = signIn(bar.id, look) ?? (lineStart === undefined ? null : signIn(lineStart.id, look));
    const box = sign?.getBoundingClientRect();
    if (box === undefined || box.width === 0) {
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

/** The first engraved element of the measure `id`, or over it, that is the sign `look` asks for; null when it has none. */
function signIn(id: string, look: SignLook): Element | null {
    const measure = document.getElementById(id);
    if (measure === null) {
        return null;
    }
    const wanted = look.classes.map((name) => `g.${name}`).join(", ");
    const signs = look.overBars ? signsOver(measure, wanted) : [...measure.querySelectorAll(wanted)];
    const lines = [...measure.querySelectorAll("g.barLine")].map((line) => line.getBoundingClientRect().left);
    return signs.find((sign) => showsSign(look, {
        hrefs: [...sign.querySelectorAll("use")].map((use) => use.getAttribute("href") ?? use.getAttribute("xlink:href") ?? ""),
        text: sign.textContent ?? "",
        points: (sign.querySelector("polyline")?.getAttribute("points") ?? "").split(/[\s,]+/).filter((point) => point !== "").map(Number),
        left: sign.getBoundingClientRect().left,
        lines,
    })) ?? null;
}

/** The signs drawn over whole bars on the measure's system that are over it. */
function signsOver(measure: Element, wanted: string): Element[] {
    const bar = measure.getBoundingClientRect();
    return [...measure.closest("g.system")?.querySelectorAll(wanted) ?? []].filter((sign) => isOver(sign.getBoundingClientRect(), bar));
}
