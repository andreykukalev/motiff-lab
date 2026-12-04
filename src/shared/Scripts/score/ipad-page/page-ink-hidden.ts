// The player's ink on notes that are not the written ones (version 1.10, «Другая тональность»): on a guitar version and on
// the piece in another key the pen's strokes lie over the written notes and would fall beside the others, so they are
// hidden (Web/score.css, `data-ink-hidden`), not deleted: the marks stay kept as they are (page-ink.ts draws them).
import type { PageCommands } from "../page-contract.js";

/** The ink hidden or shown again, as Swift's `ScoreController.penRefusal` says of the notes shown. */
export function inkHidden({ on }: Parameters<PageCommands["inkHidden"]>[0]): void {
    document.body.toggleAttribute("data-ink-hidden", on === true);
}
