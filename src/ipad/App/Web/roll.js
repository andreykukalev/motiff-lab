// The falling notes of the window «Падающие ноты» (Scripts/roll/falling-notes.ts) and the two hands' rhythm (roll-rhythm.ts) in the iPad
// app. Swift drives the page through window.roll, and what the musician does comes back as a message: the lanes led under
// the line of the sound (`drag`), a place tapped (`seek`), the empty paper touched (`blank`), a key pressed or let go
// (`key`), how much is in view, of the lanes or of the rhythm (`zoom`) and Space (`space`). Swift says where the player is about 30 times a second (`position`); the view goes on between.
// The contract of both sides: tests/contracts/roll-page.json.
import { FallingNotes } from "../roll/falling-notes.js";
import { RollRhythm } from "../roll/roll-rhythm.js";
import { THEME_CHANGED } from "../layout/theme.js";

function post(message) {
    window.webkit?.messageHandlers?.roll?.postMessage(message);
}

const root = document.getElementById("lanes");
const view = new FallingNotes(root, {
    drag: ({ phase, handle, tick }) => post({ drag: { phase, handle, tick } }),
    seek: (tick) => post({ seek: { tick } }),
    paper: () => post({ blank: true }),
    key: (pitch, down) => post({ key: { pitch, down } }),
    zoom: (report) => post({ zoom: report }),
});
// The two hands' rhythm (B-42), shown in the lanes' place while Swift hands one in; a tap on it moves the sound there.
const rhythmView = new RollRhythm(document.body, {
    seek: (tick) => post({ seek: { tick } }),
    paper: () => post({ blank: true }),
    zoom: (report) => post({ zoom: report }),
});

document.addEventListener("keydown", (event) => {
    if (event.code === "Space" && !event.repeat) {
        event.preventDefault();
        post({ space: true });
    }
});

/** Shows a piece: music-core's `roll` answer, its notes' names as they are named now, a C's key's name, the appearance. */
function load({ roll, names, keyC, dark }) {
    theme(dark);
    view.load({ ids: roll.ids, notes: roll.notes, bars: roll.bars }, names, keyC);
}

function theme(dark) {
    // The kit's dark theme (polka-tokens.css): the lanes and the rhythm read their palette again.
    document.documentElement.toggleAttribute("data-polka-theme", false);
    if (dark) {
        document.documentElement.setAttribute("data-polka-theme", "dark");
    }
    document.dispatchEvent(new Event(THEME_CHANGED));
    rhythmView.draw();
}

/** Where the player is: its tick, whether it plays, and the moment it was there, in ms of Swift's own clock. */
function position({ tick, playing, at }) {
    view.position({ tick, playing, at });
    rhythmView.position(tick);
}

/** The stretch that sounds, { start, end } in ticks, round and round or `once`; null for none. */
function passage(span) {
    view.setPassage(span ? { start: span.start, end: span.end } : null, span?.once);
}

/** A step of Swift's scale controls (fall-zoom.ts, `ZoomStep`), for what is shown. */
function zoom(step) {
    (rhythmView.shown ? rhythmView : view).step(step);
}

/**
 * «Ритм двух рук» (brief 4.4.13, canvas B-42): music-core's `rhythm.hands` answer as two lines in the lanes' place, with
 * the hands' names and the strip's words for a screen reader ({ right, left, aria }); no `hands` brings the lanes back.
 */
function rhythm({ hands, labels }) {
    const lanesBack = rhythmView.shown && !hands;
    root.hidden = Boolean(hands);
    rhythmView.show(hands ?? null, labels);
    if (lanesBack) {
        view.tellAgain();
    }
}

window.roll = { load, theme, position, passage, zoom, rhythm };
post("ready");
