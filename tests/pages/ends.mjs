// The stack read at sight in a row (behavior.md, part 11): the piece comes at its first screen, or back at its last, in the room it
// gets a moment later too; the last screen is told as the end, no other is; and a turn past either end answers that nothing moved, by
// which the app goes to the next piece. Run by run.mjs.
import { piece } from "./panel-beside.mjs";

const ROOMS = [{ width: 834, height: 990 }, { width: 1194, height: 662 }];
const SIZES = ["width", "page", "two"];
/** More screens than any of these views has. */
const MANY = 40;

const frames = (page) => page.evaluate(() => new Promise((done) => requestAnimationFrame(() => requestAnimationFrame(() => requestAnimationFrame(done)))));
const turn = async (page, by) => {
    const moved = await page.evaluate((by) => window.motiff.turn({ by }), by);
    await frames(page);
    return moved;
};
/** The pages told last. */
const told = (page) => page.evaluate(() => window.told.filter((message) => message.pages).at(-1).pages);

async function faultsOf(page, room) {
    const faults = [];
    const at = async (last) => {
        await page.evaluate((last) => window.motiff.showEnd({ last }), last);
        await frames(page);
    };
    await turn(page, 1);
    await turn(page, 1);
    await at(false);
    const first = await told(page);
    if (first.first !== 1 || first.end || (await page.evaluate(() => window.scrollY)) > 1) faults.push(`its beginning: ${JSON.stringify(first)}`);
    if ((await turn(page, -1)) !== false) faults.push("a turn back from the beginning moved");
    let screens = 0;
    while (screens < MANY && !(await told(page)).end) {
        if (!(await turn(page, 1))) faults.push(`screen ${screens + 1} did not turn and was not the end`);
        screens++;
    }
    if (screens < 2 || screens === MANY) faults.push(`${screens} turns to the end`);
    if ((await turn(page, 1)) !== false) faults.push("a turn on from the end moved");
    const end = await page.evaluate(() => [window.scrollX, window.scrollY]);
    await at(false);
    await at(true);
    const back = await page.evaluate(() => [window.scrollX, window.scrollY]);
    if (!(await told(page)).end || Math.abs(end[1] - back[1]) > 1) faults.push(`its end: ${back} for ${end}`);
    // The bars go a moment after the piece comes: its pages have another room.
    await page.setViewportSize({ width: room.width, height: room.height + 90 });
    await frames(page);
    const roomier = await told(page);
    if (!roomier.end) faults.push(`in the room without the bars: ${JSON.stringify(roomier)}`);
    if ((await turn(page, 1)) !== false) faults.push("there a turn on from the end moved");
    return faults;
}

export async function endFaults(browser, open) {
    const faults = [];
    for (const room of ROOMS) {
        for (const size of SIZES) {
            const page = await browser.newPage({ viewport: room, hasTouch: true });
            await open(page);
            await page.evaluate(([{ pages, timemap }, size]) => {
                window.told = [];
                window.webkit = { messageHandlers: { score: { postMessage: (message) => window.told.push(message) } } };
                window.motiff.pageView({ turning: "pages", size, ahead: false });
                window.motiff.show({ pages, timemap });
                window.motiff.concert({ on: true });
            }, [piece(), size]);
            await frames(page);
            faults.push(...(await faultsOf(page, room)).map((fault) => `${room.width} wide, ${size}: ${fault}`));
            await page.close();
        }
    }
    return faults;
}
