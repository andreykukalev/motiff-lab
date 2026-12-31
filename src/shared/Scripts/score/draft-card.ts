// A try's card on the draft's sheet (canvas B-38, B-39; brief 4.10.24): its size, which puts the try into the piece or says why it cannot
// stand there; or that it stands there, with the way back to what is written. draft-sheet.ts puts it at the end of the row's names.
import { element } from "./draft-elements.js";

/** What a row's card says. */
export interface TryCard {
    /** The words of its card: its size, or that it stands in the piece. */
    size: string;
    /** It cannot stand in the piece; `why`, in one phrase. */
    apart: boolean;
    why: string;
    /** It stands in the piece now. */
    stands: boolean;
    /** What VoiceOver says of its card, and of the button there that puts back what is written; empty where there is none. */
    card: string;
    back: string;
}

/** The card of a try, and what its two buttons do. */
export function card(row: TryCard, pressed: { put: () => void; takeOut: () => void }): HTMLElement {
    const made = element("div", "card");
    const button = element(row.stands ? "span" : "button", "put");
    button.append(Object.assign(element("span", "size"), { textContent: row.size }));
    button.setAttribute("aria-label", row.card);
    made.append(button);
    made.classList.toggle("apart", row.apart);
    made.classList.toggle("stands", row.stands);
    if (row.stands) {
        const back = element("button", "back");
        button.setAttribute("role", "img");
        back.setAttribute("aria-label", row.back);
        back.addEventListener("click", pressed.takeOut);
        made.append(back);
    } else {
        button.addEventListener("click", () => row.apart ? tell(row.why, made) : pressed.put());
    }
    return made;
}

/** `words` in a dark plate over what was touched, or under it at the window's top, its tip at it (canvas B-38): the next touch, or the sheet moved, takes it away. */
function tell(words: string, touched: HTMLElement): void {
    const told = element("div", "why");
    told.setAttribute("role", "status");
    document.body.append(told);
    told.textContent = words;
    const at = touched.getBoundingClientRect();
    told.classList.toggle("under", at.top < told.offsetHeight + at.height);
    const middle = at.left + at.width / 2;
    const left = Math.max(0, Math.min(middle - told.offsetWidth / 2, document.documentElement.clientWidth - told.offsetWidth));
    Object.assign(told.style, { left: `${left + scrollX}px`, top: `${(told.classList.contains("under") ? at.bottom : at.top - told.offsetHeight) + scrollY}px` });
    told.style.setProperty("--tip", `${middle - left}px`);
    const until = new AbortController();
    for (const gone of ["pointerdown", "scroll", "resize"]) {
        addEventListener(gone, () => {
            told.remove();
            until.abort();
        }, { capture: true, signal: until.signal });
    }
}
