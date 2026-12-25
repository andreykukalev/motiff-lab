// A score engraved on the lines and pages its piece keeps (decision record 0047): tests/contracts/broken-lines.mei, as
// music-core writes it (BrokenLinesTests), laid out by the app's own build of Verovio. A new Verovio must pass this too.
//   dotnet build src/shared && node --test tests/shared

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";

import { readPage } from "../../src/shared/wwwroot/js/score/page-reader.js";
import createVerovioModule from "../../src/shared/wwwroot/lib/verovio/verovio-module.mjs";
import { VerovioToolkit } from "../../src/shared/wwwroot/lib/verovio/verovio.mjs";

const SCORE = readFileSync(new URL("../contracts/broken-lines.mei", import.meta.url), "utf8");

/** The bars of each line, page by page, as Verovio lays them out. */
async function lines(breaks, options = {}, score = SCORE) {
    const toolkit = new VerovioToolkit(await createVerovioModule());
    toolkit.setOptions({ scale: 40, pageWidth: 2100, pageHeight: 2970, breaks, header: "none", footer: "none", svgViewBox: true, ...options });
    assert.ok(toolkit.loadData(score));
    return Array.from({ length: toolkit.getPageCount() }, (_, index) => {
        const bars = readPage(toolkit.renderToSVG(index + 1), index + 1).bars;
        return [...new Set(bars.map((bar) => bar.system))].map((system) => bars.filter((bar) => bar.system === system).length);
    });
}

test("the lines and pages are the piece's, whatever the paper's width and the size of the notes", async () => {
    // The pickup and bars 1 and 2; 3 to 7; 8 alone; then a page that begins with 9.
    const kept = await lines("encoded");
    assert.deepEqual(kept, [[3, 5, 1], [3, 4, ...Array(15).fill(5), 6]]);
    assert.deepEqual(await lines("encoded", { pageWidth: 1500, scale: 60 }), kept);
});

test("with the pages left to the app the lines stay and the height decides the pages", async () => {
    const flat = (pages) => pages.flat();
    const kept = flat(await lines("encoded"));
    assert.deepEqual(flat(await lines("line", { pageHeight: 1200 })), kept);
    assert.notEqual((await lines("line", { pageHeight: 1200 })).length, (await lines("line", { pageHeight: 6000 })).length);
});

test("the breaks change nothing for an engraving that lays the lines out itself", async () => {
    assert.deepEqual(await lines("auto"), await lines("auto", {}, SCORE.replaceAll(/<[sp]b \/>/g, "")));
});
