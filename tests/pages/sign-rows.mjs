// The signs by hand over one bar stand one over the other on the iPad's score page (canvas F-25; #1253): the label nearest to the notes,
// the phrase's number over it, on a mini, in a third of the screen and in the low room the largest text leaves; the systems move
// apart for them on their own lines, no sign lies on a note, on the title or on another sign, choosing a divided phrase or closing the
// eye moves no system, and without the signs all stand as engraved. How wide the words are only a browser shows. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

const ROOMS = [{ width: 1194, height: 834 }, { width: 1133, height: 744 }, { width: 744, height: 1133 }, { width: 375, height: 1024 }, { width: 1194, height: 600 }];
const STARTS = [0, 3840, 5280, 7680, 11_520, 13_440, 16_560];
const PARTS = [{ index: 0, letter: "а", tick: 5280, label: "а" }, { index: 1, letter: "б", tick: 6480, label: "б" }];
const PHRASES = STARTS.map((tick, index) => ({ number: index + 1, tick, end: STARTS[index + 1] ?? 20_160, name: index % 2 === 0 ? "" : "тема снова", label: `${index + 1}`, ...(index === 2 ? { parts: PARTS } : {}) }));
/** On phrases 1, 2, 4 and 7. */
const LABELLED = [0, 3840, 7680, 16_560];
const LABELS = LABELLED.map((onset) => ({ onset, end: onset + 720, text: "перелёт левой", label: "Метка" }));

/** What is wrong with the signs over one bar; `open` opens the score's page in a page of the browser's. */
export async function signRowFaults(browser, open) {
    const faults = [];
    for (const room of ROOMS) {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page);
        const found = await page.evaluate(async ({ pages, timemap, phrases, labels }) => {
            window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
            window.motiff.pageView({ turning: "pages", size: "page" });
            window.motiff.show({ pages, timemap });
            const boxes = (selector) => [...document.querySelectorAll(selector)].map((element) => ({ text: element.textContent.trim(), box: element.getBoundingClientRect() }));
            const lines = () => boxes("#pages g.system g.staff").map(({ box }) => Math.round(box.top)).join(" ");
            const engraved = lines();
            window.motiff.phraseMarks({ phrases, end: 76_000 });
            window.motiff.labelMarks({ labels });
            await document.fonts.ready;
            await new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn)));
            const lies = (one, other) => Math.min(one.right, other.right) - Math.max(one.left, other.left) > 1 && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 1;
            const numbers = boxes("body > .phrase-sign.number");
            const tags = boxes("body > .label-sign");
            const signs = [...numbers, ...boxes("body > .phrase-sign.name"), ...tags];
            const printed = boxes("#pages :is(g.notehead, g.stem, g.beam, g.accid, g.mNum, g.pgHead text)");
            const wrong = [
                ...signs.flatMap(({ text, box }, index) => signs.slice(index + 1).filter((other) => lies(box, other.box)).map((other) => `«${text}» on «${other.text}»`)),
                ...signs.filter(({ box }) => printed.some((mark) => lies(box, mark.box))).map(({ text }) => `«${text}» on what is printed`),
                ...[0, 1, 3, 6].filter((phrase, index) => numbers[phrase].box.bottom > tags[index].box.top || Math.abs(numbers[phrase].box.left - tags[index].box.left) > 1)
                    .map((phrase) => `${phrase + 1} is not over its bar's label`),
            ];
            const stood = lines();
            window.motiff.select({ start: 5280, end: 7680, phrase: 3 });
            if (lines() !== stood) {
                wrong.push("choosing a divided phrase moves the systems");
            }
            window.motiff.notesOnly({ on: true });
            const closed = lines();
            window.motiff.notesOnly({ on: false });
            if (closed !== stood || lines() !== stood) {
                wrong.push("the eye moves the systems");
            }
            // A label the musician led to where a phrase's number would stand (#1434): it stays there, and the number stands over it.
            window.motiff.labelMarks({ labels: [{ ...labels[2], sign: { tick: labels[2].onset, above: 500 } }] });
            const [led] = boxes("body > .label-sign");
            const over = boxes("body > .phrase-sign.number")[3];
            if (over.box.bottom > led.box.top) {
                wrong.push("the number does not stand over a label the musician led");
            }
            window.motiff.labelMarks({ labels: [] });
            window.motiff.phraseMarks({ phrases: [], end: 76_000 });
            if (lines() !== engraved) {
                wrong.push("without the signs the systems do not stand as engraved");
            }
            return wrong;
        }, { pages: fixture.pages, timemap: fixture.timemap, phrases: PHRASES, labels: LABELS });
        faults.push(...found.map((fault) => `${room.width} × ${room.height}: ${fault}`));
        await page.close();
    }
    return faults;
}
