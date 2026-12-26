// The room of the place in «Ноты крупно» as the score's page tells it to Swift, which chooses the lines by it (LargeNotes;
// E-large-1): the card as it opens and in another height or width, with the page on which the notes are as large as the
// piece's own. Only a browser's layout has these numbers. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

const ROOM = { width: 834, height: 990 };
/** A panel beside the notes, the lanes under them, and a change too small to lay the notes out again for. */
const CHANGES = [
    { name: "a panel beside", to: { width: 514, height: 990 }, tells: true },
    { name: "a lower room", to: { width: 514, height: 600 }, tells: true },
    { name: "ten pixels", to: { width: 514, height: 590 }, tells: false },
];

/** What is wrong with the room told, against the card and the piece's staves as they are drawn. */
const wrong = (page, told) => page.evaluate((room) => {
    const card = document.querySelector("#focus .card-score");
    const [bar] = window.motiff.frames();
    const lines = [...document.querySelector("g.staff").querySelectorAll(":scope > path")].slice(0, 2).map((line) => line.getBoundingClientRect());
    // Two lines of a staff are 18 of Verovio's units apart.
    const space = lines[1].top - lines[0].top;
    const faults = [];
    if (room?.width !== card.clientWidth || room?.height !== card.clientHeight) {
        faults.push(`told ${room?.width} × ${room?.height}, the card is ${card.clientWidth} × ${card.clientHeight}`);
    }
    if (bar === undefined || Math.abs((room?.widest * space) / 18 / card.clientWidth - 1) > 0.03) {
        faults.push(`the widest page is ${room?.widest}, the piece's staves have ${space} px between two lines`);
    }
    return faults;
}, told);

/** Where the room told is not the card's; `open` opens the score's page in a page of the browser's. */
export async function cardRoomFaults(browser, open) {
    const page = await browser.newPage({ viewport: ROOM, hasTouch: true });
    await open(page);
    const opened = await page.evaluate(({ pages, timemap }) => {
        window.told = [];
        window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
        window.motiff.show({ pages, timemap });
        return window.motiff.focus({ open: true });
    }, fixture);
    const faults = (await wrong(page, opened.room)).map((fault) => `opened: ${fault}`);
    for (const { name, to, tells } of CHANGES) {
        await page.evaluate(() => (window.told.length = 0));
        await page.setViewportSize(to);
        await page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(done)))));
        const told = await page.evaluate(() => window.told.flatMap((message) => message.cardLayout ?? []));
        if (told.length > 0 !== tells) {
            faults.push(`${name}: the room was told ${told.length} times`);
        } else if (tells) {
            faults.push(...(await wrong(page, told.at(-1).room)).map((fault) => `${name}: ${fault}`));
        }
    }
    await page.close();
    return faults;
}
