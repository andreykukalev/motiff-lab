// «Помощь в чтении» on the iPad's score page (canvas IN-28, IN-31; Scripts/score/ipad-page/page-reading.ts, page-signs.ts):
// a name stands at every note, on none of them and clear of the beams, and grows with the notes; each sign listed has a
// picture with ink in it, and a tap on the sign in the notes tells its row. Where words and signs are depends on the
// fonts, which only a browser shows. Run by run.mjs.
import { readFileSync } from "node:fs";

const fixture = JSON.parse(readFileSync(new URL("../contracts/page-scenarios/fixtures/fur-elise-score.json", import.meta.url), "utf8"));

/** A page of its own size and one as wide as the sheet's room: small notes and large ones. */
const ROOMS = [{ width: 1376, height: 808, size: "two", least: 0.95 }, { width: 1100, height: 808, size: "width", least: 1 }];

/** Which names or signs are not as they should be; `open` opens the score's page in a page of the browser's. */
export async function readingHelpFaults(browser, open) {
    const faults = [];
    const sizes = [];
    for (const { size, least, ...viewport } of ROOMS) {
        const page = await browser.newPage({ viewport, hasTouch: true });
        await open(page);
        const { found, type } = await page.evaluate(looked, { pages: fixture.pages, timemap: fixture.timemap, size, least });
        faults.push(...found.map((words) => `${viewport.width} × ${viewport.height}: ${words}`));
        sizes.push(type);
        await page.close();
    }
    if (!(sizes[0] >= 13 && sizes[1] > sizes[0])) {
        faults.push(`the names are ${sizes.join(" and ")} px on small and large notes`);
    }
    return faults;
}

/** In the page: the names at every note and the signs of the piece's first line. */
async function looked({ pages, timemap, size, least }) {
    const { motiff } = window;
    const posted = [];
    window.webkit = { messageHandlers: { score: { postMessage: (message) => posted.push(message) } } };
    motiff.pageView({ turning: "pages", size });
    motiff.show({ pages, timemap });
    const ids = [...document.querySelectorAll("#pages g.note")].map((note) => note.id);
    motiff.noteNames({ names: ids.map((id, index) => ({ id, text: ["C", "D♯", "E", "B♭"][index % 4] })) });
    await document.fonts.ready;
    await new Promise((drawn) => requestAnimationFrame(() => requestAnimationFrame(drawn)));
    const names = [...document.querySelectorAll("body > .head-mark.name")];
    // On small notes a name with no room by its note waits for larger ones (../head-mark-room.ts).
    const found = names.length >= ids.length * least ? [] : [`${names.length} names at ${ids.length} notes`];
    const lies = (one, other) => Math.min(one.right, other.right) - Math.max(one.left, other.left) > 0.6 && Math.min(one.bottom, other.bottom) - Math.max(one.top, other.top) > 0.6;
    const inks = [...document.querySelectorAll("#pages :is(g.notehead, g.stem, g.accid, g.beam > polygon)")].map((ink) => ink.getBoundingClientRect());
    const on = names.filter((name) => inks.some((ink) => lies(name.getBoundingClientRect(), ink)));
    if (on.length > 0) {
        found.push(`${on.length} names lie on notes or beams, the first at ${on[0].dataset.note}`);
    }

    // The signs of the first bars: a clef and a note's own sharp; and one the page cannot find.
    const signs = [{ kind: "treble" }, { kind: "sharp", tick: 0 }, { kind: "ending", tick: 0 }];
    const pictures = await motiff.signs({ signs, start: 0, end: 480, width: 92, height: 72, scale: 2 });
    if (pictures[0] === null || pictures[1] === null || pictures[2] !== null) {
        found.push(`the signs' pictures are ${pictures.map((picture) => picture === null ? "none" : "there").join(", ")}`);
    }
    for (const picture of pictures.filter((one) => one !== null)) {
        const image = new Image();
        image.src = picture;
        await image.decode();
        const canvas = Object.assign(document.createElement("canvas"), { width: image.width, height: image.height });
        const context = canvas.getContext("2d");
        context.drawImage(image, 0, 0);
        const inked = context.getImageData(0, 0, image.width, image.height).data.filter((value, index) => index % 4 === 3 && value > 128).length;
        if (image.width > 184 || image.height > 144 || inked < 40) {
            found.push(`a sign's picture is ${image.width} × ${image.height} with ${inked} inked pixels`);
        }
    }
    const sharp = document.querySelector("#pages g.accid").getBoundingClientRect();
    const tap = () => document.elementFromPoint((sharp.left + sharp.right) / 2, (sharp.top + sharp.bottom) / 2)
        .dispatchEvent(new MouseEvent("click", { bubbles: true, clientX: (sharp.left + sharp.right) / 2, clientY: (sharp.top + sharp.bottom) / 2, detail: 1 }));
    tap();
    const told = posted.filter((message) => "sign" in message);
    if (told.length !== 1 || told[0].sign.index !== 1) {
        found.push(`a tap on the sharp told ${JSON.stringify(told)}`);
    }
    motiff.signs({});
    tap();
    if (posted.filter((message) => "sign" in message).length !== 1) {
        found.push("a tap told a sign while none is listed");
    }
    return { found, type: Number.parseFloat(getComputedStyle(names[0]).fontSize) };
}
