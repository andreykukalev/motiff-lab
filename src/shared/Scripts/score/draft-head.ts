// The line over a row of the draft's sheet (canvas B-11, B-50, DR-14, DR-22): its button, its name, what it is, and at its end
// what can be done with it.
import { card } from "./draft-card.js";
import type { SheetPress, SheetRow } from "./draft-sheet.js";
import { element } from "./draft-elements.js";

/** What of the sheet the line depends on. */
export interface Around {
    /** The row is the sheet's only one. */
    alone: boolean;
    /** «Открыть в нотах»; empty where there is no such place. */
    open: string;
    /** The buttons of the recording's row. */
    beside: HTMLElement[];
}

export function headOf(row: SheetRow, play: HTMLButtonElement, around: Around, pressed: (press: SheetPress) => void): HTMLElement {
    const head = element("div", "head");
    onPlay(play, row.variant, pressed);
    const name = element("button", row.own ? "name own" : "name");
    name.textContent = row.title;
    const changed = !row.written && !row.offer && !around.alone;
    const detail = element("span", changed ? "detail changed" : "detail");
    detail.textContent = row.detail;
    head.append(play, ...(row.asked === "" ? [name] : [asked(row.asked)]), detail, element("span", "between"));
    if (row.written) head.append(opening(around.open, () => pressed({ open: true })));
    else if (row.heard) head.append(...around.beside);
    else head.append(row.offer ? size(row) : card(row, { put: () => pressed({ put: row.variant }), takeOut: () => pressed({ takeOut: row.variant }) }), ...(row.more === "" ? [] : [more(row, pressed)]));
    return head;
}

/** A row's round button does what it showed as the finger landed, even if the turn goes to the other of two compared before it lifts. */
export function onPlay(play: Pick<HTMLElement, "addEventListener" | "classList">, variant: string, pressed: (press: SheetPress) => void): void {
    let landed: boolean | null = null;
    play.addEventListener("pointerdown", () => (landed = play.classList.contains("sounds")));
    play.addEventListener("pointercancel", () => (landed = null));
    play.addEventListener("click", () => {
        // VoiceOver and a keyboard press with no finger.
        const sounded = landed ?? play.classList.contains("sounds");
        landed = null;
        pressed(sounded ? { pause: true } : { play: variant });
    });
}

/** A button that leaves the sheet, with an arrow; not seen without `words`. */
export function opening(words: string, press: () => void): HTMLElement {
    const button = element("button", "open");
    button.textContent = words;
    button.hidden = words === "";
    button.addEventListener("click", press);
    return button;
}

/** Whose the row is: the assistant's sign and name. */
function asked(words: string): HTMLElement {
    const sign = element("span", "asked");
    sign.textContent = words;
    return sign;
}

/** The size of what is only offered: it has no card, for it is no try yet. */
function size(row: SheetRow): HTMLElement {
    const size = element("span", row.apart ? "size apart" : "size");
    size.textContent = row.apart ? `≠ ${row.size}` : row.size;
    return size;
}

/** A try's «•••». */
function more(row: SheetRow, pressed: (press: SheetPress) => void): HTMLElement {
    const more = element("button", "more");
    more.setAttribute("aria-label", row.more);
    more.addEventListener("click", () => {
        const { left, top, width, height } = more.getBoundingClientRect();
        pressed({ more: { variant: row.variant, left, top, width, height } });
    });
    return more;
}
