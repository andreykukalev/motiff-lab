// Where the sign of a place's labels of приёмы stands over the notes (kit «Полка», «Метки приёмов»; canvas T-01, T-02;
// brief 4.11.10): the kit's tag icon and the musician's word or words by hand, in pencil, above the start of the place,
// with no frame and no fill. It keeps off printed marks and never lies on a phrase's number or name: it moves right past
// them, as a phrase's number does (phrase-signs.ts `clearOf`), while it still starts in the place's first bar, else it
// stands a row higher, over them, and is its icon alone where there is no room for words. It never rises into the system
// above, whose notes are another place's: between close systems the icon stands in the numbers' row, after the number
// and its name. Its touch target keeps off those of the phrases' numbers, or shares the room with them. Kept free of the DOM, so Node tests the rule
// (tests/shared/label-signs.test.mjs); the iPad's page draws by it (ipad-page/page-labels.ts).
import type { Rect } from "./page-reader.js";
import { centre, clearOf, targetOver } from "./phrase-signs.js";

/** The sign's measures, the kit's (`--polka-measure-label-sign-*`, `--polka-measure-phrase-number-right`), in pixels. */
export interface LabelSizes {
    /** The sign's left from the place's start, and its top above the staff's top line. */
    right: number;
    above: number;
    /** The top of a phrase's number above the staff's top line. */
    numberAbove: number;
    /** How high a phrase's number is. */
    number: number;
    /** The icon's side, the least of the sign. */
    icon: number;
    /** The room it keeps from what it moves past. */
    gap: number;
    /** A touch target's side. */
    target: number;
}

/** Where a place stands on the page: its start's x, its top staff's top line, its first bar's right edge and its system's. */
export interface LabelAnchor {
    x: number;
    staffTop: number;
    bar: number;
    limit: number;
    /** How far right the icon alone may reach for the place: to where what follows it starts, or into the page's margin. */
    end: number;
    /** The foot of the staves of the system above, 0 with none: no sign rises over it, into another line's notes. */
    ceiling: number;
}

/** What stands round a sign, which it keeps clear of. */
export interface LabelAround {
    /** What is printed on its system and on the one above. */
    printed: readonly Rect[];
    /** The phrases' numbers and letters, and the labels' signs placed before it. */
    written: readonly Rect[];
    /** The phrases' names: they give way where the icon has no other room (`PlacedLabel.movesNames`). */
    names: readonly Rect[];
    /** The touch targets there: the numbers' with their names, the letters', and those of the signs placed before it. */
    targets: readonly Rect[];
}

/** A sign placed: its ink's left and top, and its touch target. */
export interface PlacedLabel {
    left: number;
    top: number;
    /** How wide it is drawn: less than its words are where they are cut. */
    width: number;
    target: Rect;
    /** The names that reach under it are to give way (`nameBeside`): the icon had no other room in its place. */
    movesNames?: boolean;
}

/** The rows over a sign's own that it may rise to: over a phrase's number and name, and over the piece's title. */
const ROWS_ABOVE = 3;

/** The least of a sign with its words cut, in touch targets: a letter and «…» say no more than the icon alone. */
const WORDS_LEAST = 2;

/**
 * The sign of the labels of a place that starts at `anchor`, `words` wide and `height` high: from its place right of
 * the start, moved right past whatever is printed or written by hand where it would lie, and until its target lies on
 * none of the touch targets there, while it still starts in the place's first bar. With no such room it rises a row at a
 * time, never into the system above nor off the page. Words that would run past the system's end are cut there, while a
 * word or so of them shows. With no room for words the icon stands alone (`placeIcon`). The target is a touch target
 * high and at least as wide: centred on the ink, in a row above ending where the numbers' targets begin.
 */
export function placeLabel(anchor: LabelAnchor, words: number, height: number, around: LabelAround, sizes: LabelSizes): PlacedLabel {
    const top = anchor.staffTop - sizes.above;
    const home = anchor.x + sizes.right;
    const taken = [...around.printed, ...around.written, ...around.names];
    const width = Math.min(words, Math.max(anchor.limit - home, sizes.target * WORDS_LEAST));
    for (let rows = 0; rows <= ROWS_ABOVE && top - rows * height >= anchor.ceiling; rows++) {
        const rowTop = top - rows * height;
        const middle = rows === 0 ? top + height / 2 : rowTop + height - sizes.target / 2;
        const placed = inRow(boxAt(home, width, rowTop, height), middle, Math.min(anchor.bar, anchor.limit - width), taken, around.targets, sizes);
        if (placed !== null) {
            return placed;
        }
    }
    const icon = placeIcon(anchor, taken, around, sizes);
    // The icon stands in the middle of the sign's height.
    return { ...icon, top: icon.top - (height - sizes.icon) / 2 };
}

/**
 * The icon alone, always over its own place and never in the system above. Over the row of the phrases' numbers and their
 * touch targets, in the first bar; else, between close systems, in the numbers' row: right of the number and its name,
 * else at the place's end, where the name gives way to it. With no room there for a whole touch target it shares the
 * room with the targets beside it, over its own system's print if need be, as a number stands; and where the place is
 * too narrow for a number and an icon, under the number.
 */
function placeIcon(anchor: LabelAnchor, taken: readonly Rect[], around: LabelAround, sizes: LabelSizes): PlacedLabel {
    const side = sizes.icon;
    const home = anchor.x + sizes.right;
    const numbers = anchor.staffTop - sizes.numberAbove;
    if (numbers - side >= anchor.ceiling) {
        const over = inRow(boxAt(home, side, numbers - side, side), numbers - sizes.target / 2, Math.min(anchor.bar, anchor.limit - side), taken, around.targets, sizes);
        if (over !== null) {
            return over;
        }
    }
    // Its target starts at the row's top, as the numbers' do, so the row over it keeps its own.
    const middle = numbers + sizes.target / 2;
    const ink = boxAt(home, side, numbers + (sizes.number - side) / 2, side);
    const last = anchor.end - side;
    const fixed = [...around.printed, ...around.written];
    const bare = around.targets.map((target) => withoutName(target, around, sizes));
    const after = inRow(ink, middle, last, taken, around.targets, sizes);
    if (after !== null) {
        return after;
    }
    const atEnd = fromTheEnd(ink, middle, last, fixed, bare, sizes);
    if (atEnd !== null) {
        return { ...atEnd, movesNames: true };
    }
    const left = clearOf(ink, fixed, sizes.gap, anchor.end) ?? clearOf(ink, around.written, sizes.gap, anchor.end);
    if (left !== null) {
        const target = sharedTarget(boxAt(left, side, ink.top, side), targetOver(left, side, middle, sizes.target), bare);
        return { left, top: ink.top, width: side, target, movesNames: true };
    }
    const under = boxAt(home, side, anchor.staffTop - side, side);
    const at = clearOf(under, around.written, sizes.gap, anchor.end) ?? home;
    // No lower than the staff, whose notes take their own taps, and no higher than its ink: the number over it takes its tap.
    const target = { ...targetOver(at, side, middle, sizes.target), top: under.top, bottom: under.bottom };
    return { left: at, top: under.top, width: side, target };
}

/** Whether `target` takes the taps of the name at `name`, its number's: it starts left of it. The next number's may reach under the name too. */
export function takesName(target: Rect, name: Rect): boolean {
    return target.left < name.left && meet(target, name);
}

/**
 * Where a name goes that reaches under a label's `icon`: cut before it, or moved right after it where more of it shows
 * there, clear of what is `printed` in its row and before the next sign `written` there or the system's end, `limit`.
 * Null where no letter of it has room.
 */
export function nameBeside(name: Rect, icon: PlacedLabel, { printed, written }: Pick<LabelAround, "printed" | "written">, limit: number, gap: number): Rect | null {
    const inRow = (box: Rect): boolean => box.bottom > name.top && box.top < name.bottom;
    const from = icon.left + icon.width + gap;
    const next = Math.min(limit, ...written.filter((sign) => sign.left >= from && inRow(sign)).map((sign) => sign.left - gap));
    const marks = printed.filter((mark) => inRow(mark) && mark.right + gap > from);
    // From the icon and from past each mark: to the first mark that ends further right, or to the next sign.
    const rooms = [from, ...marks.map((mark) => mark.right + gap)].map((left) => {
        const room = Math.min(next, ...marks.filter((mark) => mark.right + gap > left).map((mark) => mark.left - gap));
        return { ...name, left, right: Math.min(left + name.right - name.left, room) };
    }).sort((one, other) => one.left - other.left);
    const before = { ...name, right: Math.min(icon.left - gap, icon.target.left) };
    const widest = [before, ...rooms].reduce((best, room) => room.right - room.left > best.right - best.left ? room : best);
    return widest.right - widest.left >= name.bottom - name.top ? widest : null;
}

function boxAt(left: number, width: number, top: number, height: number): Rect {
    return { left, top, right: left + width, bottom: top + height };
}

/** A number's touch target as it is with its name cut away: it takes its name too (page-phrases.ts). */
function withoutName(target: Rect, { names, written }: LabelAround, sizes: LabelSizes): Rect {
    const named = names.some((name) => takesName(target, name));
    const number = named ? written.find((sign) => meet(sign, target)) : undefined;
    return number === undefined ? target : { ...target, right: Math.min(target.right, centre(number) + sizes.target / 2) };
}

/** `inRow` from the other side: the last clear place of `ink` that starts no further right than `last` and no further left than it does. */
function fromTheEnd(ink: Rect, targetMiddle: number, last: number, taken: readonly Rect[], targets: readonly Rect[], sizes: LabelSizes): PlacedLabel | null {
    const mirrored = (box: Rect): Rect => ({ ...box, left: -box.right, right: -box.left });
    const width = ink.right - ink.left;
    const placed = last < ink.left ? null
        : inRow(mirrored({ ...ink, left: last, right: last + width }), targetMiddle, -ink.right, taken.map(mirrored), targets.map(mirrored), sizes);
    return placed && { ...placed, left: -placed.left - width, target: mirrored(placed.target) };
}

/**
 * What the `others` beside it leave of a target over `ink`: with one that reaches under the ink it meets halfway between
 * the two, as two close phrases' targets do (phrase-signs.ts `splitTargets`).
 */
function sharedTarget(ink: Rect, target: Rect, others: readonly Rect[]): Rect {
    const shared = { ...target };
    for (const other of others.filter((each) => meet(target, each))) {
        const half = (centre(other) + centre(ink)) / 2;
        if (centre(other) < centre(ink)) {
            shared.left = Math.max(shared.left, other.right <= ink.left ? other.right : half);
        } else {
            shared.right = Math.min(shared.right, other.left >= ink.right ? other.left : half);
        }
    }
    return shared;
}

/** `ink` moved right along its row until it and its target are clear, starting no further right than `last`; else null. */
function inRow(ink: Rect, targetMiddle: number, last: number, taken: readonly Rect[], targets: readonly Rect[], sizes: LabelSizes): PlacedLabel | null {
    const width = ink.right - ink.left;
    let from = ink.left;
    // Each pass moves the sign right past a target at least, so the passes are no more than the targets.
    for (let pass = 0; pass <= targets.length; pass++) {
        const left = clearOf({ ...ink, left: from, right: from + width }, taken, sizes.gap, last + width);
        if (left === null) {
            return null;
        }
        const target = targetOver(left, width, targetMiddle, sizes.target);
        const under = targets.filter((other) => meet(target, other));
        if (under.length === 0) {
            return { left, top: ink.top, width, target };
        }
        // Its target starts where the last of those ends: the ink stands in the target's middle.
        from = Math.max(...under.map((other) => other.right)) + (target.right - target.left - width) / 2;
    }
    return null;
}

/** Two boxes that share more than half a pixel: less is the rounding of boxes read back from the page. */
export function meet(one: Rect, other: Rect): boolean {
    return Math.min(one.right, other.right) - Math.max(one.left, other.left) > 0.5
        && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 0.5;
}
