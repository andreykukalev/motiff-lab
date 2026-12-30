// Where the signs of the musician's own phrases stand over the notes (kit «Полка», «Знак своей фразы» and «Части фразы»,
// canvas F-01…F-13; brief 4.3.9, 4.3.19): the phrase's number by hand right of its first barline with its name beside
// it, after the number the flag of a bookmark that starts there, a breath comma left of the barline it ends at, a short stroke at a part's boundary, and the parts' letters only on
// the chosen phrase (the first right after the number). Only pencil signs: no plate, frame or arc. A number never lies on
// a printed mark: it moves right past it inside its bar; a name never lies on one nor reaches the next sign: it is cut before it.
// And the rule of the pencil's boundary tool (canvas B-17; brief 4.3.11): a tap sets a boundary at the nearest barline or note of the bar tapped, or takes away the one that stands
// there; a boundary dragged goes to another one, for both phrases where two touch there, for its own alone where no phrase holds the music beside it; the piece's last barline is the stop that closes the last phrase. Kept free of the DOM, so Node tests the rules
// (tests/shared/phrase-signs.test.mjs); the iPad's page draws by them (ipad-page/page-phrases.ts).
import type { Rect } from "./page-reader.js";
import type { PagePhraseMark } from "./page-sign-marks.js";
import { type NumberedBar, stretchSpan } from "./bar-numerals.js";
import { tickInBar } from "./score-geometry.js";

/** The signs' measures, the kit's (`--polka-measure-phrase-*`), in pixels. */
export interface SignSizes {
    /** The number's left from the barline, and its top above the staff's top line. */
    numberRight: number;
    numberAbove: number;
    /** The comma's left before the barline, and its top above the top line. */
    commaLeft: number;
    commaAbove: number;
    /** A part's stroke: its left before the barline, and its top above the top line. */
    partLeft: number;
    partAbove: number;
    /** The room between a number, its first part's letter and its name. */
    gap: number;
    /** A touch target's side. */
    target: number;
}

/** Where a boundary is on the page: its system, its x (the barline, or the note it stands at), the top staff's top line. */
export interface SignAnchor {
    system: number;
    x: number;
    staffTop: number;
    /** How far right a sign may move here: its bar's right edge. */
    limit: number;
    /** The highest a label of this bar reaches with its touch target: a sign here ends no lower. None or left out with no label. */
    foot?: number;
}

/** A sign's words as drawn: how wide each is, how high its number is, the tallest, and its name, centred beside it. */
export interface SignInk {
    number: number;
    /** The first part's letter, 0 while the phrase is not the chosen one or is not divided. */
    letter: number;
    /** The bookmark's flag, 0 or left out for none. */
    flag?: number;
    /** The name, 0 for none. */
    name: number;
    height: number;
    nameHeight: number;
}

/** A phrase's sign at its start, placed: the left of each word it has, and their common top. */
export interface PlacedSign {
    top: number;
    number: number;
    letter: number | null;
    flag: number | null;
    /** Null with no name, and where not even its first letters have room before the next sign. */
    name: number | null;
    /** How wide the name is drawn: less than its words are where it is cut before the next sign. */
    nameWidth: number;
    right: number;
}

/** From where to where across the page's height something reaches. */
interface Reach {
    top: number;
    bottom: number;
}

/** A sign's common top, and where its number (with the letter) and its name reach. */
interface SignRow {
    top: number;
    head: Reach;
    name: Reach;
}

/**
 * The number of a phrase that starts at `anchor`, with its first part's letter and its name after it, at the kit's
 * height over the staff (`placeInRow`). Over a label of its bar it always stands, however high that is, for the label is the nearest
 * to the notes (canvas F-25; `anchor.foot`), and over one of a later bar where it would lie on it (`labels`: their touch targets); where its bar has no room beside what is printed there, it stands over
 * that. The systems move apart for it (sign-room.ts), so nothing of the system above holds it back.
 */
export function placeSign(anchor: SignAnchor, ink: SignInk, printed: readonly Rect[], sizes: SignSizes, end = anchor.limit, labels: readonly Rect[] = []): PlacedSign {
    let { sign, clear } = placeInRow(anchor, ink, rowAt(Math.min(anchor.staffTop - sizes.numberAbove, (anchor.foot ?? Infinity) - ink.height), ink), printed, sizes, end);
    // Each pass rises over one more thing at least, so the passes are no more than those.
    for (let pass = 0; pass < printed.length + labels.length; pass++) {
        const box = { ...targetOver(sign.number, sign.right - sign.number, 0, sizes.target), top: sign.top, bottom: sign.top + ink.height };
        const head = { ...box, left: sign.number, right: sign.number + headWidth(ink, sizes) };
        const under = [...labels.filter((label) => meet(box, label)).map(({ top }) => top), ...(clear ? [] : marksUnder(head, printed).map(({ top }) => top - sizes.gap))];
        if (under.length === 0) {
            break;
        }
        ({ sign, clear } = placeInRow(anchor, ink, rowAt(Math.min(...under) - ink.height, ink), printed, sizes, end));
    }
    return sign;
}

/** Two boxes that share more than half a pixel: less is the rounding of boxes read back from the page. */
export function meet(one: Rect, other: Rect): boolean {
    return Math.min(one.right, other.right) - Math.max(one.left, other.left) > 0.5
        && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 0.5;
}

/** The row of a sign at `top`, its name centred beside its number. */
function rowAt(top: number, ink: SignInk): SignRow {
    const nameTop = top + (ink.height - ink.nameHeight) / 2;
    return { top, head: { top, bottom: top + ink.height }, name: { top: nameTop, bottom: nameTop + ink.nameHeight } };
}

/** How wide a number is with its first part's letter and a bookmark's flag. */
function headWidth(ink: SignInk, sizes: SignSizes): number {
    return flagAt(ink, sizes) + (ink.flag ?? 0);
}

/** How far right of the number's left a bookmark's flag stands: after the letter; with no flag, where the two end. */
function flagAt(ink: SignInk, sizes: SignSizes): number {
    return ink.number + (ink.letter > 0 ? sizes.gap + ink.letter : 0) + ((ink.flag ?? 0) > 0 ? sizes.gap : 0);
}

/**
 * A sign in its `row`: from the kit's place right of the barline, moved right past whatever is printed where it would
 * lie (`printed`, the boxes on its system), as long as the number, the letter and the flag still end inside their bar; where there
 * is no such room they stay at the kit's place, not `clear`. The name reaches to `end` at most, where the next sign
 * begins or the system ends, and never lies on what is printed: of the number's places the first with room for the whole
 * name is taken, else the one with the most, and the name is cut there; with no room for a letter of it beside any of
 * them it stands past what is printed.
 */
function placeInRow(anchor: SignAnchor, ink: SignInk, row: SignRow, printed: readonly Rect[], sizes: SignSizes, end: number): { sign: PlacedSign; clear: boolean } {
    const head = headWidth(ink, sizes);
    const home = anchor.x + sizes.numberRight;
    const inRow = printed.filter((mark) => mark.bottom > row.name.top && mark.top < row.name.bottom);
    const headAt = (from: number): number | null =>
        clearOf({ left: from, right: from + head, ...row.head }, printed, sizes.gap, Math.min(anchor.limit, end));
    const nameRoom = (nameAt: number): { nameAt: number; room: number; past: number } => {
        const next = inRow.filter((mark) => mark.right > nameAt).sort((a, b) => a.left - b.left)[0];
        return { nameAt, room: Math.min(ink.name, end - nameAt, (next?.left ?? Infinity) - sizes.gap - nameAt), past: (next?.right ?? Infinity) + sizes.gap };
    };
    const afterHead = head + sizes.gap;
    let left = headAt(home) ?? home;
    let name = nameRoom(left + afterHead);
    // Each place of the number starts past one more printed mark, so the places are no more than the marks.
    for (let tried = name; ink.name > 0 && name.room < ink.name;) {
        const further = headAt(tried.past);
        if (further === null) {
            break;
        }
        tried = nameRoom(further + afterHead);
        [left, name] = tried.room > name.room ? [further, tried] : [left, name];
    }
    // A name with less room than it is high would show no letter before its «…».
    const least = Math.min(ink.name, ink.height);
    if (ink.name > 0 && name.room < least) {
        const box = { left: name.nameAt, right: name.nameAt + least, ...row.name };
        name = nameRoom(clearOf(box, inRow, sizes.gap, end) ?? end);
    }
    const nameWidth = ink.name > 0 && name.room >= least ? name.room : 0;
    const sign = {
        top: row.top, number: left, letter: ink.letter > 0 ? left + ink.number + sizes.gap : null,
        flag: (ink.flag ?? 0) > 0 ? left + flagAt(ink, sizes) : null,
        name: nameWidth > 0 ? name.nameAt : null, nameWidth, right: nameWidth > 0 ? name.nameAt + nameWidth : left + head,
    };
    // A number wider than its bar is clear too with nothing printed under it.
    return { sign, clear: clearOf({ left, right: left + head, ...row.head }, printed, sizes.gap, Infinity) === left };
}

/** The marks `box` would lie on. */
export function marksUnder(box: Rect, printed: readonly Rect[]): Rect[] {
    return printed.filter((mark) => mark.right > box.left && mark.left < box.right && mark.bottom > box.top && mark.top < box.bottom);
}

/**
 * The left a box takes when it moves right until nothing printed lies under it, `gap` clear of each thing it passes;
 * null when it would then end past `limit`.
 */
export function clearOf(box: Rect, printed: readonly Rect[], gap: number, limit: number): number | null {
    const width = box.right - box.left;
    let left = box.left;
    // Each pass moves past at least one box, so the passes are no more than the boxes.
    for (let pass = 0; pass <= printed.length; pass++) {
        const under = marksUnder({ ...box, left, right: left + width }, printed);
        if (under.length === 0) {
            return left + width <= limit ? left : null;
        }
        left = Math.max(...under.map((mark) => mark.right)) + gap;
    }
    return null;
}

/** A touch target `side` wide at least and `side` high, centred on a word `width` wide at `left` whose middle is at `middle`. */
export function targetOver(left: number, width: number, middle: number, side: number): Rect {
    const wide = Math.max(width, side);
    const centre = left + width / 2;
    return { left: centre - wide / 2, right: centre + wide / 2, top: middle - side / 2, bottom: middle + side / 2 };
}

/**
 * Close targets share the room between them: two on one system that overlap meet halfway between the words they stand
 * on, so each is still pressed where it is drawn (a number and the letter right after it). `targets` in any order;
 * changed in place.
 */
export function splitTargets(targets: readonly { rect: Rect; system: number }[]): void {
    const ordered = [...targets].sort((a, b) => a.system - b.system || centre(a.rect) - centre(b.rect));
    ordered.forEach((target, index) => {
        const next = ordered[index + 1];
        if (next === undefined || next.system !== target.system || target.rect.right <= next.rect.left
            || target.rect.bottom <= next.rect.top || next.rect.bottom <= target.rect.top) {
            return;
        }
        const half = (centre(target.rect) + centre(next.rect)) / 2;
        target.rect.right = half;
        next.rect.left = half;
    });
}

/** The middle of a box across. */
export function centre(rect: Rect): number {
    return (rect.left + rect.right) / 2;
}

// MARK: the pencil's boundary tool

/**
 * Where a boundary may stand in a bar: its two barlines and the starts of its notes between them (`onsets`), in time
 * order, each once.
 */
export function boundaryStops(bar: { tick: number; end: number }, onsets: readonly number[]): number[] {
    const inside = onsets.filter((onset) => onset > bar.tick && onset < bar.end);
    return [...new Set([bar.tick, ...inside, bar.end])].sort((a, b) => a - b);
}

/** Of the `stops`, the nearest to `tick`, the earlier of two as near; undefined with none. */
export function nearestStop(stops: readonly number[], tick: number): number | undefined {
    let best: number | undefined;
    for (const stop of stops) {
        if (best === undefined || Math.abs(stop - tick) < Math.abs(best - tick)) {
            best = stop;
        }
    }
    return best;
}

/**
 * The stop nearest `x` across a bar whose time runs through `points` (its onsets with their x, as the playhead crosses
 * it). In the piece's last bar, which ends at the piece's end, a tap past the last note so lands at its right barline:
 * the boundary there closes the last phrase (brief 4.3.11; Andrei's answer of 22.12).
 */
export function stopIn(bar: Rect & { tick: number; end: number }, points: readonly { tick: number; x: number }[], x: number): number | undefined {
    return nearestStop(boundaryStops(bar, points.map((point) => point.tick)), tickInBar(bar, points, x));
}

/** What a tap of the boundary tool asks for: a boundary set at a tick, or the one that stands there taken away. */
export type BoundaryTap = { set: number } | { remove: number };

/**
 * A tap of the boundary tool at the stop `at` (canvas B-17): the boundary that stands there (`boundaries`: the phrases'
 * and the parts') is taken away, else one is set there. Null at the piece's start, where the first phrase starts and
 * no boundary can stand.
 */
export function boundaryTap(boundaries: readonly number[], at: number): BoundaryTap | null {
    if (at <= 0) {
        return null;
    }
    return boundaries.includes(at) ? { remove: at } : { set: at };
}

/**
 * Where «Разделить здесь» sets a boundary for the cursor at `tick` (canvas F-11): at the first note to start from the cursor on, in its
 * bar or a later one, where music-core sets it. `onsets` answers the notes' starts up to a tick, in time order. Null where that would
 * divide no phrase in two: outside them all, at a phrase's first note, or past its last.
 */
export function divideStop(phrases: readonly PagePhraseMark[], onsets: (end: number) => readonly number[], tick: number): number | null {
    const divided = phrases.find((phrase) => tick > phrase.tick && tick < phrase.end);
    return divided === undefined ? null : onsets(divided.end).find((onset) => onset >= tick && onset < divided.end) ?? null;
}

/** A boundary the tool shows: a phrase's start or its end, the two at once where two phrases touch, or a part's start. */
export interface PhraseBoundary {
    at: number;
    /** Where what ends there starts, a phrase or a part; null where no phrase holds the music before it. */
    before: number | null;
    /** Where what starts there ends; null where no phrase holds the music after it. */
    after: number | null;
    /** The first and the last tick it may be moved to, as music-core moves it. */
    low: number;
    high: number;
}

/**
 * The boundaries of the musician's phrases (`phrases`, in time order), each once: every phrase's start and end but the
 * piece's own start, where no boundary stands, and between them every part's. What ends or starts at a boundary keeps some
 * music as it moves; one with music no phrase holds beside it goes as far as the next phrase that way, which it may
 * touch, or to the piece's end.
 */
export function phraseBoundaries(phrases: readonly PagePhraseMark[], pieceEnd: number | null): PhraseBoundary[] {
    const edges = [...new Set(phrases.flatMap((phrase) => [phrase.tick, phrase.end]))].filter((at) => at > 0).sort((a, b) => a - b);
    const ofPhrases = edges.map((at): PhraseBoundary => {
        const before = phrases.find((phrase) => phrase.end === at)?.tick ?? null;
        const after = phrases.find((phrase) => phrase.tick === at)?.end ?? null;
        return {
            at, before, after,
            low: before === null ? Math.max(0, ...phrases.map((phrase) => phrase.end).filter((end) => end < at)) : before + 1,
            high: after === null ? Math.min(pieceEnd ?? Infinity, ...phrases.map((phrase) => phrase.tick).filter((tick) => tick > at)) : after - 1,
        };
    });
    const ofParts = phrases.flatMap((phrase) => {
        const starts = [...(phrase.parts ?? []).map((part) => part.tick), phrase.end];
        return starts.slice(1, -1).map((at, index): PhraseBoundary =>
            ({ at, before: starts[index], after: starts[index + 2], low: starts[index] + 1, high: starts[index + 2] - 1 }));
    });
    return [...ofPhrases, ...ofParts];
}

/** Where a `boundary` dragged to the stop `to` may be let go: null where it stands already and where music-core moves it no more. */
export function boundaryDrop({ at, low, high }: PhraseBoundary, to: number | undefined): number | null {
    return to === undefined || to === at || to < low || to > high ? null : to;
}

/**
 * What a `boundary` let go at `to` would end and start, as B-17 writes it: «0.3–4.2 · 4.3–8», each as the screen writes a
 * stretch (`stretchSpan`), and one of the two alone where no phrase holds the music on the other side; "" while the bars
 * are not known.
 */
export function boundaryCaption(bars: readonly NumberedBar[], { before, after }: PhraseBoundary, to: number, pieceEnd: number | null): string {
    const stretch = (from: number | null, end: number | null): string => from === null || end === null ? "" : stretchSpan(bars, from, end, pieceEnd);
    return [stretch(before, to), stretch(to, after)].filter((part) => part !== "").join(" · ");
}
