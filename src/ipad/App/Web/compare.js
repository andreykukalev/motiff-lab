// Two places of a piece one under the other as the app's PolkaCompareSheet loads them (`compare.html`): the functions it calls
// (`window.compare`) and the messages it hears (handler `compare`), the contract tests/contracts/compare-page.json. The places are
// TypeScript in Scripts/score/compare-sheet.ts.
import { CompareSheet } from "../score/compare-sheet.js";

const kit = getComputedStyle(document.documentElement);
const measure = (name) => parseFloat(kit.getPropertyValue(`--polka-${name}`));
const sheet = new CompareSheet(document.getElementById("sheet"), {
    side: () => parseFloat(getComputedStyle(document.querySelector("main")).paddingLeft),
    tile: measure("measure-compare-tile"),
    tileHeight: measure("measure-compare-tile-height"),
    gap: measure("space-sm"),
    head: measure("size-touch-min"),
    numbers: measure("space-xl"),
}, post);

function post(message) {
    window.webkit?.messageHandlers?.compare?.postMessage(message);
}

/** Both rows, engraved as one line, and what differs (compare-sheet.ts, `Compared`). */
function show({ notes, compared, rows, bars, differences, folds, text }) {
    sheet.show({ notes, compared, rows, bars, differences, folds, text });
}

/** What sounds: a row or a difference by its index; null: not that. */
function sound({ row, difference }) {
    sheet.sound({ row, difference });
}

/** Whether the panels round the places are away. */
function bare(away) {
    sheet.bare(away);
}

window.compare = { show, sound, bare };
post("ready");
