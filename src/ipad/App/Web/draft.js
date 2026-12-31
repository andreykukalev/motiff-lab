// The draft's sheet as the app's PolkaDraftPage loads it (`draft.html`): the functions it calls (`window.draft`) and the
// messages it hears (handler `draft`), the contract tests/contracts/draft-page.json. The sheet is TypeScript in
// Scripts/score/draft-sheet.ts; between two words of the player the sound goes on by the clock of the falling notes.
import { SoundClock } from "../roll/fall-clock.js";
import { Arrival } from "../score/draft-rows.js";
import { DraftSheet } from "../score/draft-sheet.js";

const clock = new SoundClock();
const arrival = new Arrival();
const kit = getComputedStyle(document.documentElement);
const measure = (name) => parseFloat(kit.getPropertyValue(`--polka-measure-draft-${name}`));
const sheet = new DraftSheet(document.getElementById("sheet"), clock, { notes: measure("notes"), framePad: measure("frame-pad") }, post);

function post(message) {
    window.webkit?.messageHandlers?.draft?.postMessage(message);
}

/** The rows and their engraved notes (draft-sheet.ts, `Sheet`). */
function show({ notes, rows, open, text }) {
    sheet.show({ notes, rows, open, text });
}

/** The row chosen and the one it is compared with, null: by their variants. */
function choose({ variant, beside }) {
    sheet.choose({ variant, beside });
}

/** Where the player is: { tick, playing, at }, `at` its own time in ms as it was there. */
function position({ tick, playing, at }) {
    if (!arrival.takes(tick)) {
        return;
    }
    if (playing && !clock.playing) {
        sheet.followAgain();
    }
    clock.hear({ tick, playing, at }, performance.now());
    sheet.draw();
}

/** What sounds, round and round or `once`: its length in ticks, whose turn is when (draft-rows.ts, `Turn`), and where the sound
    goes on as this takes the place of another (`from`; null: it is where it was). */
function passage({ end, once, turns, from }) {
    clock.keepTo({ start: 0, end }, once);
    if (from !== null) {
        arrival.expect(from);
    }
    sheet.take(turns);
}

/** Whether the panels round the sheet are away. */
function bare(away) {
    sheet.bare(away);
}

window.draft = { show, choose, position, passage, bare };
post("ready");
