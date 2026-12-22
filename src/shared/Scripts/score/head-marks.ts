// The marks that stand at noteheads over the engraved score (2.0 stage 3; kit rules, «Отметки в нотах» and «Работа
// музыканта как опора», canvas B-22, B-92, B-93, O-01): the musician's own fingers, a fingering suggestion's digits and the
// names of the reference notes. They are a layer over the notes, never part of the engraving, so they move no note and
// cover no notehead: each stands clear of its bar's staff and notes, over the upper staff and under the lower, the marks
// of the notes struck together stacked outward in the order of the notes, a name beyond the digits. Pure: where each mark
// stands from the score's geometry (score-geometry.ts), and which notehead a touch beside one means.
import type { Rect } from "./page-reader.js";

/** Whose mark it is: the musician's own finger, the app's suggested finger, or the app's name of a reference note. */
export type HeadMarkKind = "own" | "suggested" | "anchor";

/** A mark to draw at the note `id`. */
export interface HeadMark {
    id: string;
    text: string;
    kind: HeadMarkKind;
    /** A suggested finger where the suggestion's ways give different ones: drawn with a broken frame. */
    differ?: boolean;
}

/** An engraved notehead as the score's geometry has it (ScoreNote): its box, the index of its bar and its staff's number. */
export interface Head extends Rect {
    id: string;
    bar: number;
    staff: number;
    cx: number;
}

/** A bar's staves as the score's geometry has them (ScoreBar). */
export interface HeadBar {
    staves: readonly { n: number; top: number; bottom: number; space: number }[];
}

/**
 * A mark where it stands: `x` its middle, `y` the line it stands clear of (above it, or `below` it), `row` how many
 * marks of its group lie between it and that line.
 */
export interface PlacedHeadMark extends HeadMark {
    x: number;
    y: number;
    below: boolean;
    row: number;
}

/**
 * Where each of `marks` stands among the engraved `heads` of the `bars`; a mark whose note is not engraved now is left
 * out. A mark stands over its staff, or under it on the last staff of several (the left hand's), a staff space clear of
 * the staff's lines and of every notehead of its bar on that staff, so no mark lies on a note, a stem or a beam of its
 * bar. The marks of the notes struck together (`onsetOf`) stack outward over the note nearest them: the digits in the
 * order of the notes (over the staff the top note's digit is the highest, under it the bottom note's the lowest), then
 * the names.
 */
export function placeHeadMarks(marks: readonly HeadMark[], heads: readonly Head[], bars: readonly HeadBar[], onsetOf: (id: string) => number | undefined): PlacedHeadMark[] {
    if (marks.length === 0) {
        return [];
    }
    const byId = new Map(heads.map((head) => [head.id, head]));
    // What the notes of each bar's staff reach, above and below.
    const reach = new Map<string, { top: number; bottom: number }>();
    for (const head of heads) {
        const key = `${head.bar} ${head.staff}`;
        const had = reach.get(key);
        reach.set(key, { top: Math.min(had?.top ?? Infinity, head.top), bottom: Math.max(had?.bottom ?? -Infinity, head.bottom) });
    }
    const groups = new Map<string, { mark: HeadMark; head: Head }[]>();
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
        const y = below ? Math.max(staff.bottom, notes.bottom) + staff.space : Math.min(staff.top, notes.top) - staff.space;
        // Nearest the staff first: under it from the top note down, over it from the bottom note up; a name after the digits.
        const outward = (head: Head) => (below ? head.top : -head.top);
        const ordered = [...group].sort((a, b) => Number(a.mark.kind === "anchor") - Number(b.mark.kind === "anchor") || outward(a.head) - outward(b.head));
        const x = ordered[0].head.cx;
        ordered.forEach(({ mark }, row) => placed.push({ ...mark, x, y, below, row }));
    }
    return placed;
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
