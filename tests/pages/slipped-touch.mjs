// A finger that slips as it touches the notes, or stays long, touches them all the same (kit rules, «Зоны касания и жесты»;
// IN-01, E-touch-1): from 10 pixels on the browser scrolls the page and makes no click, and the app, which hears the
// finger's whole way (SheetTouch), says what it was (`touched`, page-touch.ts). The finger is the browser's own input, as
// only a browser lets the pointer go for a scroll; the app's word is said here in its place. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** What a touch may tell the app of the sheet. */
const ANSWERS = ["blank", "place", "chosen", "cleared", "picked"];

/** The sound's line on the page (playheads.ts). */
const CURSOR = ".ph-black";

/** A finger down at a point, led `by` pixels up, held `held` ms and lifted; then, where the app takes it for a touch, its word. */
async function finger(page, cdp, { x, y }, { by = 0, held = 0, says = true }) {
    const touch = (type, at) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints: at === null ? [] : [{ x, y: at }] });
    const scroll = await page.evaluate(() => window.scrollY);
    await touch("touchStart", y);
    for (let moved = Math.min(5, by); moved > 0 && moved <= by; moved += 5) {
        await touch("touchMove", y - moved);
    }
    if (held > 0) {
        await page.waitForTimeout(held);
    }
    await touch("touchEnd", null);
    if (says) {
        // The sheet is back where it stood, as the app brings it, and the touch is told by its place on the page.
        await page.evaluate(({ scroll, x, y, held }) => {
            window.scrollTo(0, scroll);
            window.motiff.touched({ x: x + window.scrollX, y: y + scroll, held });
        }, { scroll, x, y, held: held >= 500 });
    }
    await page.evaluate(() => new Promise((done) => setTimeout(() => requestAnimationFrame(done), 0)));
}

/** What the finger told the app of the sheet, in order; a touch may come `after` a pause and land `aside` of the point. */
async function told(page, cdp, at, ...touches) {
    await page.evaluate(() => (window.told.length = 0));
    for (const { after = 0, aside = 0, ...touch } of touches) {
        await page.waitForTimeout(after);
        await finger(page, cdp, { x: at.x + aside, y: at.y }, touch);
    }
    const heard = await page.evaluate(() => window.told);
    return heard.flatMap(Object.keys).filter((kind) => ANSWERS.includes(kind)).join(", ") || "nothing";
}

/** Each slipped touch that told another thing than it should; `open` opens the score's page in a page of the browser's. */
export async function slippedTouchFaults(browser, open) {
    const page = await browser.newPage({ viewport: { width: 1024, height: 700 }, hasTouch: true });
    const cdp = await page.context().newCDPSession(page);
    await open(page);
    await page.evaluate(({ svg, timemap, lines }) => {
        window.told = [];
        window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
        const kit = { select: "touch", tap: true, handles: false };
        window.motiff.show({ pages: [svg, svg], timemap });
        window.motiff.beats({ lines });
        window.motiff.input({ touch: kit, pen: kit, places: true });
        window.motiff.mode({ name: "select" });
        window.motiff.pageView({ turning: "scroll", size: "page" });
        window.motiff.playheads({ selection: null, loop: false });
        window.scrollTo(0, 300);
    }, { svg: fixture.pages[0], timemap: fixture.timemap, lines: fixture.beats });
    const note = await page.evaluate(() => {
        const heads = [...document.querySelectorAll("#pages g.note g.notehead")].map((head) => head.getBoundingClientRect());
        const { x, y, width, height } = heads.find((head) => head.top > 200 && head.left > 300);
        return { x: x + width / 2, y: y + height / 2 };
    });
    const paper = { x: 6, y: 350 };
    const faults = [];
    const wants = async (name, answer, at, ...touches) => {
        const heard = await told(page, cdp, at, ...touches);
        if (heard !== answer) {
            faults.push(`${name} told: ${heard}, not ${answer}`);
        }
        await page.waitForTimeout(500);
    };
    await wants("a note touched", "place", note, {});
    await wants("a note touched with a slip of 20", "place", note, { by: 20 });
    await wants("a note scrolled from by 20, which the app takes for no touch,", "nothing", note, { by: 20, says: false });
    await wants("a note touched twice, the second with a slip,", "place, chosen", note, {}, { by: 20 });
    // The cursor comes under the finger with the first touch, as the app puts it there.
    await page.evaluate(() => {
        const tell = window.webkit.messageHandlers.score.postMessage;
        window.webkit.messageHandlers.score.postMessage = (message) => {
            tell(message);
            if (message.place) {
                setTimeout(() => window.motiff.playing({ tick: message.place.start, playing: false, follow: false, auto: true }), 15);
            }
        };
    });
    await wants("a note touched twice without haste", "place, chosen", note, { held: 80 }, { after: 230, held: 120 });
    await wants("a note touched twice, the second with a slip, without haste", "place, chosen", note, { held: 80 }, { after: 180, held: 80, by: 20 });
    await wants("a note touched twice, the second 40 aside", "place, chosen", note, {}, { after: 100, aside: 40 });
    await wants("a note touched twice with a long pause", "place, place", note, {}, { after: 500 });
    await wants("a bar held, which chooses it,", "chosen", note, { held: 600 });
    await wants("the paper touched", "blank", paper, {});
    await wants("the paper touched with a slip of 20", "blank", paper, { by: 20 });
    await wants("the paper held", "nothing", paper, { held: 600 });
    await wants("the paper held with a slip of 20", "nothing", paper, { by: 20, held: 600 });
    await wants("the paper scrolled from by 20", "nothing", paper, { by: 20, says: false });
    // The line gives its press to the notes as it is let go (E-shelf-5): once, or the second would choose the bar.
    const line = await page.evaluate((line) => {
        window.scrollTo(0, 0);
        const { x, y, width, height } = document.querySelector(line).getBoundingClientRect();
        return { x: x + width / 2, y: y + height * 3 / 4 };
    }, CURSOR);
    await wants("the sound's line held and let go where it was", "nothing", line, { held: 600 });
    await page.close();
    return faults;
}
