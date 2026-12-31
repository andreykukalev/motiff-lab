// The tries that stand in the piece, on the iPad's score page (canvas B-38…B-40; brief 4.10.24; #1148): the notes there are not those
// written, and the page says so: a green dashed line round the try's bars, which takes no touch, and at their start, right of the
// place's number or name, a plate with «проба» and the try's name, which opens the draft at it, and a button of its own that puts
// back what is written. They stand with the eye closed and in sight-reading too, and look the same whatever sounds or is chosen. Which
// tries stand, and the words, are Swift's (PolkaStandingTries); page-phrases.ts has the plates placed after the other signs.
import type { PageCommands } from "../page-contract.js";
import type { Rect } from "../page-reader.js";
import type { PageTry } from "../page-tool-marks.js";
import { placeSign } from "../phrase-signs.js";
import { overlayMark } from "../playheads.js";
import { type Made, moveTo } from "./page-phrase-elements.js";
import { engravedOn, startAnchor, systemRight } from "./page-phrase-places.js";
import type { SignDrawing } from "./page-sign-drawing.js";
import { placePhrases } from "./page-phrases.js";
import { state } from "./page-state.js";

let standing: PageTry[] = [];

/** The tries that stand in the notes shown, none when none does. Answers how many plates it drew. */
export function tries({ tries: given }: Parameters<PageCommands["tries"]>[0]): number {
    standing = given ?? [];
    placeTries();
    placePhrases();
    return document.querySelectorAll("body > .try-plate").length;
}

/** Draws the dashed line round each try's bars where they are on the pages now: open at the end of a line of notes that it goes on from. */
export function placeTries(): void {
    document.querySelectorAll("body > .try-frame").forEach((old) => old.remove());
    for (const { onset, end } of standing) {
        const runs = state.geometry?.band(onset, end) ?? [];
        runs.forEach((run, index) => {
            const frame = overlayMark("try-frame");
            frame.classList.toggle("begins", index === 0);
            frame.classList.toggle("ends", index === runs.length - 1);
            Object.assign(frame.style, { left: `${run.left}px`, top: `${run.top}px`, width: `${run.right - run.left}px`, height: `${run.bottom - run.top}px` });
            frame.hidden = false;
            document.body.append(frame);
        });
    }
}

/** The plates, each to be placed when every other sign stands: beside the number or the name of its place, over what it would lie on. */
export function makeTryPlates(drawing: SignDrawing): Made[] {
    document.querySelectorAll("body > .try-plate").forEach((old) => old.remove());
    return standing.flatMap((each) => {
        const start = startAnchor(drawing.geometry, each.onset);
        if (start === null) {
            return [];
        }
        const plate = plateOf(each);
        document.body.append(plate);
        return [() => {
            const [width, height] = [plate.offsetWidth, plate.offsetHeight];
            const { measures } = drawing;
            const signs = drawing.signs.filter((sign) => sign.system === start.system).map((sign) => sign.box);
            const beside = signs.filter((box) => box.left >= start.x && box.left < start.x + measures.target);
            const home = Math.max(start.x + measures.numberRight, ...beside.map((box) => box.right + measures.gap));
            const left = Math.min(home, systemRight(drawing.geometry, start.system) - width);
            const middle = beside.length > 0 ? (beside[0].top + beside[0].bottom) / 2 : start.staffTop - measures.numberAbove + height / 2 - measures.gap;
            const commas = [...document.querySelectorAll<HTMLElement>("body > .phrase-sign.comma")].map(boxOf);
            const under = [...signs, ...commas, ...drawing.under.filter((sign) => sign.system === start.system).map((sign) => sign.target)];
            // Its left is held, so whatever is printed there it rises over and never leaves its place.
            const anchor = { ...start, x: left - measures.numberRight, staffTop: middle - height / 2 + measures.numberAbove, limit: left + width };
            const { top } = placeSign(anchor, { number: width, letter: 0, name: 0, height, nameHeight: 0 }, engravedOn(start.bar, drawing.seen), measures, left + width, under);
            drawing.signs.push({ system: start.system, box: { left, right: left + width, top, bottom: top + height } });
            return () => moveTo(plate, left, top);
        }];
    });
}

/** Where a sign stands on the document. */
function boxOf({ offsetLeft: left, offsetTop: top, offsetWidth, offsetHeight }: HTMLElement): Rect {
    return { left, top, right: left + offsetWidth, bottom: top + offsetHeight };
}

function plateOf({ onset, word, name, open, back }: PageTry): HTMLElement {
    const plate = document.createElement("div");
    plate.className = "try-plate";
    plate.dataset.onset = String(onset);
    const [opens, returns] = [open, back].map((label, index) => {
        const button = document.createElement("button");
        button.type = "button";
        button.className = index === 0 ? "try-open" : "try-back";
        button.setAttribute("aria-label", label);
        return button;
    });
    const words = [word, name].map((said, index) => {
        const span = document.createElement("span");
        span.className = index === 0 ? "word" : "own";
        span.textContent = said;
        return span;
    });
    opens.append(...words);
    plate.append(opens, returns);
    return plate;
}
