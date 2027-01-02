// The stylus' «Закраска» on the iPad's score page (behavior.md, 4.11.9; canvas ST-05; #1303): led over the notes it shades the
// bars it goes over whole, told by the app's `lead` as its touches are the app's, a tap takes the one bar, on a note or beside it; what is shaded is to be seen, a note under it as
// dark as ever, stays with the eye closed and goes with the hidden handwriting. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** Für Elise has bars of 720 after a pickup of 240. */
const bars = (first, last) => ({ start: 240 + (first - 1) * 720, end: 240 + last * 720 });
/** Each colour of the fill by its name in the project file, the two an earlier app laid too, with the kit's fill. */
const FILLS = { pink: "pink", amber: "yellow", forest: "green", blue: "blue", violet: "lilac", carmine: "pink", ochre: "yellow" };

/** What is wrong with the filled bars; `open` opens the score's page in a page of the browser's. */
export async function fillFaults(browser, open) {
    const page = await browser.newPage({ viewport: { width: 1024, height: 1366 } });
    await open(page);
    const faults = [];
    const is = (name, seen, wanted) => {
        if (JSON.stringify(seen) !== JSON.stringify(wanted)) {
            faults.push(`${name}: ${JSON.stringify(seen)}, not ${JSON.stringify(wanted)}`);
        }
    };
    await page.evaluate(({ svg, timemap, lines }) => {
        window.told = [];
        window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
        window.motiff.show({ pages: [svg], timemap });
        window.motiff.beats({ lines });
        window.motiff.mode({ name: "pen" });
        window.motiff.pageView({ turning: "scroll", size: "width" });
        window.motiff.input({ touch: { select: "touch", tap: true }, pen: { select: "none", tap: false }, places: true });
    }, { svg: fixture.pages[0], timemap: fixture.timemap, lines: fixture.beats });
    /** A point of a bar in the document, `share` of the way across it. */
    const at = (index, share) => page.evaluate(({ index, share }) => {
        const frame = window.motiff.frames()[index];
        return { x: frame.left + (frame.right - frame.left) * share, y: (frame.top + frame.bottom) / 2 };
    }, { index, share });
    const stylus = (step, point, colour = "pink") => page.evaluate((led) => window.motiff.lead(led), { what: "fill", step, colour, ...point });
    const coloured = async () => {
        await page.waitForTimeout(60);
        return page.evaluate(() => window.told.splice(0).flatMap((message) => message.coloured ? [message.coloured] : []));
    };
    /** The bands of the page and the look of the first. */
    const bands = (selector) => page.evaluate((selector) => {
        const found = [...document.querySelectorAll(selector)].filter((band) => band.checkVisibility());
        return { count: found.length, fill: found[0] && getComputedStyle(found[0]).backgroundColor };
    }, selector);

    const [from, to] = [await at(1, 0.4), await at(2, 0.6)];
    await stylus("down", from);
    await stylus("move", { x: (from.x + to.x) / 2, y: from.y });
    await stylus("move", to);
    await page.waitForTimeout(60);
    is("the bars under the stylus while it is led", (await bands(".hl-preview")).count, 1);
    await stylus("cancel", to);
    is("its touch taken back", [await coloured(), (await bands(".hl-preview")).count], [[], 0]);
    await stylus("down", from, "none");
    await stylus("move", to, "none");
    is("the colour taken off, while it is led", await bands(".hl-preview"), { count: 1, fill: "rgba(0, 0, 0, 0)" });
    await stylus("up", to);
    is("led over parts of bars 1 and 2", await coloured(), [bars(1, 2)]);

    for (const [name, point] of [["a tap in bar 3", await at(3, 0.93)], ["a tap on a note of bar 1", await note()]]) {
        await stylus("down", point);
        await stylus("up", point);
        is(name, await coloured(), [name.endsWith("3") ? bars(3, 3) : bars(1, 1)]);
    }
    /** The middle of the head of a note in bar 1. */
    async function note() {
        return page.evaluate(() => {
            const frame = window.motiff.frames()[1];
            const heads = [...document.querySelectorAll(".page g.note .notehead")].map((head) => head.getBoundingClientRect());
            const box = heads.find((head) => head.left + window.scrollX > frame.left && head.right + window.scrollX < frame.right && head.top + window.scrollY > frame.top - 40 && head.bottom + window.scrollY < frame.bottom + 40);
            return { x: box.x + box.width / 2 + window.scrollX, y: box.y + box.height / 2 + window.scrollY };
        });
    }

    for (const [ink, fill] of Object.entries(FILLS)) {
        await page.evaluate(({ ink, place }) => window.motiff.notes({ highlights: [{ id: "h", ink, ...place }] }), { ink, place: bars(1, 2) });
        const wanted = await page.evaluate((fill) => {
            const swatch = Object.assign(document.createElement("i"), { style: `background: var(--polka-color-fill-${fill})` });
            document.body.append(swatch);
            const seen = getComputedStyle(swatch).backgroundColor;
            swatch.remove();
            return seen;
        }, fill);
        is(`two bars in ${ink}`, await bands(".hl"), { count: 1, fill: wanted });
    }
    for (const [how, command, off, on, left] of [["the eye closed", "notesOnly", { on: true }, { on: false }, 1], ["the handwriting hidden", "layers", { hidden: ["ink"] }, { hidden: [] }, 0], ["sight-reading", "concert", { on: true }, { on: false }, 1]]) {
        await page.evaluate(([command, sent]) => window.motiff[command](sent), [command, off]);
        is(how, (await bands(".hl")).count, left);
        await page.evaluate(([command, sent]) => window.motiff[command](sent), [command, on]);
    }
    await page.close();
    return faults;
}
