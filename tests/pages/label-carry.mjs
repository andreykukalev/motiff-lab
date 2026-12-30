// A label's word led over the notes and the rings of the place's edges on the iPad's score page (behavior.md, «Метка: перенести»
// and 4.11.9; canvas NE-16, ST-08; #1434, #1302): a finger holds the word 0.4 s and leads it, the browser's own touches; the
// stylus, whose touches are the app's, is told by the app's `lead`. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** Für Elise has bars of 720 after a pickup of 240: bars 1 and 2. */
const PLACE = { onset: 240, end: 1680 };
const HOLD = 520;

/** What is wrong with the leading; `open` opens the score's page in a page of the browser's. */
export async function carryFaults(browser, open) {
    const page = await browser.newPage({ viewport: { width: 1024, height: 1366 }, hasTouch: true });
    const cdp = await page.context().newCDPSession(page);
    await open(page);
    const faults = [];
    const is = (name, seen, wanted) => {
        if (JSON.stringify(seen) !== JSON.stringify(wanted)) {
            faults.push(`${name}: ${JSON.stringify(seen)}, not ${JSON.stringify(wanted)}`);
        }
    };
    const kit = { select: "touch", tap: true };
    const input = (handles) => page.evaluate(({ kit, handles }) => window.motiff.input({ touch: kit, pen: { select: "none", tap: false }, places: true, placeHandles: handles }), { kit, handles });
    const label = (more) => page.evaluate((label) => window.motiff.labelMarks({ labels: [label] }), { ...PLACE, text: "трель", label: "Метка: трель", ...more });
    await page.evaluate(({ svg, timemap, lines }) => {
        window.told = [];
        window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
        window.motiff.show({ pages: [svg], timemap });
        window.motiff.beats({ lines });
        window.motiff.mode({ name: "select" });
        window.motiff.pageView({ turning: "scroll", size: "width" });
        window.motiff.phraseMarks({ phrases: [], end: 76_000, bars: Array.from({ length: 40 }, (_, bar) => ({ at: bar === 0 ? 0 : 240 + (bar - 1) * 720, bar, beat: 240, lead: bar === 0 ? 480 : 0 })) });
    }, { svg: fixture.pages[0], timemap: fixture.timemap, lines: fixture.beats });
    await input(false);
    await label();
    await page.evaluate(() => document.fonts.ready);

    const box = (selector) => page.evaluate((selector) => {
        const found = document.querySelector(selector)?.getBoundingClientRect();
        return found && { x: found.x + found.width / 2, y: found.y + found.height / 2, left: found.left, top: found.top, right: found.right, bottom: found.bottom };
    }, selector);
    /** The middle of a bar, across and down, by its measure on the page. */
    const bar = (index) => page.evaluate((index) => {
        const frame = window.motiff.frames()[index];
        return { x: (frame.left + frame.right) / 2 - window.scrollX, y: (frame.top + frame.bottom) / 2 - window.scrollY };
    }, index);
    const touch = (type, at) => cdp.send("Input.dispatchTouchEvent", { type, touchPoints: at === null ? [] : [{ x: at.x, y: at.y }] });
    const told = async (...kinds) => {
        await page.waitForTimeout(60);
        return page.evaluate((kinds) => window.told.splice(0).filter((message) => kinds.some((kind) => kind in message)), kinds);
    };
    const drawn = () => page.evaluate(() => ({ words: document.querySelector(".label-carried")?.textContent, corners: document.querySelectorAll(".label-corner").length, address: document.querySelector(".label-address")?.textContent, pale: document.querySelectorAll(".label-sign.led").length }));
    const NOTHING = { corners: 0, pale: 0 };

    // Held and led to bar 5: the word, two corners, the address; let go, the place is as long there.
    const sign = await box(".label-mark");
    const far = await bar(5);
    await told();
    await touch("touchStart", sign);
    await page.waitForTimeout(HOLD);
    is("the word held", await drawn(), { words: "трель", corners: 0, pale: 1 });
    await touch("touchMove", { x: sign.x + 30, y: sign.y + 30 });
    await touch("touchMove", far);
    is("the word over bar 5", await drawn(), { words: "трель", corners: 2, address: "5–6", pale: 1 });
    await touch("touchEnd", null);
    is("let go there", await told("labelMoved", "labelMark", "place"), [{ labelMoved: { ...PLACE, to: { onset: 3120, end: 4560 } } }]);
    is("and nothing is left of it", await drawn(), NOTHING);

    // Within its own bars only the word is led, and stands where it was let go.
    const own = await bar(2);
    await touch("touchStart", sign);
    await page.waitForTimeout(HOLD);
    await touch("touchMove", { x: sign.x + 20, y: sign.y });
    await touch("touchMove", own);
    const word = await box(".label-carried");
    is("over its own bars", (await drawn()).corners, 0);
    await touch("touchEnd", null);
    const [within] = await told("labelMoved");
    is("the sign's place", Object.keys(within?.labelMoved ?? {}), ["onset", "end", "sign"]);
    await label({ sign: within.labelMoved.sign });
    const stands = await box(".label-sign");
    is("the sign stands where the word was", [Math.abs(stands.x - word.x) < 6, Math.abs(stands.y - word.y) < 2], [true, true]);
    await label();

    // Held and not led it is pressed; a quick finger scrolls or taps.
    await touch("touchStart", sign);
    await page.waitForTimeout(HOLD);
    await touch("touchEnd", null);
    await page.evaluate((at) => window.motiff.touched({ x: at.x + window.scrollX, y: at.y + window.scrollY, held: true }), sign);
    is("held and let go", (await told("labelMoved", "labelMark")).map((message) => Object.keys(message)[0]), ["labelMark"]);
    await touch("touchStart", sign);
    await touch("touchMove", { x: sign.x, y: sign.y - 40 });
    await page.waitForTimeout(HOLD);
    is("scrolled from", await drawn(), NOTHING);
    await touch("touchEnd", null);
    await page.evaluate(() => window.scrollTo(0, 0));
    await told();

    // «Перенести»: the word is pale and the next tap on a bar is the new start.
    await page.evaluate((place) => window.motiff.moveLabel({ start: place.onset, end: place.end }), PLACE);
    is("asked for a bar", await drawn(), { corners: 0, pale: 1 });
    await touch("touchStart", far);
    await touch("touchEnd", null);
    is("a bar tapped", await told("labelMoved", "place", "chosen"), [{ labelMoved: { ...PLACE, to: { onset: 3120, end: 4560 } } }]);
    await page.evaluate((place) => window.motiff.moveLabel({ start: place.onset, end: place.end, to: 3120 }), PLACE);
    is("a bar named", await told("labelMoved"), [{ labelMoved: { ...PLACE, to: { onset: 3120, end: 4560 } } }]);
    await page.evaluate(() => window.motiff.moveLabel(null));
    is("no longer asked", await drawn(), NOTHING);

    // The stylus, by the app's word: on the sign it takes it, beside it nothing.
    const lead = (what, step, at) => page.evaluate(({ what, step, at }) => window.motiff.lead({ what, step, x: at.x + window.scrollX, y: at.y + window.scrollY }), { what, step, at });
    await page.evaluate(() => window.motiff.writing({ on: true }));
    is("the stylus beside a word", await lead("label", "down", far), false);
    is("the stylus on a word", await lead("label", "down", sign), true);
    await lead("label", "move", far);
    is("led by the stylus", (await drawn()).address, "5–6");
    await lead("label", "up", far);
    is("let go by the stylus", (await told("labelMoved")).length, 1);

    // The rings: told where they are only while they show; the stylus leads one, and a finger's touch of an edge asks for them.
    await page.evaluate(() => window.motiff.select({ start: 240, end: 1680 }));
    is("no rings told", (await told("handles")).at(-1), undefined);
    await input(true);
    const rings = (await told("handles")).at(-1)?.handles;
    is("two rings", rings?.length, 2);
    const ring = await page.evaluate(() => {
        const edge = document.querySelector(".sel-edge.end");
        const [box, style] = [edge.getBoundingClientRect(), getComputedStyle(edge, "::after")];
        return { x: box.right + window.scrollX, y: box.bottom + window.scrollY + (Number.parseFloat(getComputedStyle(edge, "::before").borderBottomWidth) + Number.parseFloat(style.height)) / 2 };
    });
    is("where the end's ring is drawn", [Math.abs(rings[1].x - ring.x) < 1, Math.abs(rings[1].y - ring.y) < 1], [true, true]);
    const at = { x: ring.x - (await page.evaluate(() => window.scrollX)), y: ring.y - (await page.evaluate(() => window.scrollY)) };
    is("the stylus on the ring", await lead("edge", "down", at), true);
    await lead("edge", "move", { ...far, y: at.y });
    await lead("edge", "up", { ...far, y: at.y });
    const [moved] = await told("chosen");
    is("the edge led", [moved?.chosen.start, moved?.chosen.led, moved?.chosen.how], [240, true, "edit"]);
    await page.evaluate(() => {
        window.motiff.writing({ on: false });
        window.motiff.select({ start: 240, end: 1680 });
    });
    await page.waitForTimeout(600); // the palm's half second after the stylus
    await input(false);
    is("no ring, no lead", await lead("edge", "down", at), false);
    const staff = await box(".sel-edge.end");
    await told();
    await touch("touchStart", staff);
    await touch("touchEnd", null);
    is("a finger's touch of the edge", (await told("edgeTouched")).length, 1);
    await page.close();
    return faults;
}
