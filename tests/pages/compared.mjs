// Two places of a piece one under the other (Web/compare.html; canvas F-07, F-19…F-24; #1454): what is common is grey and what differs
// is ink inside one frame round both rows, whose words lie on no other words and no row's name; where all does not fit, the same bars
// fold into a tile in each row, with the clef written again after it, and a touch unfolds them in both. Run by run.mjs.
import { readFileSync } from "node:fs";

const { places } = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-compared.json", import.meta.url), "utf8"));

/** Phrases 1 and 2, and 1–8 beside 16–23, which do not fit an upright iPad whole; a bar more in the first; a chord larger for eyes that need it. */
const LOOKS = [
    { place: "near", room: { width: 1194, height: 660 }, text: 1, folded: 0 },
    { place: "end", room: { width: 1194, height: 660 }, text: 1, folded: 0 },
    { place: "end", room: { width: 834, height: 950 }, text: 1, folded: 1 },
    { place: "same", room: { width: 834, height: 950 }, text: 1, folded: 0 },
    { place: "little", room: { width: 834, height: 950 }, text: 1, folded: 0 },
    { place: "held", room: { width: 834, height: 950 }, text: 1, folded: 0 },
    { place: "lone", room: { width: 375, height: 950 }, text: 1.6, folded: 0 },
];

/** «near» as the same note for note, as too little in common, and with a note that differs held into the bar after it. */
const unmarked = (are) => ({ ...places.near, answer: { ...places.near.answer, are, differences: [], folds: [] } });
places.same = unmarked("same");
places.little = unmarked("littleInCommon");
places.held = { answer: { ...places.near.answer, differences: places.near.answer.differences.slice(0, 1) }, notes: places.near.notes.replace('id="r1_n_0051"', 'id="r1_n_0048-held"') };

/** What music-core answers of two places as the app tells the page (PolkaCompareSheet). */
export function shownOf({ answer, notes }, text) {
    const number = (bar) => (bar === null ? "" : `${bar}.`);
    const address = ({ from, to }, side) => `${answer.bars[from][side]}–${answer.bars[to][side]}`;
    return {
        notes, text, compared: answer.are === "same" || answer.are === "differing",
        rows: [0, 1].map((index) => ({ number: String(index + 1), name: index === 0 ? "тема" : "", address: index === 0 ? "0.3–4.2" : "4.3–8", spoken: `Фраза ${index + 1}`, play: "Играть", pause: "Пауза" })),
        bars: answer.bars.map((bar) => ({ first: number(bar.first), second: number(bar.second) })),
        differences: answer.differences.map(({ from, to, lines, spoken, first, second }) => ({ from, to, lines, spoken, notes: [...first.notes, ...second.notes] })),
        folds: answer.folds.map((fold) => ({ from: fold.from, to: fold.to, first: address(fold, "first"), second: address(fold, "second"), word: "одинаково", spoken: "Одинаковые такты. Развернуть" })),
    };
}

/** What is wrong with the places compared; `open` opens the page of that name in a page of the browser's. */
export async function comparedFaults(browser, open) {
    const faults = await Promise.all(LOOKS.map(async ({ place, room, text, folded }) => {
        const page = await browser.newPage({ viewport: room, hasTouch: true });
        await open(page, "compare");
        const found = await page.evaluate(standing, { sheet: shownOf(places[place], text), folded });
        if (process.env.COMPARED_SHOT) {
            await page.screenshot({ path: `${process.env.COMPARED_SHOT}-${place}-${room.width}.png`, fullPage: true });
        }
        found.push(...await touches(page, place, room), ...await page.evaluate(unfolding, folded));
        await page.close();
        return found.map((fault) => `${place}, ${room.width} × ${room.height}: ${fault}`);
    }));
    return faults.flat();
}

/** A finger on the notes does nothing; beside the rows and under them it is on the paper. */
async function touches(page, place, room) {
    const notes = await page.evaluate(() => {
        window.told = [];
        const { left, top, width, height } = document.querySelector(".notes > svg").getBoundingClientRect();
        return { left, y: top + height / 2, right: left + width };
    });
    if (place === "same") {
        await page.touchscreen.tap((notes.left + notes.right) / 2, notes.y);
    }
    const onNotes = await page.evaluate(() => window.told.splice(0).length);
    await page.touchscreen.tap(4, notes.y);
    await page.touchscreen.tap(room.width / 2, room.height - 8);
    const posted = await page.evaluate(() => JSON.stringify(window.told.splice(0)));
    return [...(onNotes > 0 ? ["a touch of the notes is taken for the paper"] : []), ...(posted === '[{"paper":true},{"paper":true}]' ? [] : [`the paper's touches posted ${posted}`])];
}

/** In the page: where the frames, the words and the notes stand. */
async function standing({ sheet, folded }) {
    window.told = [];
    window.webkit = { messageHandlers: { compare: { postMessage: (message) => window.told.push(message) } } };
    window.compare.show(sheet);
    await document.fonts.ready;
    window.compare.show(sheet);
    const wrong = [];
    const box = (element) => element.getBoundingClientRect();
    const all = (selector) => [...document.querySelectorAll(selector)].filter((element) => element.getClientRects().length > 0);
    const lies = (one, other) => Math.min(one.right, other.right) - Math.max(one.left, other.left) > 1 && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 1;
    const frames = all(".differs"), words = all(".words"), heads = all(".head");
    if (frames.length !== sheet.differences.length) {
        wrong.push(`${frames.length} frames of ${sheet.differences.length}`);
    }
    words.forEach((each, index) => {
        wrong.push(...[...words.slice(index + 1), ...heads].filter((other) => lies(box(each), box(other))).map((other) => `«${each.textContent}» lies on «${other.textContent}»`));
    });
    const ink = getComputedStyle(document.body).color;
    const seen = (element) => getComputedStyle(element).visibility === "visible";
    for (const note of [...document.querySelectorAll(".notes g.notehead")].filter(seen)) {
        const differs = getComputedStyle(note).fill === ink;
        const framed = frames.some((frame) => box(note).left >= box(frame).left && box(note).right <= box(frame).right && box(note).top >= box(frame).top && box(note).bottom <= box(frame).bottom);
        // A note held on differs outside its frame, which is round the bar it begins in.
        if (sheet.compared && differs && !framed && !note.closest("g.note").id.endsWith("-held")) {
            wrong.push(`${note.closest("g.note").id} differs outside every frame`);
        }
        if (differs !== (!sheet.compared || sheet.differences.some(({ from, to, notes }) => notes.some((id) => note.closest("g.note").id.startsWith(id)) || sheet.bars.slice(from, to + 1).some((bar) => bar.first === "" || bar.second === "") && [...Array(to - from + 1).keys()].some((at) => note.closest(`g.measure[data-bar="${from + at}"]`))))) {
            wrong.push(`${note.closest("g.note").id} has the colour of ${differs ? "what differs" : "what is common"}`);
        }
    }
    // Beat under beat: the bars' numbers of the two rows stand at one x.
    const [first, second] = [...document.querySelectorAll(".row")].map((row) => [...row.querySelectorAll(".bar")]);
    first.forEach((number, bar) => {
        if (!number.hidden && !second[bar].hidden && Math.abs(box(number).left - box(second[bar]).left) > 0.5) {
            wrong.push(`${number.textContent} is not over ${second[bar].textContent}`);
        }
    });
    const tiles = all(".tile");
    if (tiles.length !== 2 * folded) {
        wrong.push(`${tiles.length} tiles for ${folded} runs of the same bars`);
    }
    wrong.push(...all(".tile, .play").filter((button) => box(button).width < 44 || box(button).height < 44).map((button) => `«${button.textContent}» is too small to touch`));
    if (folded > 0) {
        const clefs = [...document.querySelectorAll(".opens .opening use")].filter(seen);
        if (clefs.length < 4 || clefs.some((clef) => tiles.some((tile) => lies(box(clef), box(tile))))) {
            wrong.push(`${clefs.length} clefs after a tile, or one under it`);
        }
        const bass = clefs.filter((clef) => /#E0(62|7C)/.test(clef.getAttribute("xlink:href"))).map((clef) => box(clef).height);
        if (Math.max(...bass) > 1.2 * Math.min(...bass)) {
            wrong.push("a clef after a tile is as small as one that changed within the notes");
        }
        if (document.documentElement.scrollWidth > innerWidth) {
            wrong.push("folded, the places still do not fit");
        }
    }
    return wrong;
}

/** In the page: what touches of it post, and that a tile unfolds in both rows. */
async function unfolding(folded) {
    const wrong = [];
    const press = (selector) => document.querySelector(selector)?.click();
    const framed = document.querySelector(".differs") !== null;
    press(".differs");
    window.compare.sound({ row: null, difference: 0 });
    press(".differs");
    press(".play");
    window.compare.bare(true);
    document.querySelector("main").dispatchEvent(new MouseEvent("click", { bubbles: true, clientX: 2, clientY: 2 }));
    window.compare.bare(false);
    const posted = JSON.stringify(window.told);
    if (posted !== JSON.stringify([...(framed ? [{ difference: 0 }, { pause: true }] : []), { play: 0 }, { paper: true }])) {
        wrong.push(`the touches posted ${posted}`);
    }
    if (folded > 0) {
        press(".tile");
        if (document.querySelectorAll(".tile:not([hidden])").length > 0 || document.querySelectorAll("g.measure.folded").length > 0) {
            wrong.push("a touch of a tile did not unfold the bars in both rows");
        }
    }
    return wrong;
}
