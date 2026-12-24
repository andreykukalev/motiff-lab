// «Вся пьеса» (E-whole-7): the picture of the whole piece the iPad's score page draws leaves out what is hidden on its
// pages and nothing else: of the hidden bars only the staves stay, with their clefs and barlines, and no ink of the
// other bars moves. What ink a note leaves only a browser shows. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** What is wrong with the picture; `open` opens the score's page in a page of the browser's. */
export async function wholePieceFaults(browser, open) {
    const page = await browser.newPage();
    await open(page);
    const faults = await page.evaluate(looked, { svg: fixture.pages[0], timemap: fixture.timemap });
    await page.close();
    return faults;
}

/** In the page: the picture with every note there and with the notes of three bars hidden, one with the other. */
async function looked({ svg, timemap }) {
    const { motiff } = window;
    window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
    motiff.show({ pages: [svg], timemap });
    const [width, scale] = [1000, 2];
    const draw = async () => {
        const { picture, bars } = await motiff.wholePicture({ svg, timemap, width, scale });
        const image = new Image();
        image.src = picture;
        await image.decode();
        const context = Object.assign(document.createElement("canvas"), { width: image.width, height: image.height }).getContext("2d");
        context.drawImage(image, 0, 0);
        const { data } = context.getImageData(0, 0, image.width, image.height);
        return { bars, ink: (x, y) => data[(y * image.width + x) * 4 + 3], height: image.height };
    };
    const all = await draw();
    const [first, , last] = all.bars.slice(4, 7);
    const ids = timemap.flatMap(({ on = [], qstamp }) => (qstamp * 480 >= first.tick && qstamp * 480 < last.end ? on : []));
    motiff.closed({ notes: ids, start: first.tick, end: last.end });
    const hidden = await draw();
    motiff.closed({});
    // Whose ink a point is: the bar's of the nearest line of the music, a slur or a pedal far from its notes too.
    const lines = [...new Set(all.bars.map((bar) => bar.system))].map((system) => all.bars.filter((bar) => bar.system === system));
    const away = ([bar], y) => Math.max(bar.top * scale - y, y - bar.bottom * scale, 0);
    const barAt = (x, y) => lines.reduce((near, line) => (away(line, y) < away(near, y) ? line : near)).find((bar) => x >= bar.left * scale && x < bar.right * scale);
    const [elsewhere, left] = [new Set(), new Set()];
    let gone = 0;
    for (let y = 0; y < all.height; y++) {
        for (let x = 0; x < width * scale; x++) {
            const bar = barAt(x, y);
            const inside = bar !== undefined && bar.tick >= first.tick && bar.tick < last.end;
            const was = all.ink(x, y);
            const now = hidden.ink(x, y);
            gone += inside && was > 0 && now === 0 ? 1 : 0;
            if (!inside && was !== now) {
                elsewhere.add(bar === undefined ? "no bar" : all.bars.indexOf(bar) + 1);
            }
            // Over and under the staves of a hidden bar nothing is left.
            if (inside && now > 0 && (y < bar.top * scale - 2 || y > bar.bottom * scale + 2)) {
                left.add(all.bars.indexOf(bar) + 1);
            }
        }
    }
    return [
        ...(gone > 1000 ? [] : [`${gone} pixels of the hidden notes gone`]),
        ...(elsewhere.size === 0 ? [] : [`ink changed outside the hidden bars: ${[...elsewhere].join(", ")}`]),
        ...(left.size === 0 ? [] : [`ink left over or under the staves of hidden bars ${[...left].join(", ")}`]),
    ];
}
