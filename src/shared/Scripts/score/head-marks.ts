// The marks that stand at noteheads over the engraved score (2.0 stage 3; kit rules, «Отметки в нотах» and «Работа
// музыканта как опора», canvas B-22, B-92, B-93, O-01): the musician's own fingers, a fingering suggestion's digits and the
// names of the notes. They are a layer over the notes, never part of the engraving, so they move no note and
// cover no notehead. The musician's own digit stands beside its notehead, or beyond the note where the next note or sign
// is near (`HeadMarkRule`); what the app writes stands clear of its bar's staff and notes, over the upper staff and under
// the lower, the marks of the notes struck together stacked outward in the order of the notes, a name beyond the digits. A
// name (canvas IN-28) stands nearer, just clear of the bar's stems and beams, so a bar's names are one line.
// Pure: where each mark stands from the score's geometry (score-geometry.ts), and which notehead a touch beside one means.
import type { Rect } from "./page-reader.js";

/** Whose mark it is: the musician's own finger, the app's suggested finger, or the name of the note. */
export type HeadMarkKind = "own" | "suggested" | "name";

/** A mark to draw at the note `id`. */
export interface HeadMark {
    id: string;
    /** A name's sign is its last character, ♯ or ♭: it hangs right of the name, whose own middle is over the note. */
    text: string;
    kind: HeadMarkKind;
    /** A suggested finger where the suggestion's ways give different ones: drawn with a broken frame. */
    differ?: boolean;
}

/**
 * An engraved notehead as the score's geometry has it (ScoreNote): its box, the index of its bar, its staff's number, the
 * free width right of it and the y of its stem's far end.
 */
export interface Head extends Rect {
    id: string;
    bar: number;
    staff: number;
    cx: number;
    room: number;
    stemEnd?: number;
}

/** A bar's staves as the score's geometry has them (ScoreBar). */
export interface HeadBar {
    staves: readonly { n: number; top: number; bottom: number; space: number }[];
}

/**
 * A mark where it stands. "above" and "below": `x` its middle, `y` the line it stands clear of, `row` how many marks of
 * its group lie between it and that line. "beside": `x` its left edge, `y` the middle of its group's column, `row` how
 * many lines its own middle is under that one (over it when negative).
 */
export interface PlacedHeadMark extends HeadMark {
    x: number;
    y: number;
    at: "above" | "below" | "beside";
    row: number;
}

/**
 * The kit's rule for the musician's own digit, in screen pixels (kit rules, the row «Свои пальцы»; `typography.hand-digit`
 * in design/polka/tokens.json, 22 Dec 2026; the three measures `hand-digit-*`): it stands `beside` right of its notehead;
 * with less than `room` to the next note or sign on the right it goes over the right hand's note and under the left
 * hand's, `clear` of the notehead or of the stem's end, the farther from the staff. A name stands `name` clear of its
 * bar's staff, noteheads, stems and beams (instruction of 29 Dec, part 8).
 */
export interface HeadMarkRule {
    beside: number;
    room: number;
    clear: number;
    name: number;
}

type Marked = { mark: HeadMark; head: Head };

/**
 * The own digits of the notes struck together on a staff, a column in the order of the notes (the top note's digit the
 * highest): beside the notes, middle to middle, or, where one of them has no room on the right, beyond them (`below`
 * for the left hand's staff), in the middle of the notehead nearest the digits.
 */
function placeOwn(digits: readonly Marked[], below: boolean, rule: HeadMarkRule): PlacedHeadMark[] {
    if (digits.length === 0) {
        return [];
    }
    const down = [...digits].sort((a, b) => a.head.top - b.head.top);
    const heads = down.map(({ head }) => head);
    if (heads.every((head) => head.room >= rule.room)) {
        const x = Math.max(...heads.map((head) => head.right)) + rule.beside;
        const y = (heads[0].top + heads[heads.length - 1].bottom) / 2;
        return down.map(({ mark }, index) => ({ ...mark, x, y, at: "beside", row: index - (down.length - 1) / 2 }));
    }
    const outward = below ? down : down.reverse();
    const nearest = below ? heads[heads.length - 1] : heads[0];
    const y = below
        ? Math.max(...heads.map((head) => Math.max(head.bottom, head.stemEnd ?? head.bottom))) + rule.clear
        : Math.min(...heads.map((head) => Math.min(head.top, head.stemEnd ?? head.top))) - rule.clear;
    return outward.map(({ mark }, row) => ({ ...mark, x: nearest.cx, y, at: below ? "below" : "above", row }));
}

/**
 * Where each of `marks` stands among the engraved `heads` of the `bars`; a mark whose note is not engraved now is left
 * out. The musician's own digits stand by their notes as `rule` says (`placeOwn`). What the app writes stands over its
 * staff, or under it on the last staff of several (the left hand's), a staff space clear of the staff's lines and of
 * every notehead of its bar on that staff, so no mark lies on a note, a stem or a beam of its bar, and a row beyond the
 * own digits that stand on that side of the same notes. The marks of the notes struck together (`onsetOf`) stack outward over the note nearest
 * them: the digits in the order of the notes (over the staff the top note's digit is the highest, under it the bottom
 * note's the lowest), then the names.
 */
export function placeHeadMarks(
    marks: readonly HeadMark[],
    heads: readonly Head[],
    bars: readonly HeadBar[],
    onsetOf: (id: string) => number | undefined,
    rule: HeadMarkRule,
): PlacedHeadMark[] {
    if (marks.length === 0) {
        return [];
    }
    const byId = new Map(heads.map((head) => [head.id, head]));
    const reach = reachOf(heads);
    const groups = new Map<string, Marked[]>();
    for (const mark of marks) {
        const head = byId.get(mark.id);
        if (head !== undefined) {
            const key = `${head.bar} ${head.staff} ${onsetOf(head.id) ?? head.id}`;
            groups.set(key, [...(groups.get(key) ?? []), { mark, head }]);
        }
    }
    const placed: PlacedHeadMark[] = [];
    for (const group of groups.values()) {
        const first = group[0].head;
        const staves = bars[first.bar]?.staves ?? [];
        const staff = staves.find((one) => one.n === first.staff);
        const notes = reach.get(`${first.bar} ${first.staff}`);
        if (staff === undefined || notes === undefined) {
            continue;
        }
        const below = staves.length > 1 && staves.every((one) => one.n <= staff.n);
        const own = placeOwn(group.filter(({ mark }) => mark.kind === "own"), below, rule);
        const clear = below ? Math.max(staff.bottom, notes.bottom) + staff.space : Math.min(staff.top, notes.top) - staff.space;
        const line = below ? Math.max(staff.bottom, notes.stemBottom) + rule.name : Math.min(staff.top, notes.stemTop) - rule.name;
        const app = group.filter(({ mark }) => mark.kind !== "own");
        placed.push(...own, ...placeApp(app, below, app.every(({ mark }) => mark.kind === "name") ? line : clear, own.filter((digit) => digit.at !== "beside")));
    }
    return placed;
}

/** What the noteheads of each bar's staff reach, above and below, and what they reach with their stems, where the beams are. */
function reachOf(heads: readonly Head[]): Map<string, { top: number; bottom: number; stemTop: number; stemBottom: number }> {
    const reach = new Map<string, { top: number; bottom: number; stemTop: number; stemBottom: number }>();
    for (const head of heads) {
        const key = `${head.bar} ${head.staff}`;
        const had = reach.get(key) ?? { top: Infinity, bottom: -Infinity, stemTop: Infinity, stemBottom: -Infinity };
        reach.set(key, {
            top: Math.min(had.top, head.top),
            bottom: Math.max(had.bottom, head.bottom),
            stemTop: Math.min(had.stemTop, head.top, head.stemEnd ?? head.top),
            stemBottom: Math.max(had.stemBottom, head.bottom, head.stemEnd ?? head.bottom),
        });
    }
    return reach;
}

/**
 * What the app writes at the notes struck together on a staff, stacked outward from the line `clear` of the staff and
 * the bar's notes, or from the own digits that stand `beyond` the same notes, past them.
 */
function placeApp(app: readonly Marked[], below: boolean, clear: number, beyond: readonly PlacedHeadMark[]): PlacedHeadMark[] {
    const from = beyond.length === 0 ? clear : beyond[0].y;
    const y = below ? Math.max(clear, from) : Math.min(clear, from);
    // Nearest the staff first: under it from the top note down, over it from the bottom note up; a name after the digits.
    const outward = (head: Head) => (below ? head.top : -head.top);
    const ordered = [...app].sort((a, b) => Number(a.mark.kind === "name") - Number(b.mark.kind === "name") || outward(a.head) - outward(b.head));
    return ordered.map(({ mark }, row) => ({ ...mark, x: ordered[0].head.cx, y, at: below ? "below" : "above", row: beyond.length + row }));
}

/**
 * The notehead a touch at (`x`, `y`) means: the one it lies on, else the nearest whose middle is within `reach` (half a
 * touch target: a notehead is far smaller than a fingertip); null when none is.
 */
export function nearestHead(x: number, y: number, heads: readonly (Rect & { id: string })[], reach: number): string | null {
    let best: string | null = null;
    let least = Infinity;
    for (const box of heads) {
        const inside = x >= box.left && x <= box.right && y >= box.top && y <= box.bottom;
        const away = inside ? 0 : Math.hypot(x - (box.left + box.right) / 2, y - (box.top + box.bottom) / 2);
        if (away <= reach && away < least) {
            best = box.id;
            least = away;
        }
    }
    return best;
}
