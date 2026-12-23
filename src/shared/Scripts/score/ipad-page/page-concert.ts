// Concert mode on the iPad's score page (decision record 0036 section 4, the spec score-reading section 5, v1.7 e-7): only
// the pages and the player's marks show (Web/score.css, `data-concert`: the pen's strokes, the colouring and the bookmarks
// stay; the selection, the playheads, the phrase marks, the analysis, Check's flags, the versions' marks, the margin
// notes' markers and Expand's card go). The touches never reach the page then: Swift's cover takes them (ConcertCover).
import type { PageCommands } from "../page-contract.js";
import { placePhrases } from "./page-phrases.js";

/** Concert mode on or off, as Swift's PageViewModel has it. */
export function concert({ on }: Parameters<PageCommands["concert"]>[0]): void {
    const was = document.body.hasAttribute("data-concert");
    document.body.toggleAttribute("data-concert", on === true);
    if (was && on !== true) {
        // Signs drawn while they were hidden had no width to be placed by.
        placePhrases();
    }
}
