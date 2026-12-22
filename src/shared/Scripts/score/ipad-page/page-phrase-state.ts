// What the iPad's score page was last told of the musician's own phrases (page-phrases.ts, `phraseMarks`, `phraseSplit`
// and `showSelectedPhrase`, which alone write it): the phrases, the pencil's boundary tool and its words, where the
// piece ends, the phrase chosen and the split offered. The modules that draw the signs and run the tool read it.
import type { PagePhraseMark } from "../page-contract.js";
import type { NumberedBar } from "../phrase-signs.js";

export const shown: {
    phrases: PagePhraseMark[];
    /** The pencil's boundary tool on: the boundaries stand as lines to tap and drag, the numbers take no tap. */
    tool: boolean;
    /** The bars' starts with their printed numbers, for a dragged boundary's words; given while the tool is on. */
    bars: NumberedBar[];
    /** The beat a pickup starts on, which a stretch from it is written with («0.3–4»); null with no pickup. */
    pickupBeat: number | null;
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
} = { phrases: [], tool: false, bars: [], pickupBeat: null, pieceEnd: null, boundaryLabel: "", selected: null, split: null };

/**
 * Whether the pencil's boundary tool is on: the place layer and the cursor take no press then (page-selection.ts).
 * Never in sight-reading (page-concert.ts, `data-concert`), where the boundaries are not shown: Swift puts the pencil
 * away as it starts, and the page takes no tap or drag for the tool there either.
 */
export function phraseToolOn(): boolean {
    return shown.tool && !document.body.hasAttribute("data-concert");
}
