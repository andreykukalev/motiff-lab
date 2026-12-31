// A try that stands in the piece on the iPad's score page (canvas B-38…B-40; brief 4.10.24; #1148): a dashed line round its bars on every
// line of notes they take, open where the try goes on, and at their start one plate beside the place's number that lies on no note and no
// other sign and stays inside the page. A touch of the plate names the try, one of its arrow asks for what is written, and one of a note
// inside the line still reaches the note. Neither the closed eye nor sight-reading nor a moved label takes them away. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

const ROOMS = [{ width: 1194, height: 834 }, { width: 744, height: 1133 }, { width: 375, height: 1024 }, { width: 1194, height: 600 }];
const PHRASES = [0, 3840, 7680, 16_560].map((tick, index, starts) => ({ number: index + 1, tick, end: starts[index + 1] ?? 20_160, name: index === 1 ? "тема снова" : "", label: `${index + 1}` }));
const said = { word: "проба", open: "В пьесе стоит проба «тяжёлый бас». Открыть черновик", back: "Вернуть написанное" };
/** From the piece's first bar, over a named phrase of several lines, and one whose name is longer than its line. */
const TRIES = [
    { onset: 0, end: 1440, name: "тяжёлый бас", ...said },
    { onset: 3840, end: 7680, name: "проба 2", ...said },
    { onset: 16_560, end: 20_160, name: "самое длинное имя пробы, какое только придёт в голову музыканту поздним вечером", ...said },
];

/** What is wrong with the tries; `open` opens the score's page in a page of the browser's. */
export async function tryFaults(browser, open) {
    const faults = await Promise.all(ROOMS.map(async (room) => {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page);
        const found = await page.evaluate(standing, { fixture, phrases: PHRASES, tries: TRIES });
        if (process.env.TRIES_SHOT) {
            await page.screenshot({ path: `${process.env.TRIES_SHOT}-${room.width}-${room.height}.png` });
        }
        await page.close();
        return found.map((fault) => `${room.width} × ${room.height}: ${fault}`);
    }));
    return faults.flat();
}

/** In the page: the plates and the lines among the notes and the other signs, and what a touch of each posts. */
async function standing({ fixture: { pages, timemap }, phrases, tries }) {
    window.told = [];
    window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
    window.motiff.pageView({ turning: "scroll", size: "page" });
    window.motiff.show({ pages, timemap });
    window.motiff.phraseMarks({ phrases, end: 76_000 });
    window.motiff.labelMarks({ labels: [{ onset: 3840, end: 4560, text: "перелёт левой", label: "Метка" }] });
    const boxes = (selector) => [...document.querySelectorAll(selector)].map((element) => ({ element, text: element.textContent.trim().slice(0, 20), box: element.getBoundingClientRect() }));
    const bars = () => boxes("#pages g.system").map(({ element }) => element.querySelectorAll("g.measure").length).join(" ");
    const engraved = bars();
    const wrong = [];
    if (window.motiff.tries({ tries }) !== tries.length) {
        wrong.push("not every try has its plate");
    }
    await document.fonts.ready;
    await new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn)));
    if (bars() !== engraved) {
        wrong.push("the bars change their lines");
    }
    const lies = (one, other) => Math.min(one.right, other.right) - Math.max(one.left, other.left) > 1 && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 1;
    const plates = boxes("body > .try-plate");
    const others = [...boxes("body > .phrase-sign:not(button)"), ...boxes("body > .label-sign"), ...boxes("#pages :is(g.notehead, g.stem, g.beam, g.accid, g.mNum)")];
    for (const { text, box, element } of plates) {
        wrong.push(...others.filter((other) => lies(box, other.box)).map((other) => `«${text}» on «${other.text || other.element.getAttribute("class")}»`));
        if (box.left < 0 || box.right > window.innerWidth || box.top + window.scrollY < 0) {
            wrong.push(`«${text}» leaves the page: ${JSON.stringify(box)}`);
        }
        for (const button of element.querySelectorAll("button")) {
            const [{ width }, after] = [button.getBoundingClientRect(), getComputedStyle(button, "::after")];
            if (width < 44 || parseFloat(after.height) < 43.5) {
                wrong.push(`a button of «${text}» is ${width} by ${after.height}`);
            }
        }
    }
    const frames = boxes("body > .try-frame");
    if (frames.filter(({ element }) => element.classList.contains("begins")).length !== tries.length || frames.filter(({ element }) => element.classList.contains("ends")).length !== tries.length) {
        wrong.push("a line does not begin and end once for each try");
    }
    const first = document.querySelector("#pages g.note g.notehead").getBoundingClientRect();
    if (document.elementFromPoint(first.left + first.width / 2, first.top + first.height / 2)?.closest(".try-frame, .try-plate")) {
        wrong.push("the first note of a try cannot be touched");
    }
    window.told.length = 0;
    plates[1].element.querySelector(".try-open .own").click();
    plates[1].element.querySelector(".try-back").click();
    const asked = JSON.stringify(window.told.filter((message) => "standingTry" in message).map((message) => message.standingTry));
    if (asked !== JSON.stringify([{ onset: 3840, back: false }, { onset: 3840, back: true }])) {
        wrong.push(`touches of a plate post ${asked}`);
    }
    const shown = () => [...boxes("body > .try-plate"), ...boxes("body > .try-frame")].every(({ element }) => element.checkVisibility({ visibilityProperty: true, opacityProperty: true }));
    window.motiff.notesOnly({ on: true });
    if (!shown()) {
        wrong.push("the closed eye takes a try's plate or line away");
    }
    window.motiff.notesOnly({ on: false });
    window.motiff.tries({ tries: [] });
    if (document.querySelector(".try-plate, .try-frame") !== null) {
        wrong.push("a try taken away leaves its plate or its line");
    }
    window.motiff.tries({ tries });
    return wrong;
}
