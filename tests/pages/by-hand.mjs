// A page an arrow of the shelf or a finger on the piece's line brings while the notes play (`showPage`, `byHand`, #1414) is the
// player's: what plays leaves it there as after a turn by hand, until the next Play, or, while the notes scroll, as after a scroll by
// hand, for a while. Run by run.mjs.
import { laid } from "./new-lines.mjs";

/** Where the notes play on from page 1 with page `to` brought: what went wrong. */
async function faultsOf(page, turning) {
    return page.evaluate(async (turning) => {
        const { motiff } = window;
        const settled = () => new Promise((done) => setTimeout(done, 700));
        const shows = () => motiff.inView().first;
        const faults = [];
        motiff.pageView({ turning, size: "width" });
        motiff.playheads({ loop: false, selection: null });
        const second = motiff.frames()[1].tick, third = motiff.frames()[2].tick;
        motiff.playing({ tick: second, playing: true, follow: true });
        await settled();
        motiff.showPage({ page: 3, byHand: true });
        await settled();
        if (shows() !== 3) faults.push(`${turning}: page 3 brought, page ${shows()} shows`);
        motiff.playing({ tick: third, playing: true, follow: false });
        await settled();
        if (shows() !== 3) faults.push(`${turning}: what plays took the view back to page ${shows()}`);
        motiff.playing({ tick: second, playing: true, follow: true });
        await settled();
        if (shows() !== 1) faults.push(`${turning}: after the next Play page ${shows()} shows`);
        return faults;
    }, turning);
}

/** The pages brought by hand that did not stay; `open` opens the score's page in a page of the browser's. */
export async function byHandFaults(browser, open) {
    const faults = [];
    const shown = await laid(1050);
    for (const turning of ["pages", "scroll"]) {
        const page = await browser.newPage({ viewport: { width: 834, height: 990 }, hasTouch: true });
        await open(page);
        await page.evaluate((shown) => {
            window.webkit = { messageHandlers: { score: { postMessage: () => {} } } };
            window.motiff.show(shown);
        }, shown);
        faults.push(...await faultsOf(page, turning));
        await page.close();
    }
    return faults;
}
