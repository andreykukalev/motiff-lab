// «Две рядом» beside a panel (E-lines-14): one page of the two, and both again once the panel is gone.
import type { PageSize } from "../page-turn.js";
import { keptPage } from "./page-kept-line.js";

/** The two pages that stood side by side before one of them, `page`, was shown alone; null once both are back. */
let pair: { first: number; page: number } | null = null;

/**
 * The first page to show at the size `next`, in a view that began with page `first` at the size `was`: of two side by side,
 * one alone is the one with the line the musician works on, and while it shows, both come back as they stood.
 */
export function firstAt(first: number, was: PageSize | undefined, next: PageSize): number {
    const before = pair;
    if (was === "two" && next !== "two") {
        pair = { first, page: keptPage() ?? first };
        return pair.page;
    }
    if (was !== "two" && next === "two") {
        pair = null;
        return before?.page === first ? before.first : first;
    }
    return first;
}
