// What the iPad's score page was last told of the musician's own phrases (page-phrases.ts, `phraseMarks`, `phraseSplit`,
// `bookmarks` and `showSelectedPhrase`, which alone write it): the phrases, the pencil's boundary tool and its words, where the
// piece ends, the phrase chosen, the split offered and the bookmarks' starts. The modules that draw the signs and run the tool read it.
import type { NumberedBar } from "../bar-numerals.js";
import type { PagePhraseMark } from "../page-sign-marks.js";

export const shown: {
    phrases: PagePhraseMark[];
    /** The pencil's boundary tool on: the boundaries stand as lines to tap and drag, the numbers take no tap. */
    tool: boolean;
    /** The bars with their printed numbers and beats, for a dragged boundary's words; given while the tool is on. */
    bars: NumberedBar[];
    /**
     * Where the piece ends, as music-core has it: the page's last bar ends there (the pages do not know it, so that
     * bar's `end` is not finite), which makes its right barline a stop of the tool; null before the app has told it.
     */
    pieceEnd: number | null;
    /** What a screen reader says of a boundary's line. */
    boundaryLabel: string;
    /** The phrase the selection is, or whose part it is (Swift's `select`): its parts' letters show; null for none. */
    selected: number | null;
    /** Where «Разделить здесь» would set a part's boundary; null while it is not offered. */
    split: number | null;
    /** Where the bookmarks start: a flag stands there. */
    flags: ReadonlySet<number>;
} = { phrases: [], tool: false, bars: [], pieceEnd: null, boundaryLabel: "", selected: null, split: null, flags: new Set() };

/**
 * Whether the pencil's boundary tool is on: the place layer and the cursor take no press then (page-selection.ts).
 * Never in sight-reading (page-concert.ts, `data-concert`), where the boundaries are not shown: Swift puts the pencil
 * away as it starts, and the page takes no tap or drag for the tool there either.
 */
export function phraseToolOn(): boolean {
    return shown.tool && !document.body.hasAttribute("data-concert");
}
