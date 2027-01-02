// What the iPad's score page was last told of the musician's own phrases (page-phrases.ts, `phraseMarks`,
// `bookmarks` and `showSelectedPhrase`, which alone write it): the phrases, the pencil's boundary tool and its words, where the
// piece ends, the phrase chosen, the bookmarks' starts and the names of places. The modules that draw the signs and run the tool read it.
import type { NumberedBar } from "../bar-numerals.js";
import type { PagePhraseMark, PagePlaceName } from "../page-sign-marks.js";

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
    /** «Разделить здесь», the words of the button at the cursor (page-phrase-divide.ts). */
    divideLabel: string;
    /** The phrase the selection is, or whose part it is (Swift's `select`): its parts' letters show; null for none. */
    selected: number | null;
    /** Where the bookmarks start: a flag stands there. */
    flags: ReadonlySet<number>;
    /** The places the musician named that are no own phrase, by where they start. */
    names: readonly PagePlaceName[];
    /** The layer «имена мест» is off: no flag and no name is drawn. */
    placesHidden: boolean;
} = { phrases: [], tool: false, bars: [], pieceEnd: null, boundaryLabel: "", divideLabel: "", selected: null, flags: new Set(), names: [], placesHidden: false };

/** The flags and the names as drawn: none while their layer is off, so that no sign that shows keeps clear of one that does not. */
export function shownPlaces(): Pick<typeof shown, "flags" | "names"> {
    return shown.placesHidden ? { flags: new Set(), names: [] } : shown;
}

/**
 * Whether the pencil's boundary tool is on: the place layer and the cursor take no press then (page-selection.ts).
 * Never in sight-reading (page-concert.ts, `data-concert`), where the boundaries are not shown: Swift puts the pencil
 * away as it starts, and the page takes no tap or drag for the tool there either.
 */
export function phraseToolOn(): boolean {
    return shown.tool && !document.body.hasAttribute("data-concert");
}
