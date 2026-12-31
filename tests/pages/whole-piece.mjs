// «Вся пьеса»: the picture of the whole piece the iPad's score page draws has the lines of its pages, whole and apart, in
// as many columns as asked (#1353), and leaves out what is hidden on the pages and nothing else (E-whole-7): of the hidden
// bars only the staves stay, with their clefs and barlines, and no ink of the other bars moves. What ink a note leaves
// only a browser shows. Run by run.mjs.
import { readFileSync } from "node:fs";
import { laid } from "./new-lines.mjs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** As wide a sheet as «Обычно» has (Platform/PieceSheet.swift). */
const SHEET = 1900;

/** What is wrong with the picture; `open` opens the score's page in a page of the browser's. */
export async function wholePieceFaults(browser, open) {
    const page = await browser.newPage();
    await open(page);
    const faults = await page.evaluate(looked, { svg: fixture.pages[0], timemap: fixture.timemap });
    faults.push(...await page.evaluate(numbered, { svg: fixture.pages[0], timemap: fixture.timemap }));
    faults.push(...await page.evaluate(inColumns, await laid(SHEET)));
    await page.close();
    return faults;
}

/** In the page: every bar's number and ending's number the page prints is named where its ink is, over the staves (#1361). */
async function numbered({ svg, timemap }) {
    const { motiff } = window;
    motiff.show({ pages: [svg], timemap });
    const printed = [...svg.matchAll(/class="(?:mNum|voltaBracket)/g)].length;
    const { numbers, bars, picture, width } = await motiff.wholePicture({ page: 1000, columns: 1, gap: 0, between: 12, over: 12, under: 8, above: 16, scale: 1 });
    const image = new Image();
    image.src = picture;
    await image.decode();
    const context = Object.assign(document.createElement("canvas"), { width: image.width, height: image.height }).getContext("2d");
    context.drawImage(image, 0, 0);
    const dense = image.width / width;
    const inked = ({ left, top, right, bottom }) => context.getImageData(...[left, top, right - left, bottom - top].map((side) => Math.round(side * dense)))
        .data.some((value, index) => index % 4 === 3 && value > 0);
    return [
        ...(printed > 0 && numbers.length === printed ? [] : [`${numbers.length} numbers named of ${printed}`]),
        ...(numbers.every(inked) ? [] : ["a number is named where there is no ink"]),
        ...(numbers.every((number) => bars.some((bar) => number.bottom <= bar.top + 2 && bar.top - number.bottom < 60)) ? [] : ["a number is not over a line"]),
    ];
}

/**
 * In the page: the piece's lines in three columns and in two, the same lines in both, each column's ink on its own: none in
 * the gap between two columns, none cut at the picture's edge.
 */
async function inColumns(shown) {
    const { motiff } = window;
    motiff.show(shown);
    const faults = [];
    const firsts = [];
    for (const columns of [3, 2]) {
        const sheet = { page: 300, columns, gap: 28, between: 12, over: 12, under: 8, above: 16, scale: 2 };
        const { picture, bars, width, height } = await motiff.wholePicture(sheet);
        const image = new Image();
        image.src = picture;
        await image.decode();
        const context = Object.assign(document.createElement("canvas"), { width: image.width, height: image.height }).getContext("2d");
        context.drawImage(image, 0, 0);
        const inked = (left, top, across, down) => context.getImageData(Math.round(left * 2), Math.round(top * 2), Math.max(1, Math.round(across * 2)), Math.max(1, Math.round(down * 2))).data.some((value, index) => index % 4 === 3 && value > 0);
        const lines = [...new Set(bars.map((bar) => bar.system))].map((system) => bars.filter((bar) => bar.system === system));
        firsts.push(lines.map(([bar]) => bar.tick).join());
        const column = (width - sheet.gap * (columns - 1)) / columns;
        for (let index = 1; index < columns; index++) {
            if (inked(index * column + (index - 1) * sheet.gap, 0, sheet.gap, height)) faults.push(`${columns} columns: ink between two`);
        }
        if (inked(0, 0, 0.5, height) || inked(width - 0.5, 0, 0.5, height)) faults.push(`${columns} columns: ink cut at the edge`);
        const inColumn = Math.ceil(lines.length / columns);
        lines.forEach((line, index) => {
            const place = Math.floor(index / inColumn);
            const left = place * (column + sheet.gap);
            if (line[0].left < left || line.at(-1).right > left + column) faults.push(`${columns} columns: line ${index + 1} is not in column ${place + 1}`);
            if (!line.every((bar) => inked(bar.left, bar.top, bar.right - bar.left, bar.bottom - bar.top))) faults.push(`${columns} columns: a bar of line ${index + 1} is empty`);
        });
    }
    if (firsts[0] !== firsts[1]) faults.push("other lines in two columns than in three");
    if (new Set(motiff.frames().map((bar) => bar.line)).size !== firsts[0].split(",").length) faults.push("other lines than the notes'");
    return faults;
}

/** In the page: the picture with every note there and with the notes of three bars hidden, one with the other. */
async function looked({ svg, timemap }) {
    const { motiff } = window;
    window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
    motiff.show({ pages: [svg], timemap });
    const [page, scale] = [1000, 2];
    const draw = async () => {
        const { picture, bars, width } = await motiff.wholePicture({ page, columns: 1, gap: 0, between: 12, over: 12, under: 8, above: 16, scale });
        const image = new Image();
        image.src = picture;
        await image.decode();
        const context = Object.assign(document.createElement("canvas"), { width: image.width, height: image.height }).getContext("2d");
        context.drawImage(image, 0, 0);
        const { data } = context.getImageData(0, 0, image.width, image.height);
        return { bars, width, ink: (x, y) => data[(y * image.width + x) * 4 + 3], height: image.height };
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
        for (let x = 0; x < Math.floor(all.width * scale); x++) {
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
