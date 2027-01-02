// The falling notes of the window «Падающие ноты» (Scripts/roll/falling-notes.ts) and the two hands' rhythm
// (roll-rhythm.ts) in the iPad app. Swift drives the page through window.roll, and what the musician does comes back as a
// message: the lanes led under the line of the sound (`drag`), a lane tapped (`seek`), the empty paper touched (`blank`),
// a key pressed or let go (`key`), while notes are changed by hand the one chosen (`pick`) and where the finger left it
// (`change`), how much is in view, of the lanes or of the rhythm (`zoom`) and Space (`space`). Swift
// says where the player is about 30 times a second (`position`); the view goes on between.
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
    pick: (id) => post({ pick: { id } }),
    change: ({ id, pitch, onset, length }) => post({ change: { id, pitch, onset, length } }),
});
// The two hands' rhythm (IN-10), shown in the lanes' place while Swift hands one in, with the same moment at its line.
const rhythmView = new RollRhythm(document.body, {
    seek: (tick) => post({ seek: { tick } }),
    paper: () => post({ blank: true }),
    zoom: (report) => post({ zoom: report }),
}, view.sound);

document.addEventListener("keydown", (event) => {
    if (event.code === "Space" && !event.repeat) {
        event.preventDefault();
        post({ space: true });
    }
});

/** Shows a piece: music-core's `roll` answer with its notes' names, the appearance. */
function load({ roll, dark }) {
    theme(dark);
    view.load({ ids: roll.ids, notes: roll.notes, bars: roll.bars, names: roll.names.short });
}

function theme(dark) {
    // The kit's dark theme (polka-tokens.css): the lanes and the rhythm read their palette again.
    document.documentElement.toggleAttribute("data-polka-theme", false);
    if (dark) {
        document.documentElement.setAttribute("data-polka-theme", "dark");
    }
    document.dispatchEvent(new Event(THEME_CHANGED));
    rhythmView.arrange();
}

/** Where the player is: its tick, whether it plays, and the moment it was there, in ms of Swift's own clock. */
function position({ tick, playing, at }) {
    view.position({ tick, playing, at });
    rhythmView.wake();
}

/** The tick the lanes stand at while the cursor is scrolled out of sight; null: at the cursor. */
function look(tick) {
    view.look(tick);
    rhythmView.wake();
}

/** The stretch that sounds, { start, end } in ticks, round and round or `once`, and where the place in it begins (`from`); null for none. */
function passage(span) {
    view.setPassage(span ? { start: span.start, end: span.end } : null, span?.once, span?.from);
    if (!span) {
        rhythmView.closed();
    }
    rhythmView.arrange();
}

/** Whether the notes' names are written on the lanes (the eye with «А»). */
function names(shown) {
    view.showNames(shown);
}

/** The notes are changed by hand (fall-edit.ts, `LaneEdit`): the step, the note chosen, those changed; null: they are only played. */
function edit(told) {
    view.edit(told);
}

/** A step of Swift's scale controls (fall-zoom.ts, `ZoomStep`), for what is shown. */
function zoom(step) {
    (rhythmView.shown ? rhythmView : view).step(step);
}

/**
 * «Ритм двух рук» (canvas IN-10): music-core's `rhythm.hands` answer running in the lanes' place, with its words: the
 * strip's for a screen reader and the hands' names before their lines; no `hands` brings the lanes back.
 */
function rhythm({ hands, words }) {
    const lanesBack = rhythmView.shown && !hands;
    root.hidden = Boolean(hands);
    rhythmView.show(hands ?? null, words);
    if (lanesBack) {
        view.tellAgain();
    }
}

window.roll = { load, theme, position, look, passage, names, edit, zoom, rhythm };
post("ready");
