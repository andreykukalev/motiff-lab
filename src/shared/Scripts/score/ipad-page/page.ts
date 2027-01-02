// The score in the iPad app (decision record 0019 section 1.4; 0031 step 11): Verovio's A4 pages, and over them the marks
// and the selection drawn by the shared score modules (Scripts/score), as one page that Swift fills through `window.motiff`
// and that tells Swift what the player did through `webkit.messageHandlers.score`, both as Scripts/score/page-contract.ts
// types them. Web/score.html loads it through Web/score.js. Each part is its own module beside this one
// (docs/code-map/score-page.md); here they are put on the page in the order their listeners must run, and offered to
// Swift. The phrases are not brackets (Andrei, 2026-11-13, #479 item 14: the strip above the top staff read as an extra
// staff line): the musician's own phrases are pencil signs (kit «Полка», page-phrases.ts).
import type { PageCommands } from "../page-contract.js";
import { showEnd } from "./page-ends.js";
import { frames, inView, inset, layout, listenResize, listenScroll, roomForSigns, show } from "./page-layout.js";
import { anchor, draw, rub, rubEnd, strokeShown } from "./page-ink.js";
import { inkHidden } from "./page-ink-hidden.js";
import { layers, notes } from "./page-marks.js";
import { checks } from "./page-checks.js";
import { showVersion } from "./page-versions.js";
import { wholeLine } from "./page-whole-line.js";
import { labelMarks } from "./page-labels.js";
import { listenLabelCarry, moveLabel } from "./page-label-carry.js";
import { lead } from "./page-lead.js";
import { listenPhraseTool } from "./page-phrase-tool.js";
import { bookmarks, followFonts, phraseMarks, placePhrases } from "./page-phrases.js";
import { placeOffer } from "./page-place-offer.js";
import { coverCut, listenCutLine, onlyWholeLines } from "./page-cut-line.js";
import { beats, clearLeft, installMenu, installSelection, menuClosed, menuMoved, menuSize, select } from "./page-selection.js";
import { installColouring } from "./page-colouring.js";
import { drawHeads, installPlayheads, playheads, returnToPlayhead } from "./page-playheads.js";
import { turnedByHand } from "./page-following.js";
import { listenSheetView, showStretch } from "./page-sheet-view.js";
import { listenHandScroll, playing, writing } from "./page-sounding.js";
import { input, listenPointerKind, listenTaps, mode, pen } from "./page-taps.js";
import { barAt, onPaper, pressSign } from "./page-stylus.js";
import { listenPalm } from "./page-palm.js";
import { highlight } from "./page-rings.js";
import { forgetMark, listenMarkPress } from "./page-mark-place.js";
import { firstTickOn, lineAt, outline, placeAt, reveal, showPage, showStep, showTick, standAt } from "./page-navigation.js";
import { excerptPicture } from "./page-pictures.js";
import { wholePicture } from "./page-whole-piece.js";
import { pageView, turn } from "./page-turning.js";
import { listenTurning } from "./page-row-rest.js";
import { fallHold, fallLines } from "./page-fall-sheet.js";
import { arrive, leave, listenMoving } from "./page-motion.js";
import { arriveLines } from "./page-lines-motion.js";
import { listenLateClicks, touched } from "./page-touch.js";
import { concert } from "./page-concert.js";
import { notesOnly } from "./page-notes-only.js";
import { guitar } from "./page-guitar.js";
import { fingering } from "./page-fingering.js";
import { noteNames } from "./page-reading.js";
import { signFrame, signs } from "./page-signs.js";
import { closed } from "./page-closed.js";
import { count } from "./page-count.js";
import { differs } from "./page-differs.js";
import { chords } from "./page-chords.js";
import { asked } from "./page-asked.js";
import { trace } from "./page-trace.js";
import { tries } from "./page-tries.js";

// The page's own listeners first, then the layers', each pointer's press reaching them in this order.
listenPalm();
listenPointerKind();
listenLateClicks();
listenMarkPress();
listenScroll();
installSelection();
installColouring();
installPlayheads();
installMenu();
listenTaps();
listenPhraseTool();
listenLabelCarry();
listenResize();
listenHandScroll();
listenTurning();
listenSheetView();
listenCutLine();
listenMoving();
followFonts(roomForSigns);

/** A command that draws signs over the systems or puts sight-reading on or off: the systems with room for them, the standing cursor's head clear of them, and the paper over the system the view's foot cuts laid from the highest of them. */
function overPaper<Given, Taken>(command: (given: Given) => Taken): (given: Given) => Taken {
    return (given) => {
        const taken = command(given);
        roomForSigns();
        drawHeads();
        coverCut();
        return taken;
    };
}

/** The count drawn, and what is written at the notes placed again, clear of it. */
const countAmongSigns: typeof count = (asked) => {
    const placed = count(asked);
    placePhrases();
    return placed;
};

window.motiff = { show, layout, anchor, rub, rubEnd, input, draw, frames, inView, select: overPaper(select), menuSize, menuMoved, menuClosed, pen, beats, inset, highlight, bookmarks: overPaper(bookmarks), clearLeft, outline, excerptPicture, showPage, showTick, firstTickOn, placeAt, lineAt, standAt, reveal, showStretch, byHand: turnedByHand, showStep, notes, checks: overPaper(checks), performance: showVersion, phraseMarks: overPaper(phraseMarks), placeOffer, wholeLine, onlyWholeLines, labelMarks: overPaper(labelMarks), moveLabel, lead, layers: overPaper(layers), playing, returnToPlayhead, mode, playheads, writing, pressSign, onPaper, barAt, markForgotten: forgetMark, pageView, fallLines, fallHold, leave, arrive, arriveLines, turn, showEnd, concert: overPaper(concert), notesOnly: overPaper(notesOnly), guitar, inkHidden, fingering: overPaper(fingering), closed, count: countAmongSigns, differs, noteNames, signs, signFrame, chords, trace, asked, tries: overPaper(tries), wholePicture, strokeShown, touched } satisfies PageCommands;
window.webkit?.messageHandlers?.score?.postMessage("ready");
