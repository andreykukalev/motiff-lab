// The draft's sheet as the app's PolkaDraftPage loads it (`draft.html`): the functions it calls (`window.draft`) and the
// messages it hears (handler `draft`), the contract tests/contracts/draft-page.json. The sheet is TypeScript in
// Scripts/score/draft-sheet.ts; between two words of the player the sound goes on by the clock of the falling notes.
import { SoundClock } from "../roll/fall-clock.js";
import { DraftSheet } from "../score/draft-sheet.js";

const clock = new SoundClock();
const kit = getComputedStyle(document.documentElement);
const measure = (name) => parseFloat(kit.getPropertyValue(`--polka-measure-draft-${name}`));
const sheet = new DraftSheet(document.getElementById("sheet"), clock, { notes: measure("notes"), framePad: measure("frame-pad") }, post);

function post(message) {
    window.webkit?.messageHandlers?.draft?.postMessage(message);
}

/** The rows and their engraved notes (draft-sheet.ts, `Sheet`). */
function show({ notes, rows, open, editing, text }) {
    sheet.show({ notes, rows, open, editing, text });
}

/** The row chosen, by its variant. */
function choose(variant) {
    sheet.choose(variant);
}

/** Where the player is: { tick, playing, at }, `at` its own time in ms as it was there. */
function position({ tick, playing, at }) {
    if (playing && !clock.playing) {
        sheet.followAgain();
    }
    clock.hear({ tick, playing, at }, performance.now());
    sheet.draw();
}

/** The row's length in ticks, which sounds round and round or `once`. */
function passage({ end, once }) {
    clock.keepTo({ start: 0, end }, once);
}

/** Whether the panels round the sheet are away. */
function bare(away) {
    sheet.bare(away);
}

window.draft = { show, choose, position, passage, bare };
post("ready");
