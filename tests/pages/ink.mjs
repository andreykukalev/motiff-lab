// The musician's strokes, kept and drawn by the iPad's score page (page-ink.ts), are to be seen on the notes, in the
// kit's pens and markers, where they were written, in both themes, and nowhere where they are hidden (#1381:
// a rule of the page's look hid every stroke as the stylus lifted, E-stylus-24). What stands in the document says nothing of
// it: the page's own picture does. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** Each pen and each marker by its name in the project file, with the kit's colour. */
const PENS = [
    ["graphite", "pen-graphite"], ["carmine", "pen-red"], ["blue", "pen-blue"], ["forest", "pen-green"], ["ochre", "pen-orange"], ["violet", "pen-violet"],
    ["amber", "marker-yellow"], ["blue", "marker-blue"], ["pink", "marker-pink"], ["forest", "marker-green"],
];
const [FROM, TO] = [120, 320];

/** What is wrong with the strokes; `open` opens the score's page in a page of the browser's. */
export async function inkFaults(browser, open) {
    const faults = [];
    for (const colorScheme of ["light", "dark"]) {
        const page = await browser.newPage({ viewport: { width: 834, height: 900 }, colorScheme });
        await open(page);
        // Clean paper over the first line: no note mixes its ink in.
        const top = await page.evaluate(({ svg, timemap }) => {
            window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
            window.motiff.show({ pages: [svg], timemap });
            return Math.min(...window.motiff.frames().map((bar) => bar.top)) - 40;
        }, { svg: fixture.pages[0], timemap: fixture.timemap });
        for (const [colour, token] of PENS) {
            const seen = async (y = top) => within(page, y, token);
            const says = await page.evaluate(written, { colour, tool: token.startsWith("marker") ? "highlighter" : "pen", y: top, from: FROM, to: TO });
            const lit = await seen();
            faults.push(...(says && lit > 0.8 ? [] : [`${colorScheme}: a ${colour} line kept shows ${Math.round(lit * 100)} % of itself, the page says ${says}`]));
            for (const [how, off, on] of [["layers", { hidden: ["ink"] }, { hidden: [] }], ["inkHidden", { on: true }, { on: false }]]) {
                await page.evaluate(([command, sent]) => window.motiff[command](sent), [how, off]);
                const left = await seen();
                const told = await page.evaluate(() => window.motiff.strokeShown({ id: document.querySelector("#ink path").dataset.id }));
                faults.push(...(left === 0 && !told ? [] : [`${colorScheme}: a ${colour} line hidden by ${how} shows, the page says ${told}`]));
                await page.evaluate(([command, sent]) => window.motiff[command](sent), [how, on]);
            }
        }
        await page.close();
    }
    return faults;
}

/** In the page: a line from `from` to `to` at the height `y`, kept as Swift keeps it. Whether the page says it is to be seen. */
function written({ colour, tool, y, from, to }) {
    const { motiff } = window;
    const points = Array.from({ length: 21 }, (_, step) => ({ x: from + (to - from) * step / 20, y, pressure: 0.5 }));
    const mark = motiff.anchor({ points, tool, colour, width: 2 });
    motiff.draw({ marks: [mark] });
    return motiff.strokeShown({ id: mark.id });
}

/**
 * Over how much of a line, from `FROM` to `TO` at the height `y`, the page's picture has the kit's colour `name` laid on the
 * paper, at half its strength or more: through the pencil's grain some paper shows.
 */
async function within(page, y, name) {
    const picture = await page.screenshot({ clip: { x: FROM, y: Math.round(y) - 1, width: TO - FROM, height: 2 } });
    return page.evaluate(async ({ png, name: token }) => {
        const root = getComputedStyle(document.documentElement);
        const rgb = (colour) => [1, 3, 5].map((at) => Number.parseInt(root.getPropertyValue(`--polka-color-${colour}`).trim().slice(at, at + 2), 16));
        const [paper, pen] = [rgb("page"), rgb(token)];
        const layer = token.startsWith("marker") ? Number(root.getPropertyValue("--polka-measure-stylus-marker-layer")) : 1;
        const image = new Image();
        image.src = `data:image/png;base64,${png}`;
        await image.decode();
        const context = Object.assign(document.createElement("canvas"), { width: image.width, height: image.height }).getContext("2d");
        context.drawImage(image, 0, 0);
        const { data } = context.getImageData(0, 0, image.width, image.height);
        // How strongly a point has the pen's colour: every part of it as far from the paper's to the pen's.
        const strength = (at) => {
            const shares = pen.map((value, part) => [paper[part] - value, paper[part] - data[at + part]]).filter(([whole]) => whole > 20).map(([whole, has]) => has / whole);
            return Math.max(...shares) - Math.min(...shares) < 0.15 ? Math.min(...shares) / layer : 0;
        };
        const lit = Array.from({ length: image.width }, (_, x) => Array.from({ length: image.height }, (_, line) => strength((line * image.width + x) * 4)).some((has) => has >= 0.5));
        return lit.filter(Boolean).length / lit.length;
    }, { png: picture.toString("base64"), name });
}
